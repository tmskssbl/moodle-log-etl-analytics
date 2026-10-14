--
-- Name: alteryx_clean_stage; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.alteryx_clean_stage (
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


--
-- Name: alteryx_clean_stage_clean_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.alteryx_clean_stage ALTER COLUMN clean_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.alteryx_clean_stage_clean_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: batches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.batches (
    batch_id bigint NOT NULL,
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
    CONSTRAINT batches_status_check CHECK ((status = ANY (ARRAY['created'::text, 'loading'::text, 'processing'::text, 'completed'::text, 'failed'::text, 'deleted'::text])))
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
-- Name: clean_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.clean_data (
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


--
-- Name: clean_data_clean_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.clean_data ALTER COLUMN clean_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.clean_data_clean_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: course_batch_status; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.course_batch_status (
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


--
-- Name: course_batch_status_course_version_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.course_batch_status ALTER COLUMN course_version_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.course_batch_status_course_version_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: course_enrollment_fact; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.course_enrollment_fact (
    user_id bigint NOT NULL,
    enrolled_at timestamp with time zone,
    unenrolled_at timestamp with time zone,
    is_currently_enrolled boolean DEFAULT true NOT NULL,
    source_event_count integer DEFAULT 0 NOT NULL,
    calculated_at timestamp with time zone DEFAULT now() NOT NULL,
    course_version_id bigint NOT NULL,
    role_id integer
);


--
-- Name: course_student_activity_summary; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.course_student_activity_summary (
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


--
-- Name: course_weekly_activity; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.course_weekly_activity (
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


--
-- Name: csv_import; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.csv_import (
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


--
-- Name: csv_import_source_row_number_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.csv_import ALTER COLUMN source_row_number ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.csv_import_source_row_number_seq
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
    semester_code text NOT NULL,
    academic_year text NOT NULL,
    semester text NOT NULL,
    start_date date,
    end_date date,
    batch_id bigint NOT NULL
);


--
-- Name: dim_subject; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.dim_subject (
    subject_id bigint NOT NULL,
    subject_name text,
    subject_category text,
    is_relevant boolean
);


--
-- Name: dim_subject_subject_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.dim_subject ALTER COLUMN subject_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.dim_subject_subject_id_seq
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
    parent_course_version_id bigint NOT NULL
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
    username_ref text CONSTRAINT dim_user_user_ref_not_null NOT NULL,
    user_role text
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
-- Name: etl_rejected_rows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.etl_rejected_rows (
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


--
-- Name: etl_rejected_rows_rejection_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.etl_rejected_rows_rejection_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: etl_rejected_rows_rejection_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.etl_rejected_rows_rejection_id_seq OWNED BY public.etl_rejected_rows.rejection_id;


--
-- Name: event_fact; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_fact (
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
-- Name: raw_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.raw_data (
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


--
-- Name: raw_data_raw_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.raw_data ALTER COLUMN raw_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.raw_data_raw_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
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
    archived_at timestamp with time zone DEFAULT now() NOT NULL,
    ingestion_status text DEFAULT 'registered'::text NOT NULL,
    imported_row_count bigint,
    ingestion_started_at timestamp with time zone,
    ingestion_finished_at timestamp with time zone,
    ingestion_error text,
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
-- Name: student_course_component_activity; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.student_course_component_activity (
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
-- Name: etl_rejected_rows rejection_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_rows ALTER COLUMN rejection_id SET DEFAULT nextval('public.etl_rejected_rows_rejection_id_seq'::regclass);


