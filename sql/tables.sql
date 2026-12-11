--
-- Name: batch_source_files; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.batch_source_files (
    batch_id bigint NOT NULL,
    source_file_id bigint NOT NULL
);


--
-- Name: batch_supplementary_files; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.batch_supplementary_files (
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL
);


--
-- Name: batches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.batches (
    batch_id bigint NOT NULL,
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
    fact_row_count bigint,
    previously_loaded_row_count integer,
    source_type text,
    cleaning_duration_ms bigint,
    missing_row_count bigint,
    duplicate_row_count bigint,
    reconciliation_passed boolean,
    CONSTRAINT batches_clean_row_count_check CHECK (((clean_row_count IS NULL) OR (clean_row_count >= 0))),
    CONSTRAINT batches_cleaning_duration_ms_check CHECK ((cleaning_duration_ms >= 0)),
    CONSTRAINT batches_duplicate_row_count_check CHECK ((duplicate_row_count >= 0)),
    CONSTRAINT batches_fact_row_count_check CHECK ((fact_row_count >= 0)),
    CONSTRAINT batches_invalid_row_count_check CHECK ((invalid_row_count >= 0)),
    CONSTRAINT batches_missing_row_count_check CHECK ((missing_row_count >= 0)),
    CONSTRAINT batches_previously_loaded_row_count_check CHECK ((previously_loaded_row_count >= 0)),
    CONSTRAINT batches_raw_row_count_check CHECK (((raw_row_count IS NULL) OR (raw_row_count >= 0))),
    CONSTRAINT batches_status_check CHECK ((status = ANY (ARRAY['created'::text, 'loading'::text, 'processing'::text, 'completed'::text, 'failed'::text, 'deleted'::text, 'retry'::text]))),
    CONSTRAINT batches_type_check CHECK ((source_type = ANY (ARRAY['moodle_logs'::text, 'participants'::text, 'results'::text, 'timetable'::text])))
);


--
-- Name: batches_batch_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.batches_batch_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: batches_batch_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.batches_batch_id_seq OWNED BY public.batches.batch_id;


--
-- Name: batches_batch_id_seq1; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.batches ALTER COLUMN batch_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.batches_batch_id_seq1
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: clean_logs_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.clean_logs_data (
    clean_id bigint CONSTRAINT clean_data_clean_id_not_null NOT NULL,
    raw_id bigint,
    batch_id bigint CONSTRAINT clean_data_batch_id_not_null NOT NULL,
    source_file_id bigint,
    source_row_number bigint CONSTRAINT clean_data_source_row_number_not_null NOT NULL,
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
    created_at timestamp with time zone DEFAULT now() CONSTRAINT clean_data_created_at_not_null NOT NULL
);


--
-- Name: clean_data_clean_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.clean_logs_data ALTER COLUMN clean_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.clean_data_clean_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: clean_participants_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.clean_participants_data (
    participant_id bigint NOT NULL,
    username_ref text,
    neptun_code text,
    internal_course_id bigint,
    course_code text,
    course_type text,
    supplementary_file_id bigint,
    source_row_number bigint,
    source_item_number integer,
    batch_id bigint NOT NULL,
    CONSTRAINT clean_participants_lineage_check CHECK ((((supplementary_file_id IS NULL) AND (source_row_number IS NULL) AND (source_item_number IS NULL)) OR ((supplementary_file_id IS NOT NULL) AND (source_row_number IS NOT NULL) AND (source_item_number IS NOT NULL) AND (source_item_number > 0))))
);


--
-- Name: clean_participants_data_participant_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.clean_participants_data ALTER COLUMN participant_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.clean_participants_data_participant_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: clean_results_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.clean_results_data (
    clean_result_id bigint NOT NULL,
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
    CONSTRAINT clean_results_lineage_check CHECK ((((supplementary_file_id IS NULL) AND (source_row_number IS NULL) AND (source_item_number IS NULL)) OR ((supplementary_file_id IS NOT NULL) AND (source_row_number IS NOT NULL) AND (source_item_number IS NOT NULL) AND (source_item_number > 0))))
);


