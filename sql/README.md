# Database SQL

The editable database definition is separated into `tables.sql` (including
sequences, identity columns and defaults), `functions.sql`, `procedures.sql`,
`constraints.sql`, `indexes.sql`, and `views.sql`. These files start from the current
PostgreSQL 18.3 dump; edit them when changing the schema.

## Create a fresh database

Create an empty PostgreSQL 18 database, then run from the repository root:

```sh
psql -X --single-transaction -v ON_ERROR_STOP=1 -d your_database -f sql/setup.sql
```

`setup.sql` loads session settings, tables, functions, procedures, constraints,
analytical views (including materialized views), and indexes in that order. The session disables routine body checking during
creation, as the original dump does, to allow references between routines.
The setup creates objects once; it is not an upgrade script or safe to rerun
against an existing schema. No data or reference-data seeds are included.

## Existing databases

Store future incremental changes in `migrations/` using numbered names such as
`001_add_course_status.sql`. Document their order and apply each migration once.
Also update the editable definitions so new databases get the same schema.
The first upgrade is `migrations/001_class_timing.sql`; run it with psql against
an existing database. See `class_timing_worksheet.md` for matching rules,
coverage checks, and Tableau worksheet instructions.

Apply `migrations/002_supplementary_ingestion.sql` if it has not already been
applied. It creates the supplementary file registry, raw tables, and clean
row lineage. Run from the repository root:

```sh
psql -X --single-transaction -v ON_ERROR_STOP=1 -d your_database -f sql/migrations/002_supplementary_ingestion.sql
```

### Batch file links

After `002`, apply `003` once while ETL jobs are idle. It manages its own
transaction.

```sh
psql -X -v ON_ERROR_STOP=1 -d your_database -f sql/migrations/003_link_supplementary_batches.sql
```

`batch_source_files` links a batch to its Moodle files in `raw_source_files`.
`batch_supplementary_files` links a batch to its files in
`supplementary_source_files`. The migration copies existing supplementary
links before dropping the direct column on `batches`. It backfills Moodle
links from both legacy file pointers and clean log lineage. Historical
filename labels without a corresponding file ID cannot be mapped automatically.

After `003`, apply `004_rename_log_tables.sql` to rename the Moodle log
tables to `raw_logs_data` and `clean_logs_data`. Update existing Alteryx
table selections and use the matching version of `ingest_logs.py`.

### Ingestion macro handoff to Alteryx

For the existing `etl_test1` database and saved workflows, see the
[ingestion update checklist](ingestion/UPDATE.md).

Apply `005_claim_moodle_batches.sql`, then `006_drop_raw_source_batch_id.sql`.
Apply `007_claim_supplementary_batches.sql` for the supplementary cleaning branches.
Apply `008_drop_batch_file_columns.sql` to keep file IDs in the junction
tables and filenames in the source registries. Use `batch_id` to join to the
appropriate junction table when displaying filenames for a batch.
Apply `009_align_schema_constraints_and_indexes.sql` and
`010_add_supplementary_clean_batch_ids.sql` before loading the supplementary
clean tables.
Deploy the matching loaders and `supplementary.py` from `ingestion/` to the
location used by the Alteryx Python tool.
Without `--claim-batches`, the script registers the files and loads
`raw_logs_data` as before. With the flag, it also claims one processing batch
per eligible file and returns the claimed IDs as JSON on standard output.
Use `--stage-raw --claim-batches` for the supplementary loaders in this macro.
They stage raw JSONB and claim a cleaning batch in the same transaction, then
return `supplementary_file_id` and `batch_id` for each successful claim. Files
staged on an earlier run can be claimed without reloading their raw rows.
Files already cleaned or linked to an active or completed batch are skipped.
Running a supplementary loader directly stages raw data. Add `--stage-raw`
to get the staged file IDs as JSON. Alteryx handles cleaning and writes to
the clean tables.

Connect the classified file list to one Python tool and route its first
output to Macro Output. The tool below stages and claims supplementary files
before processing the Moodle files.

```python
from ayx import Alteryx
from pathlib import Path
import json
import pandas as pd
import subprocess

files = Alteryx.read("#1")
rows = []
scripts = Path(r"D:\itk\Szakdolgozat\Scripts")
python = scripts / ".venv" / "Scripts" / "python.exe"
loaders = {
    "participants": "ingest_participants.py",
    "results": "ingest_results.py",
    "timetable": "ingest_timetable.py",
    "moodle_logs": "ingest_logs.py",
}

for source_type, script in loaders.items():
    paths = files.loc[files["source_type"] == source_type, "FullPath"]
    paths = paths.dropna().drop_duplicates().tolist()
    if not paths:
        continue

    is_moodle = source_type == "moodle_logs"
    flags = ["--claim-batches"] if is_moodle else ["--stage-raw", "--claim-batches"]
    id_field = "source_file_id" if is_moodle else "supplementary_file_id"
    loader = scripts / "ingestion" / script
    result = subprocess.run(
        [str(python), str(loader), *flags, *paths],
        capture_output=True, text=True, errors="replace",
    )
    if result.stderr:
        print(result.stderr.rstrip())
    result.check_returncode()
    for row in json.loads(result.stdout):
        rows.append({
            "FullPath": row["FullPath"],
            "FileName": row["FileName"],
            "source_type": source_type,
            "file_id": row[id_field],
            "batch_id": row["batch_id"],
            "status": "ready_for_cleaning",
        })

columns = ["FullPath", "FileName", "source_type", "file_id", "batch_id", "status"]
handoff = pd.DataFrame(rows, columns=columns).astype({"file_id": "int64", "batch_id": "int64"})
Alteryx.write(handoff, 1)
```

