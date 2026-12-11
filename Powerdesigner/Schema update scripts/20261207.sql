-- PowerDesigner 16.6 | PostgreSQL 9.x physical model | 2026-12-07
-- Reverse-engineer this file and merge the tables and references into the existing PDM.
-- Source: the PostgreSQL 18 snapshot plus migration 022 for supplementary rejects.
-- Identity columns use serial types in this model. The curriculum and three reject
-- unique keys show their columns here. In PostgreSQL 18 they use NULLS NOT DISTINCT.

CREATE TABLE public.batch_source_files (
    batch_id bigint NOT NULL,
    source_file_id bigint NOT NULL,
    CONSTRAINT batch_source_files_pkey PRIMARY KEY (batch_id, source_file_id)
);

CREATE TABLE public.batch_supplementary_files (
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL,
    CONSTRAINT batch_supplementary_files_pkey PRIMARY KEY (batch_id, supplementary_file_id)
);

CREATE TABLE public.batches (
    batch_id bigserial NOT NULL,
    load_started_at timestamp with time zone DEFAULT now() NOT NULL,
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
    fact_row_count bigint,
    previously_loaded_row_count integer,
    source_type text,
    CONSTRAINT batches_clean_row_count_check CHECK (((clean_row_count IS NULL) OR (clean_row_count >= 0))),
    CONSTRAINT batches_fact_row_count_check CHECK ((fact_row_count >= 0)),
    CONSTRAINT batches_invalid_row_count_check CHECK ((invalid_row_count >= 0)),
    CONSTRAINT batches_previously_loaded_row_count_check CHECK ((previously_loaded_row_count >= 0)),
    CONSTRAINT batches_raw_row_count_check CHECK (((raw_row_count IS NULL) OR (raw_row_count >= 0))),
    CONSTRAINT batches_status_check CHECK ((status = ANY (ARRAY['created'::text, 'loading'::text, 'processing'::text, 'completed'::text, 'failed'::text, 'deleted'::text, 'retry'::text]))),
    CONSTRAINT batches_type_check CHECK ((source_type = ANY (ARRAY['moodle_logs'::text, 'participants'::text, 'results'::text, 'timetable'::text]))),
    CONSTRAINT batches_pkey PRIMARY KEY (batch_id)
);

CREATE TABLE public.clean_logs_data (
    clean_id bigserial NOT NULL,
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
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT clean_data_batch_source_file_row_uk UNIQUE (batch_id, source_file_id, source_row_number),
    CONSTRAINT clean_data_pkey PRIMARY KEY (clean_id)
);

CREATE TABLE public.clean_participants_data (
    participant_id bigserial NOT NULL,
    username_ref text,
    neptun_code text,
    internal_course_id bigint,
    course_code text,
    course_type text,
    supplementary_file_id bigint,
    source_row_number bigint,
    source_item_number integer,
    batch_id bigint NOT NULL,
    CONSTRAINT clean_participants_lineage_check CHECK ((((supplementary_file_id IS NULL) AND (source_row_number IS NULL) AND (source_item_number IS NULL)) OR ((supplementary_file_id IS NOT NULL) AND (source_row_number IS NOT NULL) AND (source_item_number IS NOT NULL) AND (source_item_number > 0)))),
    CONSTRAINT clean_participants_data_pkey PRIMARY KEY (participant_id)
);

CREATE TABLE public.clean_results_data (
    clean_result_id bigserial NOT NULL,
    subject_key text,
    academic_year text,
    semester text,
    username_ref text,
    neptun_code text,
    value text,
    type text,
    date date,
    supplementary_file_id bigint,
    source_row_number bigint,
    source_item_number integer,
    batch_id bigint NOT NULL,
    CONSTRAINT clean_results_lineage_check CHECK ((((supplementary_file_id IS NULL) AND (source_row_number IS NULL) AND (source_item_number IS NULL)) OR ((supplementary_file_id IS NOT NULL) AND (source_row_number IS NOT NULL) AND (source_item_number IS NOT NULL) AND (source_item_number > 0)))),
    CONSTRAINT clean_results_data_pkey PRIMARY KEY (clean_result_id)
);

