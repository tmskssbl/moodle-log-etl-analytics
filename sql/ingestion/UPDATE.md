# Ingestion updates for `etl_test1`

The live database had 33 public tables and zero rows at the time of the audit.
It already had the schema changes through `007`. Apply these updates in order
before the next ingestion run.

## 1. PostgreSQL

Run each file in pgAdmin's Query Tool for `etl_test1` while the ETL is idle.

1. [008_drop_batch_file_columns.sql](../migrations/008_drop_batch_file_columns.sql)
   removes the legacy file columns from `batches` and updates batch creation
   to use the junction tables.
2. [009_align_schema_constraints_and_indexes.sql](../migrations/009_align_schema_constraints_and_indexes.sql)
   adds the missing raw timetable primary key, its file foreign key, and the
   clean results and timetable foreign keys back to their raw rows. It also
   adds the three unique clean-lineage indexes and two class-timing indexes.
3. [010_add_supplementary_clean_batch_ids.sql](../migrations/010_add_supplementary_clean_batch_ids.sql)
   adds a required `batch_id` to each supplementary clean table. Apply it
   while those tables are empty and before running the cleaning macros.

## 2. Deploy the supplementary Python loaders

Copy the three entry scripts and the shared helper together. Python stages
raw rows and hands batch IDs to Alteryx. The cleaning macros write the clean
tables.

```powershell
$source = 'D:\itk\Szakdolgozat\sql\ingestion'
$files = 'supplementary.py', 'ingest_participants.py', 'ingest_results.py', 'ingest_timetable.py'
$paths = $files | ForEach-Object { Join-Path $source $_ }
Copy-Item -LiteralPath $paths -Destination 'D:\itk\Szakdolgozat\Scripts\ingestion'
```

In `ingest_source_files.yxmc`, the saved Python tools use `--stage-raw` alone
for supplementary files and emit an empty supplementary `batch_id`. In tools
12–15, use the following argument list and take `batch_id` from every returned
row, as in the [Python example](../README.md#ingestion-macro-handoff-to-alteryx).

```python
flags = ["--claim-batches"] if is_moodle else ["--stage-raw", "--claim-batches"]
```

Expand `*flags` in the subprocess arguments and set `"batch_id": row["batch_id"]`
in the output dictionary. Set both ID columns to `int64` before `Alteryx.write`.
Files already staged without a batch can then be claimed on the next run.

The macro output contains `source_type`, `file_id` and `batch_id`. The older standalone
`Scripts\ingestion\run_ingest.bat` points to the obsolete `D:\itk\Onlab\logs`
installation. The saved ingestion macro calls the Python entry scripts directly.

## 3. Wire the saved Alteryx workflow

- In `moodle_etl.yxmd`, connect tool **260 True** (`moodle_logs`) to the cleaner
  using the incoming `batch_id`. The saved workflow has no connection from
  that output into the cleaner. Its old branch still reads `raw_data` in
  **212** and selects the removed `raw_source_files.batch_id` in **242**.
  Bypass that branch, including the join and append that feed the cleaner.
- In `macro_clean.yxmc`, the saved SQL in tool **21** already reads
  `raw_logs_data` by batch and returns `original_filename`. The macro currently
  receives rows through Macro Input **16**. For a batch-macro interface, use
  a Control Parameter and Action to substitute `batch_id` in the SQL below,
  and keep the existing downstream field renames and filename parsing.
- Change Moodle output tool **25** from `clean_data` to `clean_logs_data`.
  Schema-load tool **132** still expects `created_batch_id` from disconnected
  tool **251**. Feed it the processed `batch_id` and run the load after the
  clean write. Reconciliation container **191** is currently disabled. Check
  its wiring and batch statistics before using it to complete or fail batches.
- The saved participants, results and timetable workflows still use their
  old file inputs. Connect the supplementary routes to their cleaners and
  read the staged JSONB using `batch_id`. Map `batch_id` as Int64 in each
  clean-table Output Data tool. Preserve `supplementary_file_id` and
  `source_row_number`, and supply a positive `source_item_number` for each
  output row. Record `clean_output_row_count` and the final batch status.

### SQL templates for the cleaners

Replace `-999999999` with the incoming `batch_id` through the macro Action.
Use this query for Moodle.

```sql
SELECT r.*, bf.batch_id, f.original_filename
FROM public.batch_source_files AS bf
JOIN public.raw_logs_data AS r USING (source_file_id)
JOIN public.raw_source_files AS f USING (source_file_id)
WHERE bf.batch_id = -999999999;
```

Use the query below for participants. Substitute `raw_results_data` or
`raw_timetable_data` for the other two cleaners. Parse `payload_json` in
Alteryx and retain `rejection_reason` for raw rows that failed staging checks.

```sql
SELECT bf.batch_id, r.supplementary_file_id, r.source_row_number,
       r.payload::text AS payload_json, r.rejection_reason, f.original_filename
FROM public.batch_supplementary_files AS bf
JOIN public.raw_participants_data AS r USING (supplementary_file_id)
JOIN public.supplementary_source_files AS f USING (supplementary_file_id)
WHERE bf.batch_id = -999999999;
```

The ingestion macro claims batches before handing them to Alteryx. Wire the
cleaners before running it against Landing. If an interrupted run leaves a
batch active, reconcile that attempt before retrying so its file can be claimed
again without duplicating output.