--
-- Name: clean_results_data_clean_result_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.clean_results_data ALTER COLUMN clean_result_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.clean_results_data_clean_result_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: clean_timetable_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.clean_timetable_data (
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
    filename text,
    supplementary_file_id bigint,
    source_row_number bigint,
    source_item_number integer,
    batch_id bigint NOT NULL,
    CONSTRAINT clean_timetable_lineage_check CHECK ((((supplementary_file_id IS NULL) AND (source_row_number IS NULL) AND (source_item_number IS NULL)) OR ((supplementary_file_id IS NOT NULL) AND (source_row_number IS NOT NULL) AND (source_item_number IS NOT NULL) AND (source_item_number > 0)))),
    CONSTRAINT timetable_time_check CHECK ((end_time > start_time))
);


--
-- Name: clean_timetable_data_clean_timetable_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.clean_timetable_data ALTER COLUMN clean_timetable_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.clean_timetable_data_clean_timetable_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: course_groups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.course_groups (
    course_group_id bigint NOT NULL,
    course_id bigint NOT NULL,
    course_code text,
    course_type text
);


--
-- Name: course_groups_course_group_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.course_groups ALTER COLUMN course_group_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.course_groups_course_group_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: course_student_activity_summary; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.course_student_activity_summary (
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


--
-- Name: course_weekly_activity; Type: TABLE; Schema: public; Owner: -
--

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
    iso_week integer GENERATED ALWAYS AS ((EXTRACT(week FROM (week_start AT TIME ZONE 'Europe/Budapest'::text)))::integer) STORED NOT NULL,
    iso_year integer GENERATED ALWAYS AS ((EXTRACT(isoyear FROM (week_start AT TIME ZONE 'Europe/Budapest'::text)))::integer) STORED NOT NULL
);


