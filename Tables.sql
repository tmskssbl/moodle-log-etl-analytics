CREATE TABLE IF NOT EXISTS public.raw_data_stage
(
    course_name text COLLATE pg_catalog."default",
    event_time text COLLATE pg_catalog."default",
    username text COLLATE pg_catalog."default",
    affected_username text COLLATE pg_catalog."default",
    event_context text COLLATE pg_catalog."default",
    component text COLLATE pg_catalog."default",
    event_name text COLLATE pg_catalog."default",
    description text COLLATE pg_catalog."default",
    origin text COLLATE pg_catalog."default",
    ip_address text COLLATE pg_catalog."default",
    batch_id bigint,
    CONSTRAINT raw_data_stage_batch_id_fkey FOREIGN KEY (batch_id)
        REFERENCES public.batches (batch_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE NO ACTION
)

CREATE TABLE IF NOT EXISTS public.batches
(
    batch_id bigint NOT NULL DEFAULT nextval('batches_batch_id_seq'::regclass),
    source_file text COLLATE pg_catalog."default" NOT NULL,
    loaded_at timestamp with time zone NOT NULL DEFAULT now(),
    row_count_raw integer,
    row_count_dedup integer,
    load_finished_at timestamp with time zone,
    CONSTRAINT batches_pkey PRIMARY KEY (batch_id)
)

CREATE TABLE IF NOT EXISTS public.raw_data
(
    row_id bigint NOT NULL DEFAULT nextval('raw_data_row_id_seq'::regclass),
    batch_id bigint,
    course_name text COLLATE pg_catalog."default",
    event_time text COLLATE pg_catalog."default",
    username text COLLATE pg_catalog."default",
    affected_username text COLLATE pg_catalog."default",
    event_context text COLLATE pg_catalog."default",
    component text COLLATE pg_catalog."default",
    event_name text COLLATE pg_catalog."default",
    description text COLLATE pg_catalog."default",
    origin text COLLATE pg_catalog."default",
    ip_address text COLLATE pg_catalog."default",
    CONSTRAINT raw_data_pkey PRIMARY KEY (row_id),
    CONSTRAINT unique_event UNIQUE (course_name, event_time, username, affected_username, event_context, component, event_name, description, origin, ip_address),
    CONSTRAINT raw_data_batch_id_fkey FOREIGN KEY (batch_id)
        REFERENCES public.batches (batch_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE NO ACTION
)

CREATE TABLE IF NOT EXISTS public.clean_data
(
    row_id bigint NOT NULL DEFAULT nextval('clean_data_row_id_seq'::regclass),
    batch_id bigint,
    raw_row_id bigint,
    course_name text COLLATE pg_catalog."default",
    course_id text COLLATE pg_catalog."default",
    event_time timestamp with time zone,
    username text COLLATE pg_catalog."default",
    affected_username text COLLATE pg_catalog."default",
    target_type text COLLATE pg_catalog."default",
    target_name text COLLATE pg_catalog."default",
    component text COLLATE pg_catalog."default",
    event_name text COLLATE pg_catalog."default",
    description text COLLATE pg_catalog."default",
    origin text COLLATE pg_catalog."default",
    ip_address text COLLATE pg_catalog."default",
    CONSTRAINT clean_data_pkey PRIMARY KEY (row_id),
    CONSTRAINT clean_data_batch_id_fkey FOREIGN KEY (batch_id)
        REFERENCES public.batches (batch_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE NO ACTION,
    CONSTRAINT clean_data_raw_row_id_fkey FOREIGN KEY (raw_row_id)
        REFERENCES public.raw_data (row_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE NO ACTION
)