CREATE TABLE public.clean_timetable_data (
    clean_timetable_id bigserial NOT NULL,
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
    filename text,
    supplementary_file_id bigint,
    source_row_number bigint,
    source_item_number integer,
    batch_id bigint NOT NULL,
    CONSTRAINT clean_timetable_lineage_check CHECK ((((supplementary_file_id IS NULL) AND (source_row_number IS NULL) AND (source_item_number IS NULL)) OR ((supplementary_file_id IS NOT NULL) AND (source_row_number IS NOT NULL) AND (source_item_number IS NOT NULL) AND (source_item_number > 0)))),
    CONSTRAINT timetable_time_check CHECK ((end_time > start_time)),
    CONSTRAINT clean_timetable_pkey PRIMARY KEY (clean_timetable_id)
);

CREATE TABLE public.course_groups (
    course_group_id bigserial NOT NULL,
    course_id bigint NOT NULL,
    course_code text,
    course_type text,
    CONSTRAINT course_groups_course_group_uk UNIQUE (course_id, course_code, course_type),
    CONSTRAINT course_groups_pkey PRIMARY KEY (course_group_id)
);

CREATE TABLE public.course_student_activity_summary (
    course_id bigint NOT NULL,
    user_id bigint NOT NULL,
    total_events integer NOT NULL,
    active_weeks integer NOT NULL,
    first_activity_at timestamp with time zone,
    last_activity_at timestamp with time zone,
    events_per_active_week numeric(12,6),
    active_week_share numeric(12,6),
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT course_student_activity_summary_pkey PRIMARY KEY (course_id, user_id)
);

CREATE TABLE public.course_weekly_activity (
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
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT course_weekly_activity_pkey PRIMARY KEY (course_id, week_start)
);

CREATE TABLE public.courses (
    subject_id bigint NOT NULL,
    semester_id bigint NOT NULL,
    internal_course_id bigint,
    enrolled_users integer,
    total_events integer,
    active_weeks integer,
    is_inactive boolean,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    course_id bigserial NOT NULL,
    activity_pattern text,
    activity_pattern_reason text,
    activity_peak_week_count integer,
    activity_peak_to_avg_ratio numeric(12,6),
    first_half_event_share numeric(12,6),
    second_half_event_share numeric(12,6),
    active_week_share numeric(12,6),
    activity_intensity text,
    activity_intensity_reason text,
    total_events_per_enrolled_student numeric(12,6),
    CONSTRAINT courses_pkey PRIMARY KEY (course_id),
    CONSTRAINT courses_unique UNIQUE (subject_id, semester_id, internal_course_id)
);

CREATE TABLE public.curriculums (
    curriculum_id bigserial NOT NULL,
    programme_code text NOT NULL,
    study_semester text,
    study_year text,
    CONSTRAINT curriculums_check CHECK ((num_nonnulls(study_semester, study_year) >= 1)),
    CONSTRAINT curriculums_study_semester_check CHECK ((study_semester ~ '^[1-9][0-9]*$'::text)),
    CONSTRAINT curriculums_study_year_check CHECK ((study_year ~ '^(I|II|III|IV|V|VI|VII|VIII|IX|X)[.]$'::text)),
    CONSTRAINT curriculums_pkey PRIMARY KEY (curriculum_id),
    CONSTRAINT curriculums_programme_code_study_semester_study_year_key UNIQUE (programme_code, study_semester, study_year)
);

CREATE TABLE public.dim_component (
    component_id bigserial NOT NULL,
    component text NOT NULL,
    CONSTRAINT dim_component_pkey PRIMARY KEY (component_id),
    CONSTRAINT dim_component_uk UNIQUE (component)
);

