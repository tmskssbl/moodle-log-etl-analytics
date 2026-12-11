ALTER TABLE public.etl_runs
    ADD COLUMN IF NOT EXISTS memory_limit_mb integer;
