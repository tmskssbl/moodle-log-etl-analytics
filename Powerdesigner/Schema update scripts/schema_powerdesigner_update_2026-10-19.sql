-- PowerDesigner model-update input: latest PostgreSQL dump (schema(2).sql)
-- Import/merge into an existing PowerDesigner PDM; DO NOT execute against the live database.
-- Includes ALL base tables and every PRIMARY KEY / UNIQUE / FOREIGN KEY.
-- Removed PostgreSQL pg_dump session directives, procedures, functions, sequences, identity machinery, and unsupported CHECK expressions.
-- Unqualified table names; no ALTER TABLE ONLY; neutralized PostgreSQL-specific defaults/options.

CREATE TABLE batches (
    batch_id bigint NOT NULL,
    source_file text NOT NULL,
    load_started_at timestamp with time zone DEFAULT now() NOT NULL,
    raw_row_count integer,
    clean_row_count integer,
    load_finished_at timestamp with time zone,
    status text DEFAULT 'created' NOT NULL,
    current_step text,
    invalid_row_count integer DEFAULT 0 NOT NULL,
    error_message text,
    error_sqlstate text,
    error_detail text,
    error_hint text,
    error_context text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    source_file_id bigint
);

CREATE TABLE clean_data (
    clean_id bigint NOT NULL,
    raw_id bigint,
    batch_id bigint NOT NULL,
    source_file_id bigint,
    source_row_number bigint NOT NULL,
    academic_year text,
    semester text,
    event_time timestamp with time zone,
    username_ref text,
    internal_user_id bigint,
    affected_username_ref text,
    internal_aff_user_id bigint,
    subject_name text,
    subject_key text,
    internal_course_id bigint,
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

CREATE TABLE clean_participants_data (
    participant_id bigint NOT NULL,
    username_ref text,
    neptun_code text,
    internal_course_id bigint,
    course_code text,
    course_type text
);

CREATE TABLE clean_results_data (
    clean_result_id bigint NOT NULL,
    subject_key text,
    academic_year text,
    semester text,
    username_ref text,
    neptun_code text,
    value text,
    type text,
    date date
);

CREATE TABLE clean_timetable_data (
    clean_timetable_id bigint NOT NULL,
    academic_year text,
    semester text,
    start_time timestamp without time zone NOT NULL,
    end_time timestamp without time zone NOT NULL,
    week_number integer,
    day_of_week text,
    duration integer,
    subject_key text,
    subject_name text,
    course_code text,
    course_type text,
    instructor text,
    neptun_code text,
    classroom text,
    classroom_capacity integer,
    timetable text,
    timetable_code text,
    intended_year text,
    intended_semester text,
    level text,
    major text,
    language text,
    filename text
);

CREATE TABLE course_groups (
    course_group_id bigint NOT NULL,
    course_id bigint NOT NULL,
    course_code text,
    course_type text
);

CREATE TABLE course_student_activity_summary (
    course_id bigint NOT NULL,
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
    course_id bigint NOT NULL,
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

CREATE TABLE courses (
    subject_id bigint NOT NULL,
    semester_id bigint NOT NULL,
    internal_course_id bigint,
    enrolled_users integer,
    total_events integer,
    active_weeks integer,
    is_inactive boolean,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    course_id bigint NOT NULL,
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
    semester_id bigint NOT NULL,
    source_file_id bigint NOT NULL,
    semester_code text NOT NULL,
    academic_year text,
    semester text,
    start_date timestamp with time zone,
    end_date timestamp with time zone
);

CREATE TABLE dim_subject (
    subject_id bigint NOT NULL,
    subject_name text,
    subject_key text,
    subject_category text,
    intended_year text,
    intended_semester text,
    level text,
    major text,
    language text,
    is_relevant boolean
);

CREATE TABLE dim_target (
    target_id bigint NOT NULL,
    target_type text NOT NULL,
    target_name text,
    parent_course_id bigint NOT NULL
);

CREATE TABLE dim_user (
    user_id bigint NOT NULL,
    username_ref text NOT NULL,
    user_role text,
    internal_user_id bigint,
    neptun_code text
);

CREATE TABLE enrollment_groups (
    group_enrollment_id bigint NOT NULL,
    enrollment_id bigint NOT NULL,
    course_group_id bigint NOT NULL
);

CREATE TABLE enrollments (
    enrollment_id bigint NOT NULL,
    user_id bigint NOT NULL,
    course_id bigint NOT NULL,
    role_id integer,
    enrolled_at timestamp with time zone,
    unenrolled_at timestamp with time zone,
    is_currently_enrolled boolean DEFAULT true NOT NULL,
    source_event_count integer DEFAULT 0 NOT NULL,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE etl_rejected_rows (
    rejection_id bigint NOT NULL,
    raw_id bigint,
    source_file_id bigint,
    batch_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    event_time_raw text,
    username_ref text,
    internal_user_id bigint,
    raw_internal_user_id text,
    affected_username_ref text,
    internal_aff_user_id bigint,
    raw_internal_aff_user_id text,
    subject_name text,
    subject_key text,
    internal_course_id bigint,
    raw_internal_course_id text,
    component text,
    target_type text,
    target_name text,
    event_name_raw text,
    origin text,
    ip_address_ref text,
    description text,
    invalid_event_time boolean DEFAULT false NOT NULL,
    invalid_subject_name boolean DEFAULT false NOT NULL,
    invalid_subject_key boolean DEFAULT false NOT NULL,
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
    semester_id bigint,
    user_id bigint,
    affected_user_id bigint,
    subject_id bigint,
    course_id bigint,
    component_id bigint,
    target_id bigint,
    event_name_id bigint,
    origin_id bigint,
    address_id bigint,
    source_file_id bigint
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
    ingestion_status text DEFAULT 'registered' NOT NULL,
    imported_row_count bigint,
    ingestion_started_at timestamp with time zone,
    ingestion_finished_at timestamp with time zone,
    ingestion_error text,
    batch_id bigint
);

CREATE TABLE results (
    result_id bigint NOT NULL,
    course_id bigint NOT NULL,
    user_id bigint NOT NULL,
    value text,
    type text,
    date date
);

CREATE TABLE student_course_component_activity (
    course_id bigint NOT NULL,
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

CREATE TABLE timetable (
    timetable_id bigint NOT NULL,
    clean_timetable_id bigint,
    course_id bigint,
    course_group_id bigint,
    start_time timestamp without time zone NOT NULL,
    end_time timestamp without time zone NOT NULL,
    week_number integer,
    day_of_week text,
    duration integer,
    instructor text,
    neptun_code text,
    classroom text,
    classroom_capacity integer
);

-- Primary keys, unique constraints, and foreign keys

ALTER TABLE batches ADD CONSTRAINT batches_pkey PRIMARY KEY (batch_id);
ALTER TABLE clean_data ADD CONSTRAINT clean_data_batch_source_file_row_uk UNIQUE (batch_id, source_file_id, source_row_number);
ALTER TABLE clean_data ADD CONSTRAINT clean_data_pkey PRIMARY KEY (clean_id);
ALTER TABLE clean_participants_data ADD CONSTRAINT clean_participants_data_pkey PRIMARY KEY (participant_id);
ALTER TABLE clean_results_data ADD CONSTRAINT clean_results_data_pkey PRIMARY KEY (clean_result_id);
ALTER TABLE clean_timetable_data ADD CONSTRAINT clean_timetable_pkey PRIMARY KEY (clean_timetable_id);
ALTER TABLE course_groups ADD CONSTRAINT course_groups_course_group_uk UNIQUE (course_id, course_code, course_type);
ALTER TABLE course_groups ADD CONSTRAINT course_groups_pkey PRIMARY KEY (course_group_id);
ALTER TABLE course_student_activity_summary ADD CONSTRAINT course_student_activity_summary_pkey PRIMARY KEY (course_id, user_id);
ALTER TABLE course_weekly_activity ADD CONSTRAINT course_weekly_activity_pkey PRIMARY KEY (course_id, week_start);
ALTER TABLE courses ADD CONSTRAINT courses_pkey PRIMARY KEY (course_id);
ALTER TABLE courses ADD CONSTRAINT courses_unique UNIQUE (subject_id, semester_id, internal_course_id);
ALTER TABLE dim_component ADD CONSTRAINT dim_component_pkey PRIMARY KEY (component_id);
ALTER TABLE dim_component ADD CONSTRAINT dim_component_uk UNIQUE (component);
ALTER TABLE dim_event_name ADD CONSTRAINT dim_event_name_pkey PRIMARY KEY (event_name_id);
ALTER TABLE dim_event_name ADD CONSTRAINT dim_event_name_uk UNIQUE (event_name);
ALTER TABLE dim_ip_address ADD CONSTRAINT dim_ip_address_pkey PRIMARY KEY (ip_address_id);
ALTER TABLE dim_ip_address ADD CONSTRAINT dim_ip_address_uk UNIQUE (ip_address);
ALTER TABLE dim_origin ADD CONSTRAINT dim_origin_pkey PRIMARY KEY (origin_id);
ALTER TABLE dim_origin ADD CONSTRAINT dim_origin_uk UNIQUE (origin);
ALTER TABLE dim_semester ADD CONSTRAINT dim_semester_pkey PRIMARY KEY (semester_id);
ALTER TABLE dim_semester ADD CONSTRAINT dim_semester_source_file_id_key UNIQUE (source_file_id);
ALTER TABLE dim_subject ADD CONSTRAINT dim_subject_pkey PRIMARY KEY (subject_id);
ALTER TABLE dim_subject ADD CONSTRAINT dim_subject_unique_subject_name UNIQUE (subject_name);
ALTER TABLE dim_target ADD CONSTRAINT dim_target_pkey PRIMARY KEY (target_id);
ALTER TABLE dim_user ADD CONSTRAINT dim_user_internal_user_id_uk UNIQUE (username_ref, internal_user_id);
ALTER TABLE dim_user ADD CONSTRAINT dim_user_neptun_code_uk UNIQUE (neptun_code);
ALTER TABLE dim_user ADD CONSTRAINT dim_user_pkey PRIMARY KEY (user_id);
ALTER TABLE enrollment_groups ADD CONSTRAINT enrollment_groups_pkey PRIMARY KEY (group_enrollment_id);
ALTER TABLE enrollment_groups ADD CONSTRAINT enrollment_groups_unique UNIQUE (enrollment_id, course_group_id);
ALTER TABLE enrollments ADD CONSTRAINT enrollment_pkey PRIMARY KEY (enrollment_id);
ALTER TABLE enrollments ADD CONSTRAINT enrollment_unique UNIQUE (user_id, course_id);
ALTER TABLE etl_rejected_rows ADD CONSTRAINT etl_rejected_rows_pkey PRIMARY KEY (rejection_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_clean_id_uk UNIQUE (clean_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_pkey PRIMARY KEY (event_id);
ALTER TABLE raw_data ADD CONSTRAINT raw_data_pkey PRIMARY KEY (raw_id);
ALTER TABLE raw_source_files ADD CONSTRAINT raw_source_files_pkey PRIMARY KEY (source_file_id);
ALTER TABLE raw_source_files ADD CONSTRAINT raw_source_files_sha256_key UNIQUE (sha256);
ALTER TABLE results ADD CONSTRAINT results_pkey PRIMARY KEY (result_id);
ALTER TABLE student_course_component_activity ADD CONSTRAINT student_course_component_activity_pkey PRIMARY KEY (course_id, user_id, day_start, component_id, target_id);
ALTER TABLE target_activity_summary ADD CONSTRAINT target_activity_summary_pkey PRIMARY KEY (target_id);
ALTER TABLE timetable ADD CONSTRAINT timetable_pkey PRIMARY KEY (timetable_id);
ALTER TABLE timetable ADD CONSTRAINT timetable_unique UNIQUE (clean_timetable_id);
ALTER TABLE dim_target ADD CONSTRAINT uq_dim_target UNIQUE (target_type, target_name, parent_course_id);
ALTER TABLE raw_data ADD CONSTRAINT uq_raw_source_row UNIQUE (source_file_id, source_row_number);
ALTER TABLE batches ADD CONSTRAINT batches_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES raw_source_files(source_file_id);
ALTER TABLE clean_data ADD CONSTRAINT clean_data_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);
ALTER TABLE course_groups ADD CONSTRAINT course_groups_course_fkey FOREIGN KEY (course_id) REFERENCES courses(course_id);
ALTER TABLE courses ADD CONSTRAINT courses_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES dim_semester(semester_id);
ALTER TABLE dim_semester ADD CONSTRAINT dim_semester_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES raw_source_files(source_file_id);
ALTER TABLE dim_target ADD CONSTRAINT dim_target_parent_course_id_fkey FOREIGN KEY (parent_course_id) REFERENCES courses(course_id);
ALTER TABLE enrollment_groups ADD CONSTRAINT enrollment_course_group_id_fkey FOREIGN KEY (course_group_id) REFERENCES course_groups(course_group_id);
ALTER TABLE enrollments ADD CONSTRAINT enrollment_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(course_id);
ALTER TABLE enrollment_groups ADD CONSTRAINT enrollment_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES enrollments(enrollment_id);
ALTER TABLE enrollments ADD CONSTRAINT enrollment_user_id_fkey FOREIGN KEY (user_id) REFERENCES dim_user(user_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_address_id_fkey FOREIGN KEY (address_id) REFERENCES dim_ip_address(ip_address_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_aff_user_id_fkey FOREIGN KEY (affected_user_id) REFERENCES dim_user(user_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_clean_id_fkey FOREIGN KEY (clean_id) REFERENCES clean_data(clean_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_component_id_fkey FOREIGN KEY (component_id) REFERENCES dim_component(component_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(course_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_event_name_id_fkey FOREIGN KEY (event_name_id) REFERENCES dim_event_name(event_name_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_origin_id_fkey FOREIGN KEY (origin_id) REFERENCES dim_origin(origin_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES dim_semester(semester_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES raw_source_files(source_file_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES dim_subject(subject_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_target_id_fkey FOREIGN KEY (target_id) REFERENCES dim_target(target_id);
ALTER TABLE event_fact ADD CONSTRAINT event_fact_user_id_fkey FOREIGN KEY (user_id) REFERENCES dim_user(user_id);
ALTER TABLE etl_rejected_rows ADD CONSTRAINT fk_etl_rejected_rows_batch FOREIGN KEY (batch_id) REFERENCES batches(batch_id);
ALTER TABLE raw_data ADD CONSTRAINT raw_data_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES raw_source_files(source_file_id);
ALTER TABLE raw_source_files ADD CONSTRAINT raw_source_files_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES batches(batch_id);
ALTER TABLE results ADD CONSTRAINT results_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(course_id);
ALTER TABLE results ADD CONSTRAINT results_user_id_fkey FOREIGN KEY (user_id) REFERENCES dim_user(user_id);
ALTER TABLE student_course_component_activity ADD CONSTRAINT scca_component_fkey FOREIGN KEY (component_id) REFERENCES dim_component(component_id);
ALTER TABLE student_course_component_activity ADD CONSTRAINT scca_course_fkey FOREIGN KEY (course_id) REFERENCES courses(course_id);
ALTER TABLE student_course_component_activity ADD CONSTRAINT scca_target_fkey FOREIGN KEY (target_id) REFERENCES dim_target(target_id);
ALTER TABLE student_course_component_activity ADD CONSTRAINT scca_user_fkey FOREIGN KEY (user_id) REFERENCES dim_user(user_id);
ALTER TABLE timetable ADD CONSTRAINT timetable_clean_id_fkey FOREIGN KEY (clean_timetable_id) REFERENCES clean_timetable_data(clean_timetable_id);
ALTER TABLE timetable ADD CONSTRAINT timetable_course_group_id_fkey FOREIGN KEY (course_group_id) REFERENCES course_groups(course_group_id);
ALTER TABLE timetable ADD CONSTRAINT timetable_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses(course_id);

-- B-tree indexes (without PostgreSQL storage parameters)
CREATE INDEX idx_batches_source_file_id ON batches (source_file_id);
CREATE INDEX idx_event_fact_course_time ON event_fact (subject_id, event_time);
CREATE INDEX idx_event_fact_subject_time ON event_fact (subject_id, event_time);
CREATE INDEX idx_event_fact_time ON event_fact (event_time);
