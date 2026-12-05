--
-- Name: set_linked_batch_source_type(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_linked_batch_source_type() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_type text;
BEGIN
    IF TG_TABLE_NAME = 'batch_source_files' THEN
        v_type := 'logs';
    ELSE
        SELECT f.source_type INTO STRICT v_type
        FROM public.supplementary_source_files AS f
        WHERE f.supplementary_file_id = NEW.supplementary_file_id
        FOR SHARE;
    END IF;

    UPDATE public.batches AS b SET source_type = v_type
    WHERE b.batch_id = NEW.batch_id
      AND (b.source_type IS NULL OR b.source_type = v_type);
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Batch % cannot be linked to a % file', NEW.batch_id, v_type;
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: claim_moodle_batch(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_moodle_batch(p_source_file_id bigint) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
BEGIN
    -- Serialize claims for the same file, including retries after a failure.
    PERFORM 1
    FROM public.raw_source_files AS f
    WHERE f.source_file_id = p_source_file_id
      AND f.ingestion_status = 'completed'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Source file % does not exist or raw ingestion is incomplete', p_source_file_id
            USING ERRCODE = '22023';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.batch_source_files AS link
        JOIN public.batches AS b ON b.batch_id = link.batch_id
        WHERE link.source_file_id = p_source_file_id
          AND b.status IN ('created', 'loading', 'processing', 'completed', 'retry')
    ) THEN
        RETURN NULL;
    END IF;

    SELECT created_batch_id INTO STRICT v_batch_id
    FROM public.create_batch(p_source_file_id);

    RETURN v_batch_id;
END;
$$;


--
-- Name: claim_supplementary_batch(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_supplementary_batch(p_supplementary_file_id bigint) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_clean_count integer;
    v_batch_id bigint;
BEGIN
    -- Serialize processing claims for a staged file.
    SELECT f.clean_output_row_count
    INTO v_clean_count
    FROM public.supplementary_source_files AS f
    WHERE f.supplementary_file_id = p_supplementary_file_id
      AND f.ingestion_status = 'completed'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Supplementary file % does not exist or raw staging is incomplete',
            p_supplementary_file_id USING ERRCODE = '22023';
    END IF;

    IF v_clean_count IS NOT NULL OR EXISTS (
        SELECT 1
        FROM public.batch_supplementary_files AS link
        JOIN public.batches AS b ON b.batch_id = link.batch_id
        WHERE link.supplementary_file_id = p_supplementary_file_id
          AND b.status IN ('created', 'loading', 'processing', 'completed', 'retry')
    ) THEN
        RETURN NULL;
    END IF;

    v_batch_id := public.create_batch();

    INSERT INTO public.batch_supplementary_files (batch_id, supplementary_file_id)
    VALUES (v_batch_id, p_supplementary_file_id);

    RETURN v_batch_id;
END;
$$;


--
-- Name: complete_batch(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.complete_batch(p_batch_id bigint) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
BEGIN
    UPDATE public.batches
    SET
        load_finished_at = now(),
        status = 'completed',
        current_step = 'completed',
        updated_at = now()
    WHERE batch_id = p_batch_id
    RETURNING batch_id INTO v_batch_id;

    RETURN v_batch_id;
END;
$$;


--
-- Name: create_batch(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_batch() RETURNS bigint
    LANGUAGE sql
    AS $$
    INSERT INTO public.batches (status, current_step, load_started_at, updated_at)
    VALUES ('created', 'batch_created', clock_timestamp(), clock_timestamp())
    RETURNING batch_id;
$$;


--
-- Name: create_batch(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_batch(p_source_file_id bigint) RETURNS TABLE(created_batch_id bigint, created_source_file text, created_source_file_id bigint)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
    v_source_file text;
BEGIN
    -- Validate source file ID.
    IF p_source_file_id IS NULL THEN
        RAISE EXCEPTION
            USING
                MESSAGE = 'source_file_id must not be NULL',
                ERRCODE = '22023';
    END IF;

    -- Retrieve the filename and verify that RAW ingestion
    -- has completed successfully.
    SELECT rsf.original_filename
    INTO v_source_file
    FROM public.raw_source_files rsf
    WHERE rsf.source_file_id = p_source_file_id
      AND rsf.ingestion_status = 'completed';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            USING
                MESSAGE = format(
                    'Source file %s does not exist or ingestion is incomplete',
                    p_source_file_id
                ),
                ERRCODE = '22023';
    END IF;

    v_batch_id := public.create_batch();

    INSERT INTO public.batch_source_files (batch_id, source_file_id)
    VALUES (v_batch_id, p_source_file_id);

    RETURN QUERY
    SELECT
        v_batch_id,
        v_source_file,
        p_source_file_id;
END;
$$;


--
-- Name: create_batch(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_batch(p_source_file text) RETURNS TABLE(created_batch_id bigint, created_source_file text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
BEGIN
    IF p_source_file IS NULL OR btrim(p_source_file) = '' THEN
        RAISE EXCEPTION
            USING
                MESSAGE = 'source_file must not be empty',
                ERRCODE = '22023';
    END IF;

    v_batch_id := public.create_batch();

    RETURN QUERY
    SELECT
        v_batch_id,
        p_source_file;
END;
$$;


--
-- Name: fail_batch(bigint, text, text, text, text, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fail_batch(p_batch_id bigint, p_current_step text, p_error_message text, p_error_sqlstate text DEFAULT NULL::text, p_error_detail text DEFAULT NULL::text, p_error_hint text DEFAULT NULL::text, p_error_context text DEFAULT NULL::text) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_id bigint;
BEGIN
    UPDATE public.batches
    SET
        load_finished_at = now(),
        status = 'failed',
        current_step = p_current_step,
        error_message = p_error_message,
        error_sqlstate = p_error_sqlstate,
        error_detail = p_error_detail,
        error_hint = p_error_hint,
        error_context = p_error_context,
        updated_at = now()
    WHERE batch_id = p_batch_id
    RETURNING batch_id INTO v_batch_id;

    RETURN v_batch_id;
END;
$$;


--
-- Name: reconcile_supplementary_batch(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.reconcile_supplementary_batch(p_batch_id bigint) RETURNS TABLE(batch_id bigint, source_type text, expected_rows bigint, matched_rows bigint, missing_rows bigint, passed boolean)
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
    v_source_type text;
    v_expected bigint;
    v_matched bigint;
BEGIN
    SELECT f.source_type INTO STRICT v_source_type
    FROM public.batch_supplementary_files b
    JOIN public.supplementary_source_files f USING (supplementary_file_id)
    WHERE b.batch_id = p_batch_id;

    CASE v_source_type
    WHEN 'participants' THEN
        SELECT COUNT(*), COUNT(*) FILTER (WHERE EXISTS (
            SELECT 1
            FROM public.dim_user u
            JOIN public.enrollments e ON e.user_id = u.user_id
            JOIN public.courses c ON c.course_id = e.course_id
            WHERE u.neptun_code = p.neptun_code
              AND c.internal_course_id = p.internal_course_id
              AND e.role_id IS NOT NULL
              AND e.is_currently_enrolled
              AND (
                  (NULLIF(BTRIM(p.course_code), '') IS NULL
                   AND NULLIF(BTRIM(p.course_type), '') IS NULL)
                  OR EXISTS (
                      SELECT 1
                      FROM public.enrollment_groups eg
                      JOIN public.course_groups cg USING (course_group_id)
                      WHERE eg.enrollment_id = e.enrollment_id
                        AND cg.course_id = c.course_id
                        AND cg.course_code = p.course_code
                        AND cg.course_type = p.course_type
                  )
              )
        ))
        INTO v_expected, v_matched
        FROM public.clean_participants_data p
        WHERE p.batch_id = p_batch_id;

    WHEN 'results' THEN
        WITH expected AS (
SELECT DISTINCT
        crd.clean_result_id,
        resolved_course.course_id,
        du.user_id,
        crd.value,
        crd.type,
        crd.date
    FROM public.clean_results_data crd

    JOIN public.dim_user du
        ON du.neptun_code = crd.neptun_code

    JOIN public.dim_semester dse
        ON dse.academic_year = crd.academic_year
       AND dse.semester = crd.semester

    JOIN LATERAL (
        SELECT MIN(co.course_id) AS course_id
        FROM public.courses co
        JOIN public.subjects s
            ON s.subject_id = co.subject_id
        WHERE s.subject_key = crd.subject_key
          AND co.semester_id = dse.semester_id
          AND (
              -- Accept a single subjectâ€“semester course.
              (
                  SELECT COUNT(*)
                  FROM public.courses candidate
                  JOIN public.subjects candidate_subject
                      ON candidate_subject.subject_id =
                         candidate.subject_id
                  WHERE candidate_subject.subject_key = crd.subject_key
                    AND candidate.semester_id = dse.semester_id
              ) = 1

              -- Otherwise narrow candidates by student enrollment.
              OR EXISTS (
                  SELECT 1
                  FROM public.enrollments en
                  WHERE en.course_id = co.course_id
                    AND en.user_id = du.user_id
              )
          )
        HAVING COUNT(*) = 1
    ) resolved_course ON true
    WHERE crd.batch_id = p_batch_id
        ), expected_counts AS (
            SELECT course_id, user_id, value, type, date, COUNT(*) AS needed
            FROM expected
            GROUP BY course_id, user_id, value, type, date
        )
        SELECT
            (SELECT COUNT(*) FROM public.clean_results_data cr
             WHERE cr.batch_id = p_batch_id),
            COALESCE(SUM(LEAST(x.needed, w.available)), 0)
        INTO v_expected, v_matched
        FROM expected_counts x
        CROSS JOIN LATERAL (
            SELECT COUNT(*) AS available
            FROM public.results w
            WHERE w.course_id = x.course_id
              AND w.user_id = x.user_id
              AND w.value IS NOT DISTINCT FROM x.value
              AND w.type IS NOT DISTINCT FROM x.type
              AND w.date IS NOT DISTINCT FROM x.date
        ) w;

    WHEN 'timetable' THEN
        WITH class_occurrences AS (SELECT
            MIN(ctd.clean_timetable_id) AS clean_timetable_id,
            ctd.academic_year,
            ctd.semester,
            ctd.subject_key,
            ctd.subject_name,
            ctd.course_code,
            ctd.course_type,
            ctd.start_time,
            ctd.end_time,
            ctd.classroom,

            MAX(ctd.week_number) AS week_number,
            MAX(ctd.day_of_week) AS day_of_week,
            MAX(ctd.duration) AS duration,
            MAX(ctd.classroom_capacity) AS classroom_capacity,

            STRING_AGG(
                DISTINCT ctd.instructor,
                '; ' ORDER BY ctd.instructor
            ) AS instructor,

            STRING_AGG(
                DISTINCT ctd.neptun_code,
                '; ' ORDER BY ctd.neptun_code
            ) AS neptun_code

        FROM public.clean_timetable_data ctd
        WHERE ctd.batch_id = p_batch_id
        GROUP BY
            ctd.academic_year,
            ctd.semester,
            ctd.subject_key,
            ctd.subject_name,
            ctd.course_code,
            ctd.course_type,
            ctd.start_time,
            ctd.end_time,
            ctd.classroom
    ),
    expected AS (
    SELECT
        ctd.clean_timetable_id,
        resolved_course.course_id,
        resolved_group.course_group_id,
        ctd.start_time,
        ctd.end_time,
        ctd.week_number,
        ctd.day_of_week,
        ctd.duration,
        ctd.instructor,
        ctd.neptun_code,
        ctd.classroom,
        ctd.classroom_capacity

    FROM class_occurrences ctd

    JOIN public.dim_semester dse
        ON dse.academic_year = ctd.academic_year
       AND dse.semester = ctd.semester

    JOIN public.subjects s
        ON s.subject_key = ctd.subject_key
       AND s.subject_name = ctd.subject_name

    -- Accept the only course, or narrow candidates by group data.
    JOIN LATERAL (
        SELECT MIN(co.course_id) AS course_id
        FROM public.courses co
        WHERE co.subject_id = s.subject_id
          AND co.semester_id = dse.semester_id
          AND (
              (
                  SELECT COUNT(*)
                  FROM public.courses candidate
                  WHERE candidate.subject_id = s.subject_id
                    AND candidate.semester_id = dse.semester_id
              ) = 1

              OR EXISTS (
                  SELECT 1
                  FROM public.course_groups cg
                  WHERE cg.course_id = co.course_id
                    AND cg.course_code = ctd.course_code
                    AND cg.course_type = ctd.course_type
              )
          )
        HAVING COUNT(*) = 1
    ) resolved_course ON true

    -- Retain classes with missing or ambiguous groups.
    LEFT JOIN LATERAL (
        SELECT MIN(cg.course_group_id) AS course_group_id
        FROM public.course_groups cg
        WHERE cg.course_id = resolved_course.course_id
          AND cg.course_code = ctd.course_code
          AND cg.course_type = ctd.course_type
        HAVING COUNT(*) = 1
    ) resolved_group ON true
    )
        SELECT
            (SELECT COUNT(*) FROM class_occurrences),
            COUNT(DISTINCT x.clean_timetable_id)
        INTO v_expected, v_matched
        FROM expected x
        JOIN public.timetable w
          ON w.clean_timetable_id = x.clean_timetable_id
         AND w.course_id = x.course_id
         AND w.course_group_id IS NOT DISTINCT FROM x.course_group_id
         AND w.start_time IS NOT DISTINCT FROM x.start_time
         AND w.end_time IS NOT DISTINCT FROM x.end_time;

    ELSE
        RAISE EXCEPTION 'Unsupported supplementary source type: %', v_source_type;
    END CASE;

    RETURN QUERY SELECT p_batch_id, v_source_type, v_expected, v_matched,
                        v_expected - v_matched, v_expected = v_matched;
END;
$$;


--
-- Name: refresh_class_timing_views(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.refresh_class_timing_views() RETURNS integer
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'public'
    AS $$
BEGIN
    REFRESH MATERIALIZED VIEW public.mv_student_class_scope;
    ANALYZE public.mv_student_class_scope;

    REFRESH MATERIALIZED VIEW public.mv_event_class_timing;
    ANALYZE public.mv_event_class_timing;

    REFRESH MATERIALIZED VIEW public.mv_student_course_class_activity;
    ANALYZE public.mv_student_course_class_activity;

    RETURN 1;
END;
$$;


--
-- Name: refresh_course_activity_for_batches(bigint[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.refresh_course_activity_for_batches(p_batch_ids bigint[]) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_batch_ids bigint[];
    v_course_ids bigint[];
    v_started_at timestamptz := clock_timestamp();
    v_step_started_at timestamptz;
    v_step text;
BEGIN
    RAISE NOTICE '[%] Refresh started | PID: % | requested batches: %',
        clock_timestamp(), pg_backend_pid(), p_batch_ids;

    v_step := 'Validate batches';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

	

    v_step := 'Analyze warehouse tables';
	v_step_started_at := clock_timestamp();
	RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

	ANALYZE public.event_fact;
	ANALYZE public.enrollments;
	ANALYZE public.courses;
	ANALYZE public.subjects;
	ANALYZE public.dim_semester;
	ANALYZE public.dim_target;
	ANALYZE public.dim_event_name;
	ANALYZE public.clean_participants_data;

	RAISE NOTICE '[%] DONE: % | elapsed: %',

	
    clock_timestamp(), v_step,
    clock_timestamp() - v_step_started_at;
	SELECT ARRAY(
        SELECT DISTINCT b.batch_id
        FROM public.batches b
        WHERE b.batch_id = ANY (p_batch_ids)
          AND (
              (b.status = 'processing'
               AND b.current_step = 'warehouse_loaded')
              OR
              (b.status = 'completed'
               AND b.current_step = 'completed')
          )
    ) INTO v_batch_ids;

    IF EXISTS (
        SELECT 1
        FROM unnest(p_batch_ids) AS requested(batch_id)
        WHERE requested.batch_id IS NOT NULL
          AND NOT (requested.batch_id = ANY (v_batch_ids))
    ) THEN
        RAISE EXCEPTION 'Refresh requires successfully loaded batch IDs';
    END IF;

    RAISE NOTICE '[%] DONE: % | elapsed: % | eligible batches: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at,
        v_batch_ids;

    v_step := 'Resolve affected courses';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    SELECT ARRAY(
        SELECT ef.course_id
        FROM public.event_fact ef
        WHERE ef.batch_id = ANY (v_batch_ids)
          AND ef.course_id IS NOT NULL

        UNION

        SELECT c.course_id
        FROM public.clean_participants_data cp
        JOIN public.courses c
            ON c.internal_course_id = cp.internal_course_id
        WHERE cp.batch_id = ANY (v_batch_ids)

        ORDER BY course_id
    ) INTO v_course_ids;

    RAISE NOTICE '[%] DONE: % | elapsed: % | affected courses: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at,
        cardinality(v_course_ids);

    IF cardinality(v_course_ids) = 0 THEN
        RAISE NOTICE '[%] Refresh skipped: no affected courses | total elapsed: %',
            clock_timestamp(), clock_timestamp() - v_started_at;
        RETURN 0;
    END IF;

    v_step := 'Acquire course locks';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    -- Serialize reporting refreshes for overlapping courses.
    PERFORM c.course_id
    FROM public.courses c
    WHERE c.course_id = ANY (v_course_ids)
    ORDER BY c.course_id
    FOR NO KEY UPDATE;

    RAISE NOTICE '[%] DONE: % | elapsed: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at;

    v_step := 'refresh_course_weekly_activity';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    CALL public.refresh_course_weekly_activity(v_course_ids);

    RAISE NOTICE '[%] DONE: % | elapsed: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at;

    v_step := 'update_courses';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    CALL public.update_courses(v_course_ids);

    RAISE NOTICE '[%] DONE: % | elapsed: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at;

    v_step := 'classify_course_activity_patterns';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    CALL public.classify_course_activity_patterns(v_course_ids);

    RAISE NOTICE '[%] DONE: % | elapsed: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at;

    v_step := 'refresh_course_student_activity_summary';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    CALL public.refresh_course_student_activity_summary(v_course_ids);

    RAISE NOTICE '[%] DONE: % | elapsed: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at;

    v_step := 'refresh_student_course_component_activity';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    CALL public.refresh_student_course_component_activity(v_course_ids);

    RAISE NOTICE '[%] DONE: % | elapsed: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at;

    v_step := 'refresh_target_activity_summary';
    v_step_started_at := clock_timestamp();
    RAISE NOTICE '[%] START: %', v_step_started_at, v_step;

    CALL public.refresh_target_activity_summary(v_course_ids);

    RAISE NOTICE '[%] DONE: % | elapsed: %',
        clock_timestamp(), v_step,
        clock_timestamp() - v_step_started_at;

    RAISE NOTICE '[%] Refresh finished | courses: % | total elapsed: %',
        clock_timestamp(),
        cardinality(v_course_ids),
        clock_timestamp() - v_started_at;

    RETURN cardinality(v_course_ids);
END;
$$;


--
-- Name: run_schema_load(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.run_schema_load(p_batch_id bigint) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
BEGIN
    CALL public.load_warehouse(p_batch_id);
    RETURN (
        SELECT batch_id
        FROM public.batches
        WHERE batch_id = p_batch_id
          AND status = 'processing'
          AND current_step = 'warehouse_loaded'
    );
END;
$$;


--
-- Name: update_batch_statistics(bigint, integer, integer, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_batch_statistics(p_batch_id bigint, p_raw_row_count integer, p_clean_row_count integer, p_invalid_row_count integer, p_previously_loaded_row_count integer) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_status text;
BEGIN
    IF p_batch_id IS NULL THEN
        RAISE EXCEPTION 'Batch ID must not be NULL'
            USING ERRCODE = '22004';
    END IF;

    IF p_raw_row_count IS NULL OR p_raw_row_count < 0 THEN
        RAISE EXCEPTION 'raw_row_count must be a non-negative integer'
            USING ERRCODE = '22023';
    END IF;

    IF p_clean_row_count IS NULL OR p_clean_row_count < 0 THEN
        RAISE EXCEPTION 'clean_row_count must be a non-negative integer'
            USING ERRCODE = '22023';
    END IF;

    IF p_invalid_row_count IS NULL OR p_invalid_row_count < 0 THEN
        RAISE EXCEPTION 'invalid_row_count must be a non-negative integer'
            USING ERRCODE = '22023';
    END IF;

    IF p_previously_loaded_row_count < 0 THEN
        RAISE EXCEPTION 'previously_loaded_row_count must be a non-negative integer'
            USING ERRCODE = '22023';
    END IF;

    IF p_clean_row_count > p_raw_row_count THEN
        RAISE EXCEPTION
            'clean_row_count (%) cannot exceed raw_row_count (%)',
            p_clean_row_count,
            p_raw_row_count
            USING ERRCODE = '22023';
    END IF;

    SELECT status
    INTO v_status
    FROM public.batches
    WHERE batch_id = p_batch_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Batch % does not exist', p_batch_id
            USING ERRCODE = 'P0002';
    END IF;

    IF v_status = 'completed' THEN
        RAISE EXCEPTION
            'Batch % has already been completed',
            p_batch_id
            USING ERRCODE = '55000';
    END IF;

    IF v_status = 'failed' THEN
        RAISE EXCEPTION
            'Batch % is marked as failed and cannot be updated',
            p_batch_id
            USING ERRCODE = '55000';
    END IF;

    UPDATE public.batches
    SET raw_row_count     = p_raw_row_count,
        clean_row_count   = p_clean_row_count,
        invalid_row_count = p_invalid_row_count,
        previously_loaded_row_count = p_previously_loaded_row_count,
        status            = 'processing',
        current_step      = 'statistics_updated',
        updated_at        = now()
    WHERE batch_id = p_batch_id;

    RETURN p_batch_id;
END;
$$;


--
-- Name: update_batch_statistics(bigint, integer, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_batch_statistics(p_batch_id bigint, p_raw_row_count integer, p_clean_row_count integer, p_invalid_row_count integer) RETURNS bigint
    LANGUAGE sql
    AS $$
    SELECT public.update_batch_statistics(p_batch_id, p_raw_row_count, p_clean_row_count,
                                          p_invalid_row_count, NULL::integer);
$$;


