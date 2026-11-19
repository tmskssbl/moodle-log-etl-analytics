# PowerDesigner reverse engineering

`pgsql9_catalog_compat.xdb` is a separate copy of the installed PostgreSQL 9.x
profile. It addresses the observed live reverse-engineering error:

```text
Unable to list the columns.
ERROR: column "adsrc" does not exist
SQLSTATE = 42703
```

PostgreSQL 12 removed `pg_attrdef.adsrc`. In
`Script > Objects > Column > SqlListQuery`, this copy replaces:

```sql
select adsrc::varchar from pg_attrdef f
```

with:

```sql
select pg_get_expr(f.adbin, f.adrelid)::varchar from pg_attrdef f
```

The profile has a distinct name, code and root object ID. No other profile
query or data type mapping was changed. The installed profile is unchanged.

## Load and retry

1. In PowerDesigner, open **Tools > Resources > DBMS**.
2. Use the **Path** tool to add this directory:
   `D:\itk\Szakdolgozat\sql\powerdesigner`.
3. Select **Database > Change Current DBMS**, and choose
   **PostgreSQL 9.x - catalog compatibility**.
4. Repeat **Database > Update Model from Database** using the PostgreSQL
   data source. Review the reverse-engineering output and the resulting
   columns and foreign-key joins.

The XML was parsed successfully and all 112 text entries were compared with
the original profile; only the column-list query changed. A live import with
this copy has not yet been verified. This is a targeted fix for `adsrc`, not
a complete PostgreSQL 18 dialect update; report any remaining detailed errors
before changing more queries.

PostgreSQL documents the replacement in its
[PostgreSQL 12 release notes](https://www.postgresql.org/docs/12/release-12.html).
