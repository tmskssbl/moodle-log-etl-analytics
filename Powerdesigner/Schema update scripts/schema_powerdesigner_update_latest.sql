-- PowerDesigner update script generated from latest schema.sql
-- Use this as the current database definition for Update Model from Script / Reverse Engineer.
-- Preserves base tables, PK/UQ/FK constraints, and useful btree indexes.
-- Removed PostgreSQL dump/session/procedure/sequence noise.

CREATE TABLE alteryx_clean_stage (
    clean_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    event_time timestamp with time zone,
    username_ref text,
    affected_username_ref text,
    subject_name text,
    course_key text,
    component text,
    target_type text,
    target_name text,
    event_name text,
    description text,
    origin text,
    ip_address_ref text,
    ip_origin text
);

CREATE TABLE batches (
    batch_id bigint NOT NULL,
    source_type text,
    CONSTRAINT batches_source_type_check CHECK (source_type IN ('logs', 'participants', 'results', 'timetable')),
    CONSTRAINT batches_source_type_required CHECK (source_type IS NOT NULL OR status IN ('created', 'failed', 'deleted')),
    source_file text NOT NULL,
    load_started_at timestamp with time zone DEFAULT now() CONSTRAINT batches_loaded_at_not_null NOT NULL,
    raw_row_count integer,
    clean_row_count integer,
    load_finished_at timestamp with time zone,
    status text DEFAULT 'created'::text NOT NULL,
    current_step text,
    invalid_row_count integer DEFAULT 0 NOT NULL,
    error_message text,
    error_sqlstate text,
    error_detail text,
    error_hint text,
    error_context text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    source_file_id bigint,
    CONSTRAINT batches_clean_row_count_check CHECK (((clean_row_count IS NULL) OR (clean_row_count >= 0))),
    CONSTRAINT batches_invalid_row_count_check CHECK ((invalid_row_count >= 0)),
    CONSTRAINT batches_raw_row_count_check CHECK (((raw_row_count IS NULL) OR (raw_row_count >= 0))),
    CONSTRAINT batches_status_check CHECK ((status = ANY (ARRAY['created'::text, 'loading'::text, 'processing'::text, 'completed'::text, 'failed'::text, 'deleted'::text, 'retry'::text])))
);