--
-- Name: courses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.courses (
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


--
-- Name: courses_course_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.courses ALTER COLUMN course_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.courses_course_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: curriculums; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.curriculums (
    curriculum_id bigint NOT NULL,
    programme_code text NOT NULL,
    study_semester text,
    study_year text,
    CONSTRAINT curriculums_check CHECK ((num_nonnulls(study_semester, study_year) >= 1)),
    CONSTRAINT curriculums_study_semester_check CHECK ((study_semester ~ '^[1-9][0-9]*$'::text)),
    CONSTRAINT curriculums_study_year_check CHECK ((study_year ~ '^(I|II|III|IV|V|VI|VII|VIII|IX|X)[.]$'::text))
);


--
-- Name: curriculums_curriculum_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.curriculums ALTER COLUMN curriculum_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.curriculums_curriculum_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: dim_component; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_component (
    component_id bigint NOT NULL,
    component text NOT NULL
);


--
-- Name: dim_component_component_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_component ALTER COLUMN component_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_component_component_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: dim_event_name; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_event_name (
    event_name_id bigint NOT NULL,
    event_name text NOT NULL
);


--
-- Name: dim_event_name_event_name_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_event_name ALTER COLUMN event_name_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_event_name_event_name_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: dim_ip_address; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_ip_address (
    ip_address_id bigint NOT NULL,
    ip_address text NOT NULL,
    ip_origin text,
    is_internal boolean
);


--
-- Name: dim_ip_address_ip_address_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_ip_address ALTER COLUMN ip_address_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_ip_address_ip_address_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: dim_origin; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_origin (
    origin_id bigint NOT NULL,
    origin text NOT NULL
);


--
-- Name: dim_origin_origin_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_origin ALTER COLUMN origin_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_origin_origin_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: dim_semester; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_semester (
    semester_id bigint NOT NULL,
    academic_year text,
    semester text,
    teaching_period_start date NOT NULL,
    teaching_period_end date NOT NULL,
    first_teaching_day date NOT NULL,
    exam_period_start date NOT NULL,
    exam_period_end date NOT NULL
);


--
-- Name: dim_semester_semester_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_semester ALTER COLUMN semester_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_semester_semester_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: dim_target; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_target (
    target_id bigint NOT NULL,
    target_type text NOT NULL,
    target_name text,
    parent_course_id bigint NOT NULL
);


--
-- Name: dim_target_target_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_target ALTER COLUMN target_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_target_target_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: dim_user; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_user (
    user_id bigint NOT NULL,
    username_ref text NOT NULL,
    user_role text,
    internal_user_id bigint,
    neptun_code text
);


--
-- Name: dim_user_user_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_user ALTER COLUMN user_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_user_user_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: enrollment_groups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.enrollment_groups (
    group_enrollment_id bigint NOT NULL,
    enrollment_id bigint NOT NULL,
    course_group_id bigint NOT NULL
);


--
-- Name: enrollment_groups_group_enrollment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.enrollment_groups ALTER COLUMN group_enrollment_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.enrollment_groups_group_enrollment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: enrollments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.enrollments (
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


--
-- Name: enrollments_enrollment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.enrollments ALTER COLUMN enrollment_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.enrollments_enrollment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: etl_rejected_participants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etl_rejected_participants (
    rejection_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    source_item_number integer,
    rejection_reason text NOT NULL,
    rejected_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT etl_rejected_participants_rejection_reason_check CHECK ((rejection_reason ~ '[^[:space:]]'::text)),
    CONSTRAINT etl_rejected_participants_source_item_number_check CHECK ((source_item_number > 0))
);


--
-- Name: etl_rejected_participants_rejection_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.etl_rejected_participants ALTER COLUMN rejection_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.etl_rejected_participants_rejection_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: etl_rejected_results; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etl_rejected_results (
    rejection_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    source_item_number integer,
    rejection_reason text NOT NULL,
    rejected_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT etl_rejected_results_rejection_reason_check CHECK ((rejection_reason ~ '[^[:space:]]'::text)),
    CONSTRAINT etl_rejected_results_source_item_number_check CHECK ((source_item_number > 0))
);


--
-- Name: etl_rejected_results_rejection_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.etl_rejected_results ALTER COLUMN rejection_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.etl_rejected_results_rejection_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: etl_rejected_rows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etl_rejected_rows (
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
    invalid_target_type_mapping boolean DEFAULT false CONSTRAINT etl_rejected_rows_invalid_event_type_mapping_not_null NOT NULL,
    invalid_duplicate boolean DEFAULT false NOT NULL,
    rejected_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: etl_rejected_rows_rejection_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.etl_rejected_rows ALTER COLUMN rejection_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.etl_rejected_rows_rejection_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: etl_rejected_timetable; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etl_rejected_timetable (
    rejection_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    source_item_number integer,
    rejection_reason text NOT NULL,
    rejected_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT etl_rejected_timetable_rejection_reason_check CHECK ((rejection_reason ~ '[^[:space:]]'::text)),
    CONSTRAINT etl_rejected_timetable_source_item_number_check CHECK ((source_item_number > 0))
);


--
-- Name: etl_rejected_timetable_rejection_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.etl_rejected_timetable ALTER COLUMN rejection_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.etl_rejected_timetable_rejection_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: etl_run_batches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etl_run_batches (
    run_id bigint NOT NULL,
    batch_id bigint NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    CONSTRAINT etl_run_batches_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'processing'::text, 'completed'::text, 'failed'::text])))
);


