CREATE TABLE etl_run_batches
(
    run_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    status text 
CREATE TABLE etl_runs
(
    run_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    started_at timestamp with time zone NOT NULL DEFAULT clock_timestamp(),
    finished_at timestamp with time zone,
    status text COLLATE pg_catalog."default" NOT NULL DEFAULT 'running'::text,
    ingestion_duration_ms bigint,
    cleaning_duration_ms bigint,
    warehouse_duration_ms bigint,
    reconciliation_duration_ms bigint,
    aggregate_refresh_duration_ms bigint,
    mv_refresh_duration_ms bigint,
    refreshed_course_count bigint,
    error_message text COLLATE pg_catalog."default",
    empty_run boolean NOT NULL DEFAULT false,
    memory_limit_mb integer
);