CREATE TABLE public.dim_event_name (
    event_name_id bigserial NOT NULL,
    event_name text NOT NULL,
    CONSTRAINT dim_event_name_pkey PRIMARY KEY (event_name_id),
    CONSTRAINT dim_event_name_uk UNIQUE (event_name)
);

CREATE TABLE public.dim_ip_address (
    ip_address_id bigserial NOT NULL,
    ip_address text NOT NULL,
    ip_origin text,
    is_internal boolean,
    CONSTRAINT dim_ip_address_pkey PRIMARY KEY (ip_address_id),
    CONSTRAINT dim_ip_address_uk UNIQUE (ip_address)
);

CREATE TABLE public.dim_origin (
    origin_id bigserial NOT NULL,
    origin text NOT NULL,
    CONSTRAINT dim_origin_pkey PRIMARY KEY (origin_id),
    CONSTRAINT dim_origin_uk UNIQUE (origin)
);

CREATE TABLE public.dim_semester (
    semester_id bigserial NOT NULL,
    academic_year text,
    semester text,
    teaching_period_start date NOT NULL,
    teaching_period_end date NOT NULL,
    first_teaching_day date NOT NULL,
    exam_period_start date NOT NULL,
    exam_period_end date NOT NULL,
    CONSTRAINT dim_semester_pkey PRIMARY KEY (semester_id),
    CONSTRAINT dim_semester_unique UNIQUE (academic_year, semester)
);

CREATE TABLE public.dim_target (
    target_id bigserial NOT NULL,
    target_type text NOT NULL,
    target_name text,
    parent_course_id bigint NOT NULL,
    CONSTRAINT dim_target_pkey PRIMARY KEY (target_id),
    CONSTRAINT uq_dim_target UNIQUE (target_type, target_name, parent_course_id)
);

CREATE TABLE public.dim_user (
    user_id bigserial NOT NULL,
    username_ref text NOT NULL,
    user_role text,
    internal_user_id bigint,
    neptun_code text,
    CONSTRAINT dim_user_internal_user_id_uk UNIQUE (username_ref, internal_user_id),
    CONSTRAINT dim_user_neptun_code_uk UNIQUE (neptun_code),
    CONSTRAINT dim_user_pkey PRIMARY KEY (user_id)
);

CREATE TABLE public.enrollment_groups (
    group_enrollment_id bigserial NOT NULL,
    enrollment_id bigint NOT NULL,
    course_group_id bigint NOT NULL,
    CONSTRAINT enrollment_groups_pkey PRIMARY KEY (group_enrollment_id),
    CONSTRAINT enrollment_groups_unique UNIQUE (enrollment_id, course_group_id)
);

CREATE TABLE public.enrollments (
    enrollment_id bigserial NOT NULL,
    user_id bigint NOT NULL,
    course_id bigint NOT NULL,
    role_id integer,
    enrolled_at timestamp with time zone,
    unenrolled_at timestamp with time zone,
    is_currently_enrolled boolean DEFAULT true NOT NULL,
    source_event_count integer DEFAULT 0 NOT NULL,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT enrollment_pkey PRIMARY KEY (enrollment_id),
    CONSTRAINT enrollment_unique UNIQUE (user_id, course_id)
);

CREATE TABLE public.etl_rejected_rows (
    rejection_id bigserial NOT NULL,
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
    rejected_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT etl_rejected_rows_pkey PRIMARY KEY (rejection_id)
);

CREATE TABLE public.event_fact (
    event_id bigserial NOT NULL,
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
    source_file_id bigint,
    CONSTRAINT event_fact_clean_id_uk UNIQUE (clean_id),
    CONSTRAINT event_fact_pkey PRIMARY KEY (event_id)
);

CREATE TABLE public.timetable (
    timetable_id bigserial NOT NULL,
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
    classroom_capacity integer,
    CONSTRAINT timetable_time_bound_check CHECK ((end_time > start_time)),
    CONSTRAINT timetable_pkey PRIMARY KEY (timetable_id),
    CONSTRAINT timetable_unique UNIQUE (clean_timetable_id)
);

CREATE TABLE public.raw_logs_data (
    raw_id bigserial NOT NULL,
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
    ingested_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT raw_data_pkey PRIMARY KEY (raw_id),
    CONSTRAINT uq_raw_source_row UNIQUE (source_file_id, source_row_number)
);

CREATE TABLE public.raw_participants_data (
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    payload jsonb NOT NULL,
    rejection_reason text,
    CONSTRAINT raw_participants_data_payload_check CHECK ((jsonb_typeof(payload) = 'object'::text)),
    CONSTRAINT raw_participants_data_source_row_number_check CHECK ((source_row_number > 0)),
    CONSTRAINT raw_participants_data_pkey PRIMARY KEY (supplementary_file_id, source_row_number)
);

CREATE TABLE public.raw_results_data (
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    payload jsonb NOT NULL,
    rejection_reason text,
    CONSTRAINT raw_results_data_payload_check CHECK ((jsonb_typeof(payload) = 'object'::text)),
    CONSTRAINT raw_results_data_source_row_number_check CHECK ((source_row_number > 0)),
    CONSTRAINT raw_results_data_pkey PRIMARY KEY (supplementary_file_id, source_row_number)
);

CREATE TABLE public.raw_source_files (
    source_file_id bigserial NOT NULL,
    original_filename text NOT NULL,
    archive_path text NOT NULL,
    sha256 character(64) NOT NULL,
    file_size_bytes bigint NOT NULL,
    registered_at timestamp with time zone DEFAULT now() NOT NULL,
    ingestion_status text DEFAULT 'registered'::text NOT NULL,
    imported_row_count bigint,
    ingestion_started_at timestamp with time zone,
    ingestion_finished_at timestamp with time zone,
    ingestion_error text,
    archived_at timestamp with time zone,
    CONSTRAINT chk_raw_ingestion_status CHECK ((ingestion_status = ANY (ARRAY['registered'::text, 'importing'::text, 'completed'::text, 'failed'::text]))),
    CONSTRAINT chk_sha256_lowercase CHECK (((sha256)::text = lower((sha256)::text))),
    CONSTRAINT raw_source_files_pkey PRIMARY KEY (source_file_id),
    CONSTRAINT raw_source_files_sha256_key UNIQUE (sha256)
);

CREATE TABLE public.raw_timetable_data (
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    payload jsonb NOT NULL,
    rejection_reason text,
    CONSTRAINT raw_timetable_data_payload_check CHECK ((jsonb_typeof(payload) = 'object'::text)),
    CONSTRAINT raw_timetable_data_source_row_number_check CHECK ((source_row_number > 0)),
    CONSTRAINT raw_timetable_data_pkey PRIMARY KEY (supplementary_file_id, source_row_number)
);

CREATE TABLE public.results (
    result_id bigserial NOT NULL,
    course_id bigint NOT NULL,
    user_id bigint NOT NULL,
    value text,
    type text,
    date date,
    CONSTRAINT results_pkey PRIMARY KEY (result_id)
);

CREATE TABLE public.semester_calendar (
    academic_year text NOT NULL,
    semester text NOT NULL,
    teaching_period_start date NOT NULL,
    teaching_period_end date NOT NULL,
    first_teaching_day date NOT NULL,
    exam_period_start date NOT NULL,
    exam_period_end date NOT NULL,
    CONSTRAINT semester_calendar_check CHECK (((first_teaching_day >= teaching_period_start) AND (first_teaching_day <= teaching_period_end))),
    CONSTRAINT semester_calendar_check1 CHECK ((exam_period_start <= exam_period_end)),
    CONSTRAINT semester_calendat_pk PRIMARY KEY (academic_year, semester)
);