CREATE TABLE clean_data (
    clean_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    event_time timestamp with time zone,
    username_ref text,
    affected_username_ref text,
    subject_name text,
    course_key text,
    component text,
    target_type text,
    target_name text,
    event_name text,
    description text,
    origin text,
    ip_address_ref text,
    ip_origin text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE course_batch_status (
    batch_id bigint NOT NULL,
    subject_id bigint NOT NULL,
    enrolled_users integer,
    total_events integer,
    active_weeks integer,
    is_inactive boolean,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    course_key text,
    course_version_id bigint NOT NULL,
    activity_pattern text,
    activity_pattern_reason text,
    activity_peak_week_count integer,
    activity_peak_to_avg_ratio numeric(12,6),
    first_half_event_share numeric(12,6),
    second_half_event_share numeric(12,6),
    active_week_share numeric(12,6),
    activity_intensity text,
    activity_intensity_reason text,
    total_events_per_enrolled_student numeric(12,6)
);

CREATE TABLE course_enrollment_fact (
    user_id bigint NOT NULL,
    enrolled_at timestamp with time zone,
    unenrolled_at timestamp with time zone,
    is_currently_enrolled boolean DEFAULT true NOT NULL,
    source_event_count integer DEFAULT 0 NOT NULL,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    course_version_id bigint NOT NULL,
    role_id integer
);

CREATE TABLE course_student_activity_summary (
    course_version_id bigint NOT NULL,
    user_id bigint NOT NULL,
    total_events integer NOT NULL,
    active_weeks integer NOT NULL,
    first_activity_at timestamp with time zone,
    last_activity_at timestamp with time zone,
    events_per_active_week numeric(12,6),
    active_week_share numeric(12,6),
    calculated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE course_weekly_activity (
    course_version_id bigint NOT NULL,
    week_start timestamp with time zone NOT NULL,
    event_count integer NOT NULL,
    currently_enrolled_students integer,
    ever_enrolled_students integer,
    active_students_week integer NOT NULL,
    total_course_events integer NOT NULL,
    norm_by_course_total numeric(12,6),
    events_per_active_student numeric(12,6),
    active_student_share_of_peak numeric(12,6),
    event_count_vs_avg_week_proxy numeric(12,6),
    events_per_currently_enrolled_student numeric(12,6),
    active_share_of_currently_enrolled numeric(12,6),
    calculated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE csv_import (
    source_row_number bigint NOT NULL,
    course_name text,
    event_time_raw text,
    user_full_name text,
    affected_user text,
    event_context text,
    component text,
    event_name text,
    description text,
    origin text,
    ip_address text,
    ip_origin text
);

CREATE TABLE dim_component (
    component_id bigint NOT NULL,
    component text NOT NULL
);

CREATE TABLE dim_event_name (
    event_name_id bigint NOT NULL,
    event_name text NOT NULL
);

CREATE TABLE dim_ip_address (
    ip_address_id bigint NOT NULL,
    ip_address text NOT NULL,
    ip_origin text,
    is_internal boolean
);

CREATE TABLE dim_origin (
    origin_id bigint NOT NULL,
    origin text NOT NULL
);

CREATE TABLE dim_semester (
    semester_code text NOT NULL,
    academic_year text NOT NULL,
    semester text NOT NULL,
    start_date date,
    end_date date,
    batch_id bigint NOT NULL
);

CREATE TABLE dim_subject (
    subject_id bigint NOT NULL,
    subject_name text,
    subject_category text,
    is_relevant boolean
);

CREATE TABLE dim_target (
    target_id bigint NOT NULL,
    target_type text NOT NULL,
    target_name text,
    parent_course_version_id bigint NOT NULL
);

CREATE TABLE dim_user (
    user_id bigint NOT NULL,
    username_ref text CONSTRAINT dim_user_user_ref_not_null NOT NULL,
    user_role text
);

CREATE TABLE etl_rejected_rows (
    rejection_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    event_time_raw text,
    username_ref text,
    affected_username_ref text,
    subject_name text,
    course_key text,
    component text,
    target_type text,
    target_name text,
    event_name_raw text,
    origin text,
    ip_address_ref text,
    invalid_event_time boolean DEFAULT false NOT NULL,
    invalid_subject_name boolean DEFAULT false NOT NULL,
    invalid_course_key boolean DEFAULT false NOT NULL,
    invalid_target_type boolean DEFAULT false NOT NULL,
    invalid_other_target boolean DEFAULT false NOT NULL,
    invalid_username boolean DEFAULT false NOT NULL,
    invalid_ip_origin boolean DEFAULT false NOT NULL,
    invalid_unknown_ip_origin boolean DEFAULT false NOT NULL,
    invalid_ip boolean DEFAULT false NOT NULL,
    invalid_origin boolean DEFAULT false NOT NULL,
    invalid_component boolean DEFAULT false NOT NULL,
    invalid_event_name_mapping boolean DEFAULT false NOT NULL,
    invalid_event_type_mapping boolean DEFAULT false NOT NULL,
    invalid_duplicate boolean DEFAULT false NOT NULL,
    rejected_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE event_fact (
    event_id bigint NOT NULL,
    clean_id bigint,
    batch_id bigint,
    event_time timestamp with time zone,
    user_id bigint,
    affected_user_id bigint,
    subject_id bigint,
    course_version_id bigint,
    component_id bigint,
    target_id bigint,
    event_name_id bigint,
    origin_id bigint,
    address_id bigint
);

CREATE TABLE raw_data (
    raw_id bigint NOT NULL,
    source_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    course_name text,
    event_time_raw text,
    user_full_name text,
    affected_user text,
    event_context text,
    component text,
    event_name text,
    description text,
    origin text,
    ip_address text,
    ip_origin text,
    ingested_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE raw_source_files (
    source_file_id bigint NOT NULL,
    original_filename text NOT NULL,
    archive_path text NOT NULL,
    sha256 character(64) NOT NULL,
    file_size_bytes bigint NOT NULL,
    archived_at timestamp with time zone DEFAULT now() NOT NULL,
    ingestion_status text DEFAULT 'registered'::text NOT NULL,
    imported_row_count bigint,
    ingestion_started_at timestamp with time zone,
    ingestion_finished_at timestamp with time zone,
    ingestion_error text,
    CONSTRAINT chk_raw_ingestion_status CHECK ((ingestion_status = ANY (ARRAY['registered'::text, 'importing'::text, 'completed'::text, 'failed'::text]))),
    CONSTRAINT chk_sha256_lowercase CHECK (((sha256)::text = lower((sha256)::text)))
);

CREATE TABLE student_course_component_activity (
    course_version_id bigint NOT NULL,
    user_id bigint NOT NULL,
    day_start timestamp with time zone NOT NULL,
    component_id bigint NOT NULL,
    target_id bigint NOT NULL,
    event_count integer NOT NULL,
    distinct_event_names integer,
    active_days integer,
    first_event_time timestamp with time zone,
    last_event_time timestamp with time zone,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE target_activity_summary (
    target_id bigint NOT NULL,
    student_count integer,
    event_count bigint,
    activity_window_minutes numeric,
    peak_30min_students integer,
    peak_30min_student_share numeric,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    non_view_event_count bigint,
    distinct_event_names_active integer,
    first_non_view_event_time timestamp with time zone,
    last_non_view_event_time timestamp with time zone,
    post_finish_view_events bigint
);

ALTER TABLE alteryx_clean_stage
    ADD CONSTRAINT alteryx_clean_stage_batch_source_row_uk UNIQUE (batch_id, source_row_number);

ALTER TABLE alteryx_clean_stage
    ADD CONSTRAINT alteryx_clean_stage_pkey PRIMARY KEY (clean_id);

ALTER TABLE batches
    ADD CONSTRAINT batches_pkey PRIMARY KEY (batch_id);

ALTER TABLE clean_data
    ADD CONSTRAINT clean_data_batch_source_row_uk UNIQUE (batch_id, source_row_number);

ALTER TABLE clean_data
    ADD CONSTRAINT clean_data_pkey PRIMARY KEY (clean_id);

ALTER TABLE course_batch_status
    ADD CONSTRAINT course_batch_status_pkey PRIMARY KEY (course_version_id);

ALTER TABLE course_enrollment_fact
    ADD CONSTRAINT course_enrollment_fact_pkey PRIMARY KEY (course_version_id, user_id);

ALTER TABLE course_student_activity_summary
    ADD CONSTRAINT course_student_activity_summary_pkey PRIMARY KEY (course_version_id, user_id);

ALTER TABLE course_batch_status
    ADD CONSTRAINT course_version_unique UNIQUE (batch_id, subject_id, course_key);

ALTER TABLE course_weekly_activity
    ADD CONSTRAINT course_weekly_activity_pkey PRIMARY KEY (course_version_id, week_start);

ALTER TABLE dim_component
    ADD CONSTRAINT dim_component_pkey PRIMARY KEY (component_id);

ALTER TABLE dim_component
    ADD CONSTRAINT dim_component_uk UNIQUE (component);

ALTER TABLE dim_event_name
    ADD CONSTRAINT dim_event_name_pkey PRIMARY KEY (event_name_id);

ALTER TABLE dim_event_name
    ADD CONSTRAINT dim_event_name_uk UNIQUE (event_name);

ALTER TABLE dim_ip_address
    ADD CONSTRAINT dim_ip_address_pkey PRIMARY KEY (ip_address_id);

ALTER TABLE dim_ip_address
    ADD CONSTRAINT dim_ip_address_uk UNIQUE (ip_address);

ALTER TABLE dim_origin
    ADD CONSTRAINT dim_origin_pkey PRIMARY KEY (origin_id);

ALTER TABLE dim_origin
    ADD CONSTRAINT dim_origin_uk UNIQUE (origin);

ALTER TABLE dim_semester
    ADD CONSTRAINT dim_semester_pkey PRIMARY KEY (batch_id);

ALTER TABLE dim_semester
    ADD CONSTRAINT dim_semester_semester_code_key UNIQUE (semester_code);

ALTER TABLE dim_subject
    ADD CONSTRAINT dim_subject_pkey PRIMARY KEY (subject_id);

ALTER TABLE dim_subject
    ADD CONSTRAINT dim_subject_unique_subject_name UNIQUE (subject_name);

ALTER TABLE dim_target
    ADD CONSTRAINT dim_target_pkey PRIMARY KEY (target_id);

ALTER TABLE dim_user
    ADD CONSTRAINT dim_user_pkey PRIMARY KEY (user_id);

ALTER TABLE dim_user
    ADD CONSTRAINT dim_user_uk UNIQUE (username_ref);

ALTER TABLE etl_rejected_rows
    ADD CONSTRAINT etl_rejected_rows_pkey PRIMARY KEY (rejection_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_clean_id_uk UNIQUE (clean_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_pkey PRIMARY KEY (event_id);

ALTER TABLE raw_data
    ADD CONSTRAINT raw_data_pkey PRIMARY KEY (raw_id);

ALTER TABLE raw_source_files
    ADD CONSTRAINT raw_source_files_pkey PRIMARY KEY (source_file_id);

ALTER TABLE raw_source_files
    ADD CONSTRAINT raw_source_files_sha256_key UNIQUE (sha256);

ALTER TABLE student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_pkey PRIMARY KEY (course_version_id, user_id, day_start, component_id, target_id);

ALTER TABLE target_activity_summary
    ADD CONSTRAINT target_activity_summary_pkey PRIMARY KEY (target_id);

ALTER TABLE dim_target
    ADD CONSTRAINT uq_dim_target UNIQUE (target_type, target_name, parent_course_version_id);

ALTER TABLE raw_data
    ADD CONSTRAINT uq_raw_source_row UNIQUE (source_file_id, source_row_number);

ALTER TABLE alteryx_clean_stage
    ADD CONSTRAINT alteryx_clean_stage_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);

ALTER TABLE batches
    ADD CONSTRAINT batches_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES raw_source_files(source_file_id);

ALTER TABLE clean_data
    ADD CONSTRAINT clean_data_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);

ALTER TABLE course_batch_status
    ADD CONSTRAINT course_batch_status_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);

ALTER TABLE course_batch_status
    ADD CONSTRAINT course_batch_status_course_id_fkey FOREIGN KEY (subject_id) REFERENCES dim_subject(subject_id);

ALTER TABLE course_enrollment_fact
    ADD CONSTRAINT course_enrollment_fact_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES course_batch_status(course_version_id);

ALTER TABLE course_enrollment_fact
    ADD CONSTRAINT course_enrollment_fact_user_id_fkey FOREIGN KEY (user_id) REFERENCES dim_user(user_id);

ALTER TABLE course_weekly_activity
    ADD CONSTRAINT course_weekly_activity_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES course_batch_status(course_version_id);

ALTER TABLE course_student_activity_summary
    ADD CONSTRAINT csas_course_version_fk FOREIGN KEY (course_version_id) REFERENCES course_batch_status(course_version_id);

ALTER TABLE course_student_activity_summary
    ADD CONSTRAINT csas_user_fk FOREIGN KEY (user_id) REFERENCES dim_user(user_id);

ALTER TABLE dim_semester
    ADD CONSTRAINT dim_semester_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);

ALTER TABLE dim_target
    ADD CONSTRAINT dim_target_parent_course_version_id_fkey FOREIGN KEY (parent_course_version_id) REFERENCES course_batch_status(course_version_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_address_id_fkey FOREIGN KEY (address_id) REFERENCES dim_ip_address(ip_address_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_affected_user_id_fkey FOREIGN KEY (affected_user_id) REFERENCES dim_user(user_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_component_id_fkey FOREIGN KEY (component_id) REFERENCES dim_component(component_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES course_batch_status(course_version_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_event_name_id_fkey FOREIGN KEY (event_name_id) REFERENCES dim_event_name(event_name_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_origin_id_fkey FOREIGN KEY (origin_id) REFERENCES dim_origin(origin_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES dim_subject(subject_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_target_id_fkey FOREIGN KEY (target_id) REFERENCES dim_target(target_id);

ALTER TABLE event_fact
    ADD CONSTRAINT event_fact_user_id_fkey FOREIGN KEY (user_id) REFERENCES dim_user(user_id);

ALTER TABLE etl_rejected_rows
    ADD CONSTRAINT fk_etl_rejected_rows_batch FOREIGN KEY (batch_id) REFERENCES batches(batch_id);

ALTER TABLE target_activity_summary
    ADD CONSTRAINT fk_target_activity_summary_target FOREIGN KEY (target_id) REFERENCES dim_target(target_id);

ALTER TABLE raw_data
    ADD CONSTRAINT raw_data_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES raw_source_files(source_file_id);

ALTER TABLE student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_component_id_fkey FOREIGN KEY (component_id) REFERENCES dim_component(component_id);

ALTER TABLE student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES course_batch_status(course_version_id);

ALTER TABLE student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_target_id_fkey FOREIGN KEY (target_id) REFERENCES dim_target(target_id);

ALTER TABLE student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_user_id_fkey FOREIGN KEY (user_id) REFERENCES dim_user(user_id);

CREATE INDEX idx_batches_source_file_id ON batches USING btree (source_file_id);

CREATE INDEX idx_clean_data_batch_id ON clean_data USING btree (batch_id);

CREATE INDEX idx_clean_data_event_time ON clean_data USING btree (event_time);

CREATE INDEX idx_clean_data_subject_course ON clean_data USING btree (subject_name, course_key);

CREATE INDEX idx_clean_data_username ON clean_data USING btree (username_ref);

CREATE INDEX idx_event_fact_course_time ON event_fact USING btree (subject_id, event_time);

CREATE INDEX idx_event_fact_subject_time ON event_fact USING btree (subject_id, event_time);

CREATE INDEX idx_event_fact_time ON event_fact USING btree (event_time);