--
-- Name: etl_runs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etl_runs (
    run_id bigint NOT NULL,
    started_at timestamp with time zone DEFAULT clock_timestamp() NOT NULL,
    finished_at timestamp with time zone,
    status text DEFAULT 'running'::text NOT NULL,
    ingestion_duration_ms bigint,
    cleaning_duration_ms bigint,
    warehouse_duration_ms bigint,
    reconciliation_duration_ms bigint,
    aggregate_refresh_duration_ms bigint,
    mv_refresh_duration_ms bigint,
    refreshed_course_count bigint,
    error_message text,
    empty_run boolean DEFAULT false NOT NULL,
    memory_limit_mb integer,
    CONSTRAINT etl_runs_aggregate_refresh_duration_ms_check CHECK ((aggregate_refresh_duration_ms >= 0)),
    CONSTRAINT etl_runs_cleaning_duration_ms_check CHECK ((cleaning_duration_ms >= 0)),
    CONSTRAINT etl_runs_ingestion_duration_ms_check CHECK ((ingestion_duration_ms >= 0)),
    CONSTRAINT etl_runs_mv_refresh_duration_ms_check CHECK ((mv_refresh_duration_ms >= 0)),
    CONSTRAINT etl_runs_reconciliation_duration_ms_check CHECK ((reconciliation_duration_ms >= 0)),
    CONSTRAINT etl_runs_refreshed_course_count_check CHECK ((refreshed_course_count >= 0)),
    CONSTRAINT etl_runs_status_check CHECK ((status = ANY (ARRAY['running'::text, 'completed'::text, 'partially_completed'::text, 'failed'::text]))),
    CONSTRAINT etl_runs_time_check CHECK ((finished_at >= started_at)),
    CONSTRAINT etl_runs_warehouse_duration_ms_check CHECK ((warehouse_duration_ms >= 0))
);


--
-- Name: etl_runs_run_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.etl_runs ALTER COLUMN run_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.etl_runs_run_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: event_fact; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_fact (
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


--
-- Name: timetable; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.timetable (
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
    classroom_capacity integer,
    CONSTRAINT timetable_time_bound_check CHECK ((end_time > start_time))
);


--
-- Name: event_fact_event_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.event_fact ALTER COLUMN event_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.event_fact_event_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: raw_logs_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.raw_logs_data (
    raw_id bigint CONSTRAINT raw_data_raw_id_not_null NOT NULL,
    source_file_id bigint CONSTRAINT raw_data_source_file_id_not_null NOT NULL,
    source_row_number bigint CONSTRAINT raw_data_source_row_number_not_null NOT NULL,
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
    ingested_at timestamp with time zone DEFAULT now() CONSTRAINT raw_data_ingested_at_not_null NOT NULL
);


--
-- Name: raw_data_raw_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.raw_logs_data ALTER COLUMN raw_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.raw_data_raw_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: raw_participants_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.raw_participants_data (
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    payload jsonb NOT NULL,
    rejection_reason text,
    CONSTRAINT raw_participants_data_payload_check CHECK ((jsonb_typeof(payload) = 'object'::text)),
    CONSTRAINT raw_participants_data_source_row_number_check CHECK ((source_row_number > 0))
);


--
-- Name: raw_results_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.raw_results_data (
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    payload jsonb NOT NULL,
    rejection_reason text,
    CONSTRAINT raw_results_data_payload_check CHECK ((jsonb_typeof(payload) = 'object'::text)),
    CONSTRAINT raw_results_data_source_row_number_check CHECK ((source_row_number > 0))
);


--
-- Name: raw_source_files; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.raw_source_files (
    source_file_id bigint NOT NULL,
    original_filename text NOT NULL,
    archive_path text NOT NULL,
    sha256 character(64) NOT NULL,
    file_size_bytes bigint NOT NULL,
    registered_at timestamp with time zone DEFAULT now() CONSTRAINT raw_source_files_archived_at_not_null NOT NULL,
    ingestion_status text DEFAULT 'registered'::text NOT NULL,
    imported_row_count bigint,
    ingestion_started_at timestamp with time zone,
    ingestion_finished_at timestamp with time zone,
    ingestion_error text,
    archived_at timestamp with time zone,
    CONSTRAINT chk_raw_ingestion_status CHECK ((ingestion_status = ANY (ARRAY['registered'::text, 'importing'::text, 'completed'::text, 'failed'::text]))),
    CONSTRAINT chk_sha256_lowercase CHECK (((sha256)::text = lower((sha256)::text)))
);


--
-- Name: raw_source_files_source_file_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.raw_source_files ALTER COLUMN source_file_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.raw_source_files_source_file_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: raw_timetable_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.raw_timetable_data (
    supplementary_file_id bigint NOT NULL,
    source_row_number bigint NOT NULL,
    payload jsonb NOT NULL,
    rejection_reason text,
    CONSTRAINT raw_timetable_data_payload_check CHECK ((jsonb_typeof(payload) = 'object'::text)),
    CONSTRAINT raw_timetable_data_source_row_number_check CHECK ((source_row_number > 0))
);


--
-- Name: results; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.results (
    result_id bigint NOT NULL,
    course_id bigint NOT NULL,
    user_id bigint NOT NULL,
    value text,
    type text,
    date date
);


--
-- Name: results_result_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.results ALTER COLUMN result_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.results_result_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: semester_calendar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.semester_calendar (
    academic_year text NOT NULL,
    semester text NOT NULL,
    teaching_period_start date NOT NULL,
    teaching_period_end date NOT NULL,
    first_teaching_day date NOT NULL,
    exam_period_start date NOT NULL,
    exam_period_end date NOT NULL,
    CONSTRAINT semester_calendar_check CHECK (((first_teaching_day >= teaching_period_start) AND (first_teaching_day <= teaching_period_end))),
    CONSTRAINT semester_calendar_check1 CHECK ((exam_period_start <= exam_period_end))
);


--
-- Name: student_course_component_activity; Type: TABLE; Schema: public; Owner: -
--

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
    week_start timestamp with time zone GENERATED ALWAYS AS ((date_trunc('week'::text, (day_start AT TIME ZONE 'Europe/Budapest'::text)) AT TIME ZONE 'Europe/Budapest'::text)) STORED NOT NULL,
    iso_week integer GENERATED ALWAYS AS ((EXTRACT(week FROM (day_start AT TIME ZONE 'Europe/Budapest'::text)))::integer) STORED NOT NULL,
    iso_year integer GENERATED ALWAYS AS ((EXTRACT(isoyear FROM (day_start AT TIME ZONE 'Europe/Budapest'::text)))::integer) STORED NOT NULL,
    CONSTRAINT scca_active_days_check CHECK (((active_days >= 0) AND (active_days <= 1))),
    CONSTRAINT scca_distinct_event_names_check CHECK (((distinct_event_names >= 0) AND (distinct_event_names <= event_count))),
    CONSTRAINT scca_event_count_check CHECK ((event_count >= 0)),
    CONSTRAINT scca_event_time_check CHECK ((first_event_time <= last_event_time))
);