CREATE TABLE public.student_course_component_activity (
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
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT scca_active_days_check CHECK (((active_days >= 0) AND (active_days <= 1))),
    CONSTRAINT scca_distinct_event_names_check CHECK (((distinct_event_names >= 0) AND (distinct_event_names <= event_count))),
    CONSTRAINT scca_event_count_check CHECK ((event_count >= 0)),
    CONSTRAINT scca_event_time_check CHECK ((first_event_time <= last_event_time)),
    CONSTRAINT student_course_component_activity_pkey PRIMARY KEY (course_id, user_id, day_start, component_id, target_id)
);

CREATE TABLE public.subject_curriculums (
    subject_id bigint NOT NULL,
    curriculum_id bigint NOT NULL,
    semester_id bigint NOT NULL,
    CONSTRAINT subject_curriculums_pkey PRIMARY KEY (subject_id, curriculum_id, semester_id)
);

CREATE TABLE public.subjects (
    subject_id bigserial NOT NULL,
    subject_name text,
    subject_key text,
    subject_category text,
    level text,
    language text,
    is_relevant boolean,
    CONSTRAINT subjects_pk PRIMARY KEY (subject_id),
    CONSTRAINT unique_subject UNIQUE (subject_name, subject_key)
);

CREATE TABLE public.supplementary_source_files (
    supplementary_file_id bigserial NOT NULL,
    source_type text NOT NULL,
    original_filename text NOT NULL,
    archive_path text NOT NULL,
    sha256 character(64) NOT NULL,
    file_size_bytes bigint NOT NULL,
    registered_at timestamp with time zone DEFAULT clock_timestamp() NOT NULL,
    ingestion_status text DEFAULT 'registered'::text NOT NULL,
    imported_row_count integer,
    clean_output_row_count integer,
    ingestion_started_at timestamp with time zone,
    ingestion_finished_at timestamp with time zone,
    ingestion_error text,
    archived_at timestamp with time zone,
    CONSTRAINT supplementary_source_files_clean_output_row_count_check CHECK ((clean_output_row_count >= 0)),
    CONSTRAINT supplementary_source_files_file_size_bytes_check CHECK ((file_size_bytes >= 0)),
    CONSTRAINT supplementary_source_files_imported_row_count_check CHECK ((imported_row_count >= 0)),
    CONSTRAINT supplementary_source_files_ingestion_status_check CHECK ((ingestion_status = ANY (ARRAY['registered'::text, 'importing'::text, 'completed'::text, 'failed'::text]))),
    CONSTRAINT supplementary_source_files_sha256_check CHECK ((sha256 ~ '^[0-9a-f]{64}$'::text)),
    CONSTRAINT supplementary_source_files_source_type_check CHECK ((source_type = ANY (ARRAY['participants'::text, 'results'::text, 'timetable'::text]))),
    CONSTRAINT supplementary_source_files_identity_key UNIQUE (source_type, original_filename, sha256),
    CONSTRAINT supplementary_source_files_pkey PRIMARY KEY (supplementary_file_id)
);

CREATE TABLE public.target_activity_summary (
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
    post_finish_view_events bigint,
    CONSTRAINT target_activity_summary_pkey PRIMARY KEY (target_id)
);

CREATE TABLE public.user_role_codes (
    role_id integer NOT NULL,
    role_name text NOT NULL,
    role_name_hu text NOT NULL,
    CONSTRAINT user_role_codes_pkey PRIMARY KEY (role_id),
    CONSTRAINT user_role_codes_role_name_hu_key UNIQUE (role_name_hu),
    CONSTRAINT user_role_codes_role_name_key UNIQUE (role_name)
);

CREATE TABLE public.etl_rejected_participants (
    rejection_id bigserial NOT NULL,
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    source_item_number integer CHECK (source_item_number > 0),
    rejection_reason text NOT NULL CHECK (rejection_reason ~ '[^[:space:]]'),
    rejected_at timestamp with time zone NOT NULL DEFAULT now(),
    UNIQUE (batch_id, supplementary_file_id, source_row_number, source_item_number),
    CONSTRAINT etl_rejected_participants_pkey PRIMARY KEY (rejection_id)
);

