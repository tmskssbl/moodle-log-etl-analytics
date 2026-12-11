ALTER TABLE public.etl_runs
    ADD COLUMN IF NOT EXISTS empty_run boolean NOT NULL DEFAULT false;