--
-- Name: subject_curriculums; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.subject_curriculums (
    subject_id bigint NOT NULL,
    curriculum_id bigint NOT NULL,
    semester_id bigint NOT NULL
);


--
-- Name: subjects; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.subjects (
    subject_id bigint NOT NULL,
    subject_name text,
    subject_key text,
    subject_category text,
    level text,
    language text,
    is_relevant boolean
);


--
-- Name: subjects_subject_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.subjects ALTER COLUMN subject_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.subjects_subject_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: supplementary_source_files; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.supplementary_source_files (
    supplementary_file_id bigint NOT NULL,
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
    CONSTRAINT supplementary_source_files_source_type_check CHECK ((source_type = ANY (ARRAY['participants'::text, 'results'::text, 'timetable'::text])))
);


--
-- Name: supplementary_source_files_supplementary_file_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.supplementary_source_files ALTER COLUMN supplementary_file_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.supplementary_source_files_supplementary_file_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: target_activity_summary; Type: TABLE; Schema: public; Owner: -
--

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
    post_finish_view_events bigint
);


--
-- Name: timetable_timetable_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.timetable ALTER COLUMN timetable_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.timetable_timetable_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: user_role_codes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_role_codes (
    role_id integer NOT NULL,
    role_name text NOT NULL,
    role_name_hu text NOT NULL
);


--
-- Name: v_course_ids; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.v_course_ids (
    "array" bigint[]
);