CREATE TABLE public.etl_rejected_results (
    rejection_id bigserial NOT NULL,
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    source_item_number integer CHECK (source_item_number > 0),
    rejection_reason text NOT NULL CHECK (rejection_reason ~ '[^[:space:]]'),
    rejected_at timestamp with time zone NOT NULL DEFAULT now(),
    UNIQUE (batch_id, supplementary_file_id, source_row_number, source_item_number),
    CONSTRAINT etl_rejected_results_pkey PRIMARY KEY (rejection_id)
);

CREATE TABLE public.etl_rejected_timetable (
    rejection_id bigserial NOT NULL,
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    source_item_number integer CHECK (source_item_number > 0),
    rejection_reason text NOT NULL CHECK (rejection_reason ~ '[^[:space:]]'),
    rejected_at timestamp with time zone NOT NULL DEFAULT now(),
    UNIQUE (batch_id, supplementary_file_id, source_row_number, source_item_number),
    CONSTRAINT etl_rejected_timetable_pkey PRIMARY KEY (rejection_id)
);

ALTER TABLE public.batch_source_files ADD CONSTRAINT batch_source_files_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id) ON DELETE CASCADE;

ALTER TABLE public.batch_source_files ADD CONSTRAINT batch_source_files_file_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);

ALTER TABLE public.batch_supplementary_files ADD CONSTRAINT batch_supplementary_files_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id) ON DELETE CASCADE;

ALTER TABLE public.batch_supplementary_files ADD CONSTRAINT batch_supplementary_files_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);

ALTER TABLE public.clean_logs_data ADD CONSTRAINT clean_data_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);

ALTER TABLE public.clean_logs_data ADD CONSTRAINT clean_logs_data_raw_id_fkey FOREIGN KEY (raw_id) REFERENCES public.raw_logs_data(raw_id);

ALTER TABLE public.clean_participants_data ADD CONSTRAINT clean_participants_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);

ALTER TABLE public.clean_participants_data ADD CONSTRAINT clean_participants_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);

ALTER TABLE public.clean_participants_data ADD CONSTRAINT clean_participants_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_participants_data(supplementary_file_id, source_row_number);

ALTER TABLE public.clean_results_data ADD CONSTRAINT clean_results_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);

ALTER TABLE public.clean_results_data ADD CONSTRAINT clean_results_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);

ALTER TABLE public.clean_results_data ADD CONSTRAINT clean_results_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_results_data(supplementary_file_id, source_row_number);

ALTER TABLE public.clean_timetable_data ADD CONSTRAINT clean_timetable_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);

ALTER TABLE public.clean_timetable_data ADD CONSTRAINT clean_timetable_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);

ALTER TABLE public.clean_timetable_data ADD CONSTRAINT clean_timetable_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_timetable_data(supplementary_file_id, source_row_number);

ALTER TABLE public.course_groups ADD CONSTRAINT course_groups_course_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.course_student_activity_summary ADD CONSTRAINT course_student_activity_summary_course_id FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.course_student_activity_summary ADD CONSTRAINT course_student_activity_summary_user_id FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);

ALTER TABLE public.course_weekly_activity ADD CONSTRAINT course_weekly_activity_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.courses ADD CONSTRAINT courses_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES public.dim_semester(semester_id);

ALTER TABLE public.courses ADD CONSTRAINT courses_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.subjects(subject_id);

