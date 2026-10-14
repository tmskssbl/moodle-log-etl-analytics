# Database SQL

The editable database definition is separated into `tables.sql` (including
sequences, identity columns and defaults), `functions.sql`, `procedures.sql`,
`constraints.sql`, and `indexes.sql`. These files start from the current
PostgreSQL 18.3 dump; edit them when changing the schema.

## Create a fresh database

Create an empty PostgreSQL 18 database, then run from the repository root:

```sh
psql -X --single-transaction -v ON_ERROR_STOP=1 -d your_database -f sql/setup.sql
```

`setup.sql` loads session settings, tables, functions, procedures, constraints,
and indexes in that order. The session disables routine body checking during
creation, as the original dump does, to allow references between routines.
The setup creates objects once; it is not an upgrade script or safe to rerun
against an existing schema. No data or reference-data seeds are included.

## Existing databases

Store future incremental changes in `migrations/` using numbered names such as
`001_add_course_status.sql`. Document their order and apply each migration once.
Also update the editable definitions so new databases get the same schema.
The migrations folder currently contains no upgrades.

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
