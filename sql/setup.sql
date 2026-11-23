-- Run with psql against an empty PostgreSQL 18 database.
\set ON_ERROR_STOP on
\ir session.sql
SET search_path = public;
\ir tables.sql
\ir functions.sql
\ir procedures.sql
\ir constraints.sql
\ir views.sql
\ir indexes.sql