ALTER TABLE public.dim_target ADD CONSTRAINT dim_target_parent_course_id_fkey FOREIGN KEY (parent_course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.enrollment_groups ADD CONSTRAINT enrollment_course_group_id_fkey FOREIGN KEY (course_group_id) REFERENCES public.course_groups(course_group_id);

ALTER TABLE public.enrollments ADD CONSTRAINT enrollment_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.enrollment_groups ADD CONSTRAINT enrollment_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES public.enrollments(enrollment_id);

ALTER TABLE public.enrollments ADD CONSTRAINT enrollment_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.dim_ip_address(ip_address_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_aff_user_id_fkey FOREIGN KEY (affected_user_id) REFERENCES public.dim_user(user_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_clean_id_fkey FOREIGN KEY (clean_id) REFERENCES public.clean_logs_data(clean_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_component_id_fkey FOREIGN KEY (component_id) REFERENCES public.dim_component(component_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_event_name_id_fkey FOREIGN KEY (event_name_id) REFERENCES public.dim_event_name(event_name_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_origin_id_fkey FOREIGN KEY (origin_id) REFERENCES public.dim_origin(origin_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES public.dim_semester(semester_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.subjects(subject_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_target_id_fkey FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);

ALTER TABLE public.event_fact ADD CONSTRAINT event_fact_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);

ALTER TABLE public.enrollments ADD CONSTRAINT fk_enrollments_user_role FOREIGN KEY (role_id) REFERENCES public.user_role_codes(role_id);

ALTER TABLE public.etl_rejected_rows ADD CONSTRAINT fk_etl_rejected_rows_batch FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);

ALTER TABLE public.raw_logs_data ADD CONSTRAINT raw_data_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);

ALTER TABLE public.raw_participants_data ADD CONSTRAINT raw_participants_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);

ALTER TABLE public.raw_results_data ADD CONSTRAINT raw_results_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);

ALTER TABLE public.raw_timetable_data ADD CONSTRAINT raw_timetable_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);

ALTER TABLE public.results ADD CONSTRAINT results_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.results ADD CONSTRAINT results_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);

ALTER TABLE public.student_course_component_activity ADD CONSTRAINT scca_component_fkey FOREIGN KEY (component_id) REFERENCES public.dim_component(component_id);

ALTER TABLE public.student_course_component_activity ADD CONSTRAINT scca_course_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.student_course_component_activity ADD CONSTRAINT scca_target_fkey FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);

ALTER TABLE public.student_course_component_activity ADD CONSTRAINT scca_user_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);

ALTER TABLE public.subject_curriculums ADD CONSTRAINT subject_curriculums_curriculum_id_fkey FOREIGN KEY (curriculum_id) REFERENCES public.curriculums(curriculum_id);

ALTER TABLE public.subject_curriculums ADD CONSTRAINT subject_curriculums_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES public.dim_semester(semester_id);

ALTER TABLE public.subject_curriculums ADD CONSTRAINT subject_curriculums_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.subjects(subject_id);

ALTER TABLE public.target_activity_summary ADD CONSTRAINT target_activity_summary_target_id_fkey FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);

ALTER TABLE public.timetable ADD CONSTRAINT timetable_clean_id_fkey FOREIGN KEY (clean_timetable_id) REFERENCES public.clean_timetable_data(clean_timetable_id);

ALTER TABLE public.timetable ADD CONSTRAINT timetable_course_group_id_fkey FOREIGN KEY (course_group_id) REFERENCES public.course_groups(course_group_id);

ALTER TABLE public.timetable ADD CONSTRAINT timetable_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);

ALTER TABLE public.etl_rejected_participants ADD CONSTRAINT etl_rejected_participants_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files (batch_id, supplementary_file_id);

ALTER TABLE public.etl_rejected_participants ADD CONSTRAINT etl_rejected_participants_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_participants_data (supplementary_file_id, source_row_number);

ALTER TABLE public.etl_rejected_results ADD CONSTRAINT etl_rejected_results_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files (batch_id, supplementary_file_id);

ALTER TABLE public.etl_rejected_results ADD CONSTRAINT etl_rejected_results_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_results_data (supplementary_file_id, source_row_number);

ALTER TABLE public.etl_rejected_timetable ADD CONSTRAINT etl_rejected_timetable_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files (batch_id, supplementary_file_id);

ALTER TABLE public.etl_rejected_timetable ADD CONSTRAINT etl_rejected_timetable_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_timetable_data (supplementary_file_id, source_row_number);