In the main workflow, route by `source_type` and pass `batch_id` to each
cleaning macro's Control Parameter. The supplementary macros read their
respective raw JSONB tables through `batch_supplementary_files` and include the
incoming `batch_id` when writing clean rows. They record
`clean_output_row_count` on success (including zero if every row was rejected)
and complete or fail the batch. The Moodle macro reads `raw_logs_data` through
`batch_source_files` and gets `original_filename` from `raw_source_files`.
If a downstream tool
expects `created_batch_id`, rename the handoff field at that boundary. Remove
the old file-path registry join, the `create_batch` Dynamic Input (tool 252),
and the registry pointer write (tool 237). Replace the old raw-row join that
reads the pointer from tools 241–242 with a join from the handoff to
`raw_logs_data` on `source_file_id`. The batch/file links are stored in
`batch_source_files`. Drive the downstream batch steps only with returned IDs.

Files with a completed or active processing batch are skipped. Failed batches
remain in history and a retry can claim a new ID. If a workflow is interrupted
after claiming a batch and leaves it active, reconcile any partial outputs and
mark that attempt failed before retrying.

### Supplementary imports

Install `psycopg[binary]` in the Python environment you use for the log
import. The timetable loader also needs `openpyxl`. Set the same `PG_DSN`
environment variable used by `ingest_logs.py`.

Create the landing folders below and place new exports in the folder for
their source type. Each loader scans its folder when run without file
arguments.

| Source | Default folder relative to the repository | Example filename |
| --- | --- | --- |
| Participants | `other sources/Landing/participants` | `courseid_2855_participants_hash.csv` |
| Results | `other sources/Landing/results` | `P-MB_B6_25262_eredmenyek_hash.csv` |
| Timetable | `other sources/Landing/timetable` | `itk_orarend_2526_2felev.xlsx` |

Run from the repository root:

```powershell
python sql/ingestion/ingest_participants.py
python sql/ingestion/ingest_results.py
python sql/ingestion/ingest_timetable.py
```

Use `--landing "path/to/folder"` to scan a different folder, or pass one or
more file paths to import only those files. A scan with no matching exports
exits before connecting to PostgreSQL.

Use UTF-8 anonymized CSVs for participants and results and the ITK workbook's
`Sheet1` for the timetable. The filenames supply course, subject, or semester
identifiers. Keep the source files at stable paths if you need to reopen them.
The registry records the path and SHA-256 of the input bytes.

- With `--stage-raw --claim-batches`, each eligible file receives a cleaning
  batch recorded in `batch_supplementary_files`. A staging error rolls back
  the raw writes and batch claims from that invocation.
- The three supplementary raw tables store source fields in their JSONB
  `payload`. Rows whose column count differs from the header store their
  original values under `payload.malformed_values`. A non-null
  `rejection_reason` identifies a rejected source
  row. Each new clean row points to its raw row, with an item number for
  rows that expand.
- `batches.clean_row_count` counts accepted **input** rows, so
  `raw_row_count = clean_row_count + invalid_row_count`. Each registry
  entry's `clean_output_row_count` counts the clean rows written for that file.
- An identical filename and checksum reuses the existing raw file record.
  An eligible file with a failed cleaning batch can receive a new claim.
  A changed file is registered and staged separately.

## Snapshot

`snapshots/schema.sql` preserves the original complete schema-only dump.
It is an alternative fresh-database restore, not another setup step.
After applying changes to a database, refresh the snapshot with:

```sh
pg_dump --schema-only --no-owner --no-privileges -d your_database -f sql/snapshots/schema.sql
```

To regenerate the separated files from a refreshed dump:

```sh
python sql/tools/split_snapshot.py
```

This overwrites the editable SQL files and `session.sql`; commit or save edits
first. The splitter stops if it encounters an unsupported object type.

## Older scripts

`legacy/` preserves earlier table definitions, procedures, and development
queries unchanged. They refer to an older schema and are excluded from setup.
Review and adapt individual queries before using them with the current schema.
PowerDesigner files remain in their existing project folder.

### Curriculum links

Run `sql/017_add_curriculums.sql` once with ETL jobs idle. Use pgAdmin with
Auto-commit enabled or psql with `-v ON_ERROR_STOP=1`. The migration manages its
own transaction, backfills subject curriculum links from loaded timetable
batches, and drops `subjects.major`. Fresh databases get the new schema from
`setup.sql`.

Run `sql/check_subject_curriculums.sql` to inspect coverage and unresolved rows.
If a timetable batch preceded its logs, run
`CALL public.load_subject_curriculums(batch_id);` with the actual batch ID
after loading those logs.
