--
-- PostgreSQL database dump
--

\restrict Mse41FBYMsV0sGqNtvcszbHTTxPm6TjWcuwgdalylo4jRwRyEY5NgBypfyvFNyN

-- Dumped from database version 18.3
-- Dumped by pg_dump version 18.3

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: add_to_dim_component(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_component(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
	BEGIN
		INSERT INTO dim_component (component) 
			SELECT DISTINCT component 
			FROM clean_logs_data 
			WHERE batch_id = p_batch_id 
			AND component IS NOT NULL
		ON CONFLICT DO NOTHING;
	END;
$$;


--
-- Name: add_to_dim_event_name(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_event_name(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
	BEGIN		
		INSERT INTO dim_event_name (event_name) 
			SELECT DISTINCT event_name 
			FROM clean_logs_data 
			WHERE batch_id = p_batch_id 
		ON CONFLICT DO NOTHING;
	END;
$$;


--
-- Name: add_to_dim_ip_address(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_ip_address(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
	BEGIN		
		INSERT INTO dim_ip_address (ip_address, ip_origin, is_internal) 
			SELECT DISTINCT 
				ip_address_ref, 
				ip_origin, 
				CASE 
					WHEN ip_origin = 'internal' THEN TRUE 
					ELSE FALSE 
				END 
			FROM clean_logs_data 
			WHERE batch_id = p_batch_id 
				AND ip_address_ref IS NOT NULL 
		ON CONFLICT DO NOTHING; 	END;
$$;


--
-- Name: add_to_dim_origin(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_origin(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
	BEGIN		
		INSERT INTO dim_origin (origin) 
			SELECT DISTINCT origin 
			FROM clean_logs_data 
			WHERE batch_id = p_batch_id 
				AND ip_address_ref IS NOT NULL 
		ON CONFLICT DO NOTHING; 	
	END;
$$;


--
-- Name: add_to_dim_target(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_target(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN

    INSERT INTO public.dim_target (
        target_type,
        target_name,
        parent_course_id
    )
    SELECT DISTINCT
        cd.target_type,
        cd.target_name,
        c.course_id
    FROM public.clean_logs_data cd
    JOIN public.subjects s
        ON s.subject_name = cd.subject_name
		AND s.subject_key = cd.subject_key
	JOIN public.dim_semester dse
		ON dse.academic_year = cd.academic_year
		AND dse.semester = cd.semester
    JOIN public.courses c
        ON c.semester_id = dse.semester_id
       AND c.subject_id = s.subject_id
    WHERE cd.batch_id = p_batch_id
      AND cd.target_type IS NOT NULL
      AND (
          cd.target_type = 'Other'
          OR cd.target_type ILIKE 'Deleted%'
          OR cd.target_name IS NOT NULL
      )
      AND cd.subject_key IS NOT NULL
    ON CONFLICT (
        target_type,
        target_name,
        parent_course_id
    )
    DO NOTHING;

END;
$$;


--
-- Name: add_to_dim_user(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_user(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN

    -- Collect identities from both acting and affected users.
    WITH users AS (
        SELECT
            username_ref,
            internal_user_id
        FROM public.clean_logs_data
        WHERE batch_id = p_batch_id

        UNION

        SELECT
            affected_username_ref,
            internal_aff_user_id
        FROM public.clean_logs_data
        WHERE batch_id = p_batch_id
    ),

    normalized_users AS (
        SELECT DISTINCT
            username_ref,

            CASE
                WHEN username_ref IN (
                    '65110ff4464d',
                    'f04b109e5a65'
                )
                    THEN 2::bigint
                ELSE internal_user_id
            END AS internal_user_id,

            CASE
                WHEN username_ref IN (
                    '65110ff4464d',
                    'f04b109e5a65'
                )
                    THEN 'system'
                ELSE 'student'
            END AS user_role

        FROM users
        WHERE NULLIF(BTRIM(username_ref), '') IS NOT NULL
    )

    INSERT INTO public.dim_user (
        username_ref,
        internal_user_id,
        user_role
    )
    SELECT
        username_ref,
        internal_user_id,
        user_role
    FROM normalized_users
    WHERE internal_user_id IS NOT NULL
    ON CONFLICT (username_ref, internal_user_id)
    DO NOTHING;

    -- Identify the recipient of each role assignment.
    WITH role_events AS (
        SELECT
            CASE
                WHEN NULLIF(BTRIM(dc.affected_username_ref), '')
                     IS NOT NULL
                    THEN dc.affected_username_ref
                ELSE dc.username_ref
            END AS username_ref,

            CASE
                WHEN NULLIF(BTRIM(dc.affected_username_ref), '')
                     IS NOT NULL
                    THEN dc.internal_aff_user_id
                ELSE dc.internal_user_id
            END AS internal_user_id,

            substring(
                dc.description
                FROM 'assigned the role with id ''([0-9]+)'''
            )::integer AS role_id

        FROM public.clean_logs_data AS dc
        WHERE dc.batch_id = p_batch_id
          AND dc.event_name = 'Role assigned'
          AND dc.description IS NOT NULL
    ),

    unique_names AS (
        SELECT username_ref
        FROM public.dim_user
        GROUP BY username_ref
        HAVING COUNT(*) = 1
    ),

    teachers AS (
        SELECT DISTINCT u.user_id
        FROM role_events AS re
        JOIN public.dim_user AS u
          ON u.username_ref = re.username_ref
         AND (
             (
                 re.internal_user_id IS NOT NULL
                 AND u.internal_user_id = re.internal_user_id
             )
             OR
             (
                 re.internal_user_id IS NULL
                 AND EXISTS (
                     SELECT 1
                     FROM unique_names AS n
                     WHERE n.username_ref = re.username_ref
                 )
             )
         )
        WHERE re.role_id = 3
          AND re.username_ref NOT IN (
              '65110ff4464d',
              'f04b109e5a65'
          )
    )

    UPDATE public.dim_user AS u
    SET user_role = 'teacher'
    FROM teachers AS t
    WHERE u.user_id = t.user_id
      AND (
          u.user_role IS NULL
          OR u.user_role NOT IN ('system', 'admin', 'MB-fac')
      );

    -- Special-account overrides.
    UPDATE public.dim_user
    SET user_role =
        CASE
            WHEN username_ref IN (
                '65110ff4464d',
                'f04b109e5a65'
            )
                THEN 'system'
            WHEN username_ref = '18e105f3c19e'
                THEN 'admin'
        END
    WHERE (
        username_ref IN (
            '65110ff4464d',
            'f04b109e5a65'
        )
        AND internal_user_id = 2
    )
    OR username_ref = '18e105f3c19e';


	WITH unique_dimension_names AS (
    	SELECT username_ref
	    FROM public.dim_user
	    GROUP BY username_ref
	    HAVING COUNT(*) = 1
	),
	unique_participant_names AS (
    	SELECT
	        username_ref,
	        MIN(neptun_code) AS neptun_code
	    FROM public.clean_participants_data
	    WHERE NULLIF(BTRIM(username_ref), '') IS NOT NULL
	      AND NULLIF(BTRIM(neptun_code), '') IS NOT NULL
	    GROUP BY username_ref
	    HAVING COUNT(DISTINCT neptun_code) = 1
	),
	unique_participant_codes AS (
	    SELECT neptun_code
	    FROM public.clean_participants_data
	    WHERE NULLIF(BTRIM(username_ref), '') IS NOT NULL
	      AND NULLIF(BTRIM(neptun_code), '') IS NOT NULL
	    GROUP BY neptun_code
	    HAVING COUNT(DISTINCT username_ref) = 1
	)
	UPDATE public.dim_user AS u
	SET neptun_code = p.neptun_code
	FROM unique_dimension_names AS n
	JOIN unique_participant_names AS p
	    ON p.username_ref = n.username_ref
	JOIN unique_participant_codes AS c
	    ON c.neptun_code = p.neptun_code
	WHERE u.username_ref = n.username_ref
	  AND u.neptun_code IS NULL
	  AND NOT EXISTS (
	      SELECT 1
	      FROM public.dim_user AS existing
	      WHERE existing.neptun_code = p.neptun_code
	 );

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
          AND b.status IN ('created', 'loading', 'processing', 'completed')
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
          AND b.status IN ('created', 'loading', 'processing', 'completed')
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
-- Name: classify_course_activity_patterns(bigint[]); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.classify_course_activity_patterns(IN p_course_ids bigint[])
    LANGUAGE plpgsql
    AS $$
BEGIN
    WITH affected_courses AS (
        SELECT c.course_id
        FROM public.courses c
        WHERE c.course_id = ANY (p_course_ids)
    ),

    semester_bounds AS (
        SELECT
            c.course_id,
            date_trunc('week', (ds.first_teaching_day AT TIME ZONE 'Europe/Budapest')) AS first_week_start,

            CEIL(
                EXTRACT(
                    EPOCH FROM (
                        (ds.teaching_period_end AT TIME ZONE 'Europe/Budapest')::date + interval '1 day'
                        - date_trunc('week', (ds.first_teaching_day AT TIME ZONE 'Europe/Budapest'))::timestamp
                    )
                ) / 604800.0
            )::integer AS semester_week_count

        FROM public.courses c
        JOIN affected_courses ac
            ON ac.course_id = c.course_id
        JOIN public.dim_semester ds
            ON ds.semester_id = c.semester_id
    ),

    weekly AS (
        SELECT
            cwa.course_id,
            cwa.event_count,
            sb.semester_week_count,

            AVG(cwa.event_count) OVER (
                PARTITION BY cwa.course_id
            ) AS avg_weekly_events,

            (
                (
                    (cwa.week_start AT TIME ZONE 'Europe/Budapest')::date
                    - sb.first_week_start::date
                ) / 7 + 1
            ) AS semester_week_nr,

            CEIL(
                sb.semester_week_count / 2.0
            )::integer AS semester_mid_week

        FROM public.course_weekly_activity cwa
        JOIN semester_bounds sb
            ON sb.course_id = cwa.course_id
        -- Pattern thresholds use the historical average over weeks with activity.
        WHERE cwa.event_count > 0
    ),

    stats AS (
        SELECT
            course_id,

            COUNT(*) FILTER (
                WHERE event_count > 0 AND event_count >= avg_weekly_events * 2
            )::integer AS peak_week_count,

            ROUND(
                MAX(event_count)::numeric
                / NULLIF(AVG(event_count), 0),
                6
            ) AS peak_to_avg_ratio,

            ROUND(
                COALESCE(
                    SUM(event_count) FILTER (
                        WHERE semester_week_nr <= semester_mid_week
                    ),
                    0
                )::numeric / NULLIF(SUM(event_count), 0),
                6
            ) AS first_half_event_share,

            ROUND(
                COALESCE(
                    SUM(event_count) FILTER (
                        WHERE semester_week_nr > semester_mid_week
                    ),
                    0
                )::numeric / NULLIF(SUM(event_count), 0),
                6
            ) AS second_half_event_share

        FROM weekly
        GROUP BY course_id
    ),

    metrics AS (
        SELECT
            ac.course_id,
            COALESCE(c.total_events, 0) AS total_events,
            COALESCE(c.enrolled_users, 0) AS enrolled_users,
            COALESCE(c.active_weeks, 0) AS active_weeks,
            COALESCE(s.peak_week_count, 0) AS peak_week_count,
            s.peak_to_avg_ratio,
            s.first_half_event_share,
            s.second_half_event_share,
            ROUND(COALESCE(c.active_weeks, 0)::numeric / NULLIF(sb.semester_week_count, 0), 6) AS active_week_share,

            ROUND(
                COALESCE(c.total_events, 0)::numeric
                / NULLIF(c.enrolled_users, 0),
                6
            ) AS total_events_per_enrolled_student

        FROM affected_courses ac
        LEFT JOIN stats s
            ON s.course_id = ac.course_id
        JOIN public.courses c ON c.course_id = ac.course_id
        LEFT JOIN semester_bounds sb ON sb.course_id = ac.course_id
    ),

    classified AS (
        SELECT
            m.*,

            CASE
                WHEN total_events = 0
                    THEN 'no_activity'
                WHEN total_events < 500 OR active_weeks < 2
                    THEN 'very_low'
                WHEN total_events < 2500 OR active_weeks < 4
                    THEN 'low'
                WHEN total_events < 15000 OR active_weeks < 8
                    THEN 'medium'
                ELSE 'high'
            END AS activity_intensity,

            (
                total_events < 500 OR active_weeks < 2
            ) AS is_inactive,

            CASE
                WHEN total_events = 0
                    THEN 'inactive'
                WHEN total_events < 2500 OR active_weeks < 4
                    THEN 'insufficient_data'
                WHEN peak_week_count >= 3
                  AND peak_to_avg_ratio >= 2.0
                    THEN 'multi_peak'
                WHEN peak_week_count BETWEEN 1 AND 2
                  AND peak_to_avg_ratio >= 2.5
                    THEN 'peak_driven'
                WHEN first_half_event_share >= 0.65
                    THEN 'front_loaded'
                WHEN second_half_event_share >= 0.65
                    THEN 'back_loaded'
                WHEN peak_to_avg_ratio < 2.0
                  AND active_weeks >= 8
                    THEN 'steady'
                ELSE 'mixed'
            END AS activity_pattern

        FROM metrics m
    )

    UPDATE public.courses c
    SET
        activity_intensity = cl.activity_intensity,

        activity_intensity_reason = CASE cl.activity_intensity
            WHEN 'no_activity'
                THEN 'No usable student activity was found.'
            WHEN 'very_low'
                THEN 'Fewer than 500 events or fewer than 2 threshold-active weeks.'
            WHEN 'low'
                THEN 'Fewer than 2500 events or fewer than 4 threshold-active weeks.'
            WHEN 'medium'
                THEN 'Fewer than 15000 events or fewer than 8 threshold-active weeks.'
            WHEN 'high'
                THEN 'At least 15000 events and at least 8 threshold-active weeks.'
        END,

        is_inactive = cl.is_inactive,

        activity_pattern = cl.activity_pattern,

        activity_pattern_reason = CASE cl.activity_pattern
            WHEN 'inactive'
                THEN 'No usable student activity was found.'
            WHEN 'insufficient_data'
                THEN 'Fewer than 2500 events or fewer than 4 threshold-active weeks.'
            WHEN 'multi_peak'
                THEN 'At least three weeks have activity at least twice the course weekly average.'
            WHEN 'peak_driven'
                THEN 'One or two peak weeks, with the maximum at least 2.5 times the weekly average.'
            WHEN 'front_loaded'
                THEN 'At least 65% of activity is in the first half of the semester.'
            WHEN 'back_loaded'
                THEN 'At least 65% of activity is in the second half of the semester.'
            WHEN 'steady'
                THEN 'No week reaches twice the weekly average, with at least 8 threshold-active weeks.'
            WHEN 'mixed'
                THEN 'No dominant temporal pattern detected.'
        END,

        activity_peak_week_count = cl.peak_week_count,
        activity_peak_to_avg_ratio = cl.peak_to_avg_ratio,
        first_half_event_share = cl.first_half_event_share,
        second_half_event_share = cl.second_half_event_share,
        active_week_share = cl.active_week_share,

        total_events_per_enrolled_student =
            cl.total_events_per_enrolled_student,

        calculated_at = now()

    FROM classified cl
    WHERE c.course_id = cl.course_id;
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
-- Name: load_course_groups(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_course_groups(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
	INSERT INTO course_groups (
		course_id,
		course_code,
		course_type
	)
	SELECT
		c.course_id,
		cpd.course_code,
		cpd.course_type
	FROM courses c 
	JOIN clean_participants_data cpd
		ON c.internal_course_id = cpd.internal_course_id
	WHERE cpd.course_code IS NOT NULL
		AND cpd.course_type IS NOT NULL
	GROUP BY c.course_id, cpd.course_code, cpd.course_type
	ON CONFLICT DO NOTHING;
END;
$$;


--
-- Name: load_courses(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_courses(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO public.courses (
        subject_id,
		semester_id,
        internal_course_id
    )
    SELECT DISTINCT
        ds.subject_id,
        dse.semester_id,
		dc.internal_course_id
    FROM public.clean_logs_data dc
    JOIN public.subjects ds
        ON ds.subject_name = dc.subject_name
		AND ds.subject_key = dc.subject_key
	JOIN public.dim_semester dse
		ON dse.academic_year = dc.academic_year
		AND dse.semester = dc.semester
    WHERE dc.batch_id = p_batch_id
      AND dc.subject_key IS NOT NULL
      AND ds.subject_id IS NOT NULL
	  AND dc.internal_course_id IS NOT NULL
    ON CONFLICT (subject_id, semester_id, internal_course_id)
    DO NOTHING;
END;
$$;


--
-- Name: load_dim_semester(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_dim_semester(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
	WITH distinct_semesters AS (
		SELECT cd.academic_year, cd.semester
		FROM public.clean_logs_data cd
		WHERE cd.batch_id = p_batch_id
		GROUP BY cd.academic_year, cd.semester
		
	)
    INSERT INTO public.dim_semester (
        academic_year,
        semester,
        teaching_period_start,
	    teaching_period_end,
	    first_teaching_day,
	    exam_period_start,
	    exam_period_end
    )
    SELECT
		dsts.academic_year,
        dsts.semester,
		sc.teaching_period_start,
	    sc.teaching_period_end,
	    sc.first_teaching_day,
	    sc.exam_period_start,
	    sc.exam_period_end

    FROM distinct_semesters dsts JOIN semester_calendar sc
		ON dsts.academic_year = sc.academic_year
		AND dsts.semester = sc.semester

    

    ON CONFLICT (academic_year, semester)
    DO NOTHING;

END;
$$;


--
-- Name: load_enrollment_groups(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_enrollment_groups(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- Each participant must resolve to exactly one course.
    IF EXISTS (	
        SELECT 1
        FROM public.clean_participants_data cp
        LEFT JOIN public.courses c
            ON c.internal_course_id = cp.internal_course_id
		WHERE cp.batch_id = p_batch_id
        GROUP BY cp.participant_id
        HAVING COUNT(c.course_id) <> 1
    ) THEN
        RAISE EXCEPTION
            'Participants contain missing or ambiguous course matches. Check internal_course_id.';
    END IF;

    -- Resolve users using their unique Neptun code.
    IF EXISTS (
        SELECT 1
        FROM public.clean_participants_data cp
        LEFT JOIN public.dim_user du
            ON du.neptun_code = cp.neptun_code
		WHERE cp.batch_id = p_batch_id
        GROUP BY cp.participant_id
        HAVING COUNT(du.user_id) <> 1
    ) THEN
        RAISE EXCEPTION
            'Participants contain missing or ambiguous user matches. Load dim_user and check neptun_code.';
    END IF;

    -- A supplied group must resolve to exactly one course group.
    -- Rows with neither group field still establish enrollment.
    IF EXISTS (
        SELECT 1
        FROM public.clean_participants_data cp
        JOIN public.courses c
            ON c.internal_course_id = cp.internal_course_id
        LEFT JOIN public.course_groups cg
            ON cg.course_id = c.course_id
           AND cg.course_code = cp.course_code
           AND cg.course_type = cp.course_type
		WHERE cp.batch_id = p_batch_id
        AND (
			NULLIF(BTRIM(cp.course_code), '') IS NOT NULL
            OR NULLIF(BTRIM(cp.course_type), '') IS NOT NULL
			)
        GROUP BY cp.participant_id
        HAVING COUNT(cg.course_group_id) <> 1
    ) THEN
        RAISE EXCEPTION
            'Participants contain missing or ambiguous group matches. Check course_code and course_type.';
    END IF;

    -- One enrollment per student and course.
    INSERT INTO public.enrollments (
        user_id,
        course_id,
        role_id,
        enrolled_at,
        unenrolled_at,
        is_currently_enrolled,
        source_event_count,
        calculated_at
    )
    SELECT DISTINCT
        du.user_id,
        c.course_id,
        5,
        NULL::timestamptz AS enrolled_at,
    	NULL::timestamptz AS unenrolled_at,
        true,
        0,
        now()
    FROM public.clean_participants_data cp
    JOIN public.dim_user du
        ON du.neptun_code = cp.neptun_code
    JOIN public.courses c
        ON c.internal_course_id = cp.internal_course_id
	WHERE cp.batch_id = p_batch_id
    ON CONFLICT (user_id, course_id)
    DO UPDATE SET
        is_currently_enrolled = true,
        calculated_at = now();

    -- Multiple groups can reference the same enrollment.
    INSERT INTO public.enrollment_groups (
        enrollment_id,
        course_group_id
    )
    SELECT DISTINCT
        e.enrollment_id,
        cg.course_group_id
    FROM public.clean_participants_data cp
    JOIN public.dim_user du
        ON du.neptun_code = cp.neptun_code
    JOIN public.courses c
        ON c.internal_course_id = cp.internal_course_id
    JOIN public.enrollments e
        ON e.user_id = du.user_id
       AND e.course_id = c.course_id
    JOIN public.course_groups cg
        ON cg.course_id = c.course_id
       AND cg.course_code = cp.course_code
       AND cg.course_type = cp.course_type
	WHERE cp.batch_id = p_batch_id
    ON CONFLICT (enrollment_id, course_group_id)
    DO NOTHING;
END;
$$;


--
-- Name: load_enrollments(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_enrollments(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    WITH enrollment_events AS (
        SELECT
            cd.clean_id,
            cd.batch_id,
            c.course_id,
            du.user_id,
            cd.event_time,
            cd.event_name,

            CASE
                WHEN cd.event_name = 'Role assigned'
                THEN substring(
                    cd.description
                    FROM 'assigned the role with id ''([0-9]+)'''
                )::integer
            END AS assigned_role_id

        FROM public.clean_logs_data cd

        JOIN public.dim_semester dse
            ON dse.academic_year = cd.academic_year
			AND dse.semester = cd.semester

        -- Resolve the course.
        -- If the internal ID is missing, accept only a unique
        -- subject + semester match.
        JOIN LATERAL (
            SELECT MIN(co.course_id) AS course_id
            FROM public.courses co
            JOIN public.subjects s
                ON s.subject_id = co.subject_id
            WHERE s.subject_key = cd.subject_key
              AND co.semester_id = dse.semester_id
              AND (
                  cd.internal_course_id IS NULL
                  OR co.internal_course_id = cd.internal_course_id
              )
            HAVING COUNT(*) = 1
        ) c ON true

        -- Select the affected user's identifiers together.
        -- Use the actor only when no affected user is supplied.
        CROSS JOIN LATERAL (
            SELECT
                CASE
                    WHEN cd.internal_aff_user_id IS NOT NULL
                      OR NULLIF(cd.affected_username_ref, '') IS NOT NULL
                    THEN cd.internal_aff_user_id
                    ELSE cd.internal_user_id
                END AS internal_user_id,

                CASE
                    WHEN cd.internal_aff_user_id IS NOT NULL
                      OR NULLIF(cd.affected_username_ref, '') IS NOT NULL
                    THEN NULLIF(cd.affected_username_ref, '')
                    ELSE NULLIF(cd.username_ref, '')
                END AS username_ref
        ) person

        -- Use both identifiers when available.
        -- With a missing identifier, accept only a unique match.
        JOIN LATERAL (
            SELECT MIN(u.user_id) AS user_id
            FROM public.dim_user u
            WHERE (
                person.internal_user_id IS NOT NULL
                AND u.internal_user_id = person.internal_user_id
                AND (
                    person.username_ref IS NULL
                    OR u.username_ref = person.username_ref
                )
            )
            OR (
                person.internal_user_id IS NULL
                AND person.username_ref IS NOT NULL
                AND u.username_ref = person.username_ref
            )
            HAVING COUNT(*) = 1
        ) du ON true

        WHERE cd.event_name IN (
            'User enrolled in course',
            'User unenrolled from course',
            'User enrolment updated',
            'Role assigned'
        )
    ),

    -- The batch determines which enrollments to refresh.
    touched_pairs AS (
        SELECT DISTINCT
            course_id,
            user_id
        FROM enrollment_events
        WHERE batch_id = p_batch_id
    ),

    -- Recalculate those enrollments using all available log batches.
    collapsed AS (
        SELECT
            ee.course_id,
            ee.user_id,

            MIN(ee.event_time) FILTER (
                WHERE ee.event_name = 'User enrolled in course'
            ) AS enrolled_at,

            MAX(ee.event_time) FILTER (
                WHERE ee.event_name = 'User unenrolled from course'
            ) AS unenrolled_at,

            (
                array_agg(
                    ee.event_name
                    ORDER BY ee.event_time DESC NULLS LAST,
                             ee.clean_id DESC
                ) FILTER (
                    WHERE ee.event_name IN (
                        'User enrolled in course',
                        'User unenrolled from course'
                    )
                )
            )[1] AS latest_membership_event,

            (
                array_agg(
                    ee.assigned_role_id
                    ORDER BY ee.event_time DESC NULLS LAST,
                             ee.clean_id DESC
                ) FILTER (
                    WHERE ee.assigned_role_id IS NOT NULL
                )
            )[1] AS role_id,

            COUNT(*)::integer AS source_event_count

        FROM enrollment_events ee
        JOIN touched_pairs tp
            ON tp.course_id = ee.course_id
           AND tp.user_id = ee.user_id
        GROUP BY
            ee.course_id,
            ee.user_id
    )

    INSERT INTO public.enrollments (
        course_id,
        user_id,
        role_id,
        enrolled_at,
        unenrolled_at,
        is_currently_enrolled,
        source_event_count,
        calculated_at
    )
    SELECT
        course_id,
        user_id,
        COALESCE(role_id, 5),
        enrolled_at,
        unenrolled_at,

        CASE
            WHEN latest_membership_event = 'User unenrolled from course'
            THEN false
            ELSE true
        END,

        source_event_count,
        now()
    FROM collapsed

    ON CONFLICT (user_id, course_id)
    DO UPDATE SET
        role_id = EXCLUDED.role_id,
        enrolled_at = EXCLUDED.enrolled_at,
        unenrolled_at = EXCLUDED.unenrolled_at,
        is_currently_enrolled = EXCLUDED.is_currently_enrolled,
        source_event_count = EXCLUDED.source_event_count,
        calculated_at = EXCLUDED.calculated_at;
END;
$$;


--
-- Name: load_event_fact(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_event_fact(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    WITH unique_user_names AS (
        SELECT
            username_ref,
            MIN(user_id) AS user_id
        FROM public.dim_user
        GROUP BY username_ref
        HAVING COUNT(*) = 1
    ),
    batch_events AS (
        SELECT
            cd.*,

            CASE
                WHEN cd.username_ref IN (
                    '65110ff4464d',
                    'f04b109e5a65'
                )
                    THEN 2::bigint
                ELSE cd.internal_user_id
            END AS resolved_internal_user_id,

            CASE
                WHEN cd.affected_username_ref IN (
                    '65110ff4464d',
                    'f04b109e5a65'
                )
                    THEN 2::bigint
                ELSE cd.internal_aff_user_id
            END AS resolved_internal_aff_user_id

        FROM public.clean_logs_data cd
        WHERE cd.batch_id = p_batch_id
    )

    INSERT INTO public.event_fact (
        clean_id,
        batch_id,
        event_time,
        semester_id,
        user_id,
        affected_user_id,
        subject_id,
        course_id,
        target_id,
        component_id,
        event_name_id,
        origin_id,
        address_id,
        source_file_id
    )
    SELECT
        cd.clean_id,
        cd.batch_id,
        cd.event_time,
        dse.semester_id,
        resolved_users.user_id,
        resolved_users.affected_user_id,
        s.subject_id,
        COALESCE(exact_course.course_id, sole_course.course_id),
        dt.target_id,
        dcomp.component_id,
        den.event_name_id,
        dor.origin_id,
        dip.ip_address_id,
        cd.source_file_id

    FROM batch_events cd

    LEFT JOIN public.dim_semester dse
        ON dse.academic_year = cd.academic_year
       AND dse.semester = cd.semester

    -- Exact acting-user match.
    LEFT JOIN public.dim_user du
        ON du.username_ref = cd.username_ref
       AND du.internal_user_id = cd.resolved_internal_user_id

    -- Username fallback only when the internal ID is missing.
    LEFT JOIN unique_user_names un
        ON un.username_ref = cd.username_ref
       AND cd.resolved_internal_user_id IS NULL

    -- Exact affected-user match.
    LEFT JOIN public.dim_user dau
        ON dau.username_ref = cd.affected_username_ref
       AND dau.internal_user_id = cd.resolved_internal_aff_user_id

    -- Username fallback only when the internal ID is missing.
    LEFT JOIN unique_user_names aun
        ON aun.username_ref = cd.affected_username_ref
       AND cd.resolved_internal_aff_user_id IS NULL

    CROSS JOIN LATERAL (
        SELECT
            CASE
                WHEN cd.resolved_internal_user_id IS NOT NULL
                    THEN du.user_id
                ELSE un.user_id
            END AS user_id,

            CASE
                WHEN cd.resolved_internal_aff_user_id IS NOT NULL
                    THEN dau.user_id
                ELSE aun.user_id
            END AS affected_user_id
    ) resolved_users

    LEFT JOIN public.subjects s
        ON s.subject_name = cd.subject_name
       AND s.subject_key = cd.subject_key

    LEFT JOIN public.courses AS exact_course
	    ON exact_course.subject_id = s.subject_id
	   AND exact_course.semester_id = dse.semester_id
	   AND exact_course.internal_course_id = cd.internal_course_id
	
	LEFT JOIN (
	    SELECT subject_id, semester_id, MIN(course_id) AS course_id
	    FROM public.courses
	    GROUP BY subject_id, semester_id
	    HAVING COUNT(*) = 1
	) AS sole_course
	    ON cd.internal_course_id IS NULL
	   AND sole_course.subject_id = s.subject_id
	   AND sole_course.semester_id = dse.semester_id

    LEFT JOIN public.dim_target dt
        ON dt.parent_course_id = COALESCE(exact_course.course_id, sole_course.course_id)
       AND dt.target_name IS NOT DISTINCT FROM cd.target_name
       AND dt.target_type = cd.target_type

    LEFT JOIN public.dim_component dcomp
        ON dcomp.component = cd.component

    LEFT JOIN public.dim_event_name den
        ON den.event_name = cd.event_name

    LEFT JOIN public.dim_origin dor
        ON dor.origin = cd.origin

    LEFT JOIN public.dim_ip_address dip
        ON dip.ip_address = cd.ip_address_ref

    WHERE true
    ON CONFLICT (clean_id) DO NOTHING;
END;
$$;


--
-- Name: load_results(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_results(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO public.results (
        course_id,
        user_id,
        value,
        type,
        date
    )
    SELECT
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
        HAVING COUNT(*) = 1
    ) resolved_course ON true
    WHERE crd.batch_id = p_batch_id;
END;
$$;


--
-- Name: load_subject_curriculums(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_subject_curriculums(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN

	WITH ct AS (
		SELECT DISTINCT 
		batch_id,
		timetable, 
		subject_key, 
		subject_name, 
		academic_year, 
		semester, 
		nullif(btrim(ctd.intended_semester), '') AS study_semester,
        nullif(nullif(btrim(ctd.intended_year), ''), '.') AS study_year,
		CASE btrim(ctd.level)
            WHEN 'A' THEN 'BSc-'
            WHEN 'M' THEN 'MSc-'
            ELSE 'UNKNOWN:' || coalesce(nullif(btrim(ctd.level), ''), '?') || '-'
        END || nullif(btrim(ctd.major), '') AS programme_code
		
        FROM clean_timetable_data ctd
        WHERE ctd.batch_id = p_batch_id
	)
    INSERT INTO curriculums (programme_code, study_semester, study_year)
	SELECT DISTINCT 
		programme_code,
		study_semester,
		study_year
    FROM ct
	WHERE ct.programme_code IS NOT NULL
		AND num_nonnulls(ct.study_semester, ct.study_year) >= 1
    ON CONFLICT (programme_code, study_semester, study_year) DO NOTHING;




	WITH ct AS (
		SELECT DISTINCT 
		batch_id,
		timetable, 
		subject_key, 
		subject_name, 
		academic_year, 
		semester, 
		nullif(btrim(ctd.intended_semester), '') AS study_semester,
        nullif(nullif(btrim(ctd.intended_year), ''), '.') AS study_year,
		CASE btrim(ctd.level)
            WHEN 'A' THEN 'BSc-'
            WHEN 'M' THEN 'MSc-'
            ELSE 'UNKNOWN:' || coalesce(nullif(btrim(ctd.level), ''), '?') || '-'
        END || nullif(btrim(ctd.major), '') AS programme_code
		
        FROM clean_timetable_data ctd
        WHERE ctd.batch_id = p_batch_id
	)
    INSERT INTO subject_curriculums (subject_id, curriculum_id, semester_id)
    SELECT DISTINCT s.subject_id, c.curriculum_id, ds.semester_id
    FROM ct
	    JOIN curriculums c ON c.programme_code = ct.programme_code
        AND c.study_semester IS NOT DISTINCT FROM ct.study_semester
        AND c.study_year IS NOT DISTINCT FROM ct.study_year
    JOIN subjects s ON s.subject_key = ct.subject_key AND s.subject_name = ct.subject_name
    JOIN dim_semester ds 
		ON ds.academic_year = ct.academic_year 
		AND ds.semester = ct.semester
    ORDER BY s.subject_id, c.curriculum_id, ds.semester_id
    ON CONFLICT (subject_id, curriculum_id, semester_id) DO NOTHING;
END;
$$;


--
-- Name: load_subjects(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_subjects(IN p_batch_id bigint)
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'public'
    AS $$
BEGIN
    INSERT INTO subjects (
        subject_name,
		subject_key,
        subject_category,
		level,
    	language,
        is_relevant
    )
	WITH unique_subjects AS (
    	SELECT DISTINCT cld.subject_name, cld.subject_key
    	FROM clean_logs_data cld
    	WHERE cld.batch_id = p_batch_id
	),
	timetables AS (
    	SELECT DISTINCT
       		ctd.subject_name,
        	ctd.subject_key,
        	CASE btrim(ctd.level)
	            WHEN 'A' THEN 'BSc'
	            WHEN 'M' THEN 'MSc'
            ELSE 'UNKNOWN CODE: ' || coalesce(nullif(btrim(ctd.level), ''), '?')
        END AS level,
		language
    	FROM clean_timetable_data ctd
	)
    SELECT DISTINCT
        us.subject_name,
		us.subject_key,
        CASE
            WHEN lower(us.subject_name) ~ '(teszt|test course|demo|sandbox)'
                THEN 'test_demo'
            WHEN lower(us.subject_name) ~ '(testnevelés|kamarazene|band|zene|önkéntes tevékenység|career week)'
                THEN 'non_academic'
            WHEN lower(us.subject_name) ~ '(szakmai gyakorlat|internship|thesis work|szakdolgozat|önálló laboratórium|tutored research)'
                THEN 'special_activity'
            ELSE 'academic'
        END AS subject_category,
		tt.level,
    	tt.language,
        CASE
            WHEN lower(us.subject_name) ~ '(teszt|test course|demo|sandbox|testnevelés|kamarazene|band|zene|önkéntes tevékenység|career week)'
                THEN FALSE
            ELSE TRUE
        END AS is_relevant
    FROM unique_subjects AS us
	LEFT JOIN timetables AS tt
	  ON us.subject_key = tt.subject_key
	 AND us.subject_name = tt.subject_name
    ON CONFLICT (subject_name, subject_key) DO NOTHING;
END;
$$;


--
-- Name: load_timetable(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_timetable(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO public.timetable (
        clean_timetable_id,
        course_id,
        course_group_id,
        start_time,
        end_time,
        week_number,
        day_of_week,
        duration,
        instructor,
        neptun_code,
        classroom,
        classroom_capacity
    )
    WITH class_occurrences AS (
        SELECT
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
    )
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

    -- Accept only a unique course for the subject and semester.
    JOIN LATERAL (
        SELECT MIN(co.course_id) AS course_id
        FROM public.courses co
        WHERE co.subject_id = s.subject_id
          AND co.semester_id = dse.semester_id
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

    ON CONFLICT (clean_timetable_id) DO UPDATE
    SET
        course_id          = EXCLUDED.course_id,
        course_group_id    = EXCLUDED.course_group_id,
        start_time         = EXCLUDED.start_time,
        end_time           = EXCLUDED.end_time,
        week_number        = EXCLUDED.week_number,
        day_of_week        = EXCLUDED.day_of_week,
        duration           = EXCLUDED.duration,
        instructor         = EXCLUDED.instructor,
        neptun_code        = EXCLUDED.neptun_code,
        classroom          = EXCLUDED.classroom,
        classroom_capacity = EXCLUDED.classroom_capacity;
END;
$$;


--
-- Name: load_warehouse(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_warehouse(IN p_batch_id bigint)
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
    v_source_type text;
    v_file_count bigint;
    v_fact_row_count bigint;
    v_step text := 'routing_warehouse_load';
    v_message text;
    v_sqlstate text;
    v_detail text;
    v_hint text;
    v_context text;
BEGIN
    PERFORM 1 FROM batches WHERE batch_id = p_batch_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Unknown batch ID: %', p_batch_id;
    END IF;

    BEGIN
        SELECT COUNT(*), MIN(source_type)
        INTO v_file_count, v_source_type
        FROM (
            SELECT 'logs' AS source_type
            FROM batch_source_files bsf
            WHERE bsf.batch_id = p_batch_id
            UNION ALL
            SELECT f.source_type
            FROM batch_supplementary_files b
            JOIN supplementary_source_files f USING (supplementary_file_id)
            WHERE b.batch_id = p_batch_id
        ) files;

        IF v_file_count <> 1 THEN
            RAISE EXCEPTION 'Batch % must link to exactly one source file (found %).',
                p_batch_id, v_file_count;
        END IF;

        v_step := 'loading_warehouse_' || v_source_type;
        CASE v_source_type
            WHEN 'logs' THEN
                CALL load_dim_semester(p_batch_id);
                CALL load_subjects(p_batch_id);
                CALL add_to_dim_user(p_batch_id);
                CALL add_to_dim_component(p_batch_id);
                CALL add_to_dim_event_name(p_batch_id);
                CALL add_to_dim_origin(p_batch_id);
                CALL add_to_dim_ip_address(p_batch_id);
                CALL load_courses(p_batch_id);
                CALL add_to_dim_target(p_batch_id);
                CALL load_enrollments(p_batch_id);
                CALL load_event_fact(p_batch_id);

                SELECT COUNT(*)
                INTO v_fact_row_count
                FROM event_fact ef
                WHERE ef.batch_id = p_batch_id;
            WHEN 'participants' THEN
                CALL add_to_dim_user(p_batch_id);
                CALL load_course_groups(p_batch_id);
                CALL load_enrollment_groups(p_batch_id);
            WHEN 'results' THEN
                CALL load_results(p_batch_id);
            WHEN 'timetable' THEN
                CALL load_timetable(p_batch_id);
                CALL load_subject_curriculums(p_batch_id);
            ELSE
                RAISE EXCEPTION 'Unsupported warehouse source type: %', v_source_type;
        END CASE;

		IF v_source_type IN ('participants', 'results', 'timetable') THEN
		    SELECT r.matched_rows
		    INTO v_fact_row_count
		    FROM public.reconcile_supplementary_batch(p_batch_id) AS r;
		END IF;

        UPDATE batches
        SET status = 'processing',
            current_step = 'warehouse_loaded',
            fact_row_count = v_fact_row_count,
            load_finished_at = NULL,
            error_message = NULL,
            error_sqlstate = NULL,
            error_detail = NULL,
            error_hint = NULL,
            error_context = NULL,
            updated_at = clock_timestamp()
        WHERE batches.batch_id = p_batch_id;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS
            v_message = MESSAGE_TEXT,
            v_sqlstate = RETURNED_SQLSTATE,
            v_detail = PG_EXCEPTION_DETAIL,
            v_hint = PG_EXCEPTION_HINT,
            v_context = PG_EXCEPTION_CONTEXT;

        UPDATE batches
        SET status = 'failed',
            current_step = v_step,
            load_finished_at = clock_timestamp(),
            error_message = v_message,
            error_sqlstate = v_sqlstate,
            error_detail = NULLIF(v_detail, ''),
            error_hint = NULLIF(v_hint, ''),
            error_context = NULLIF(v_context, ''),
            updated_at = clock_timestamp()
        WHERE batches.batch_id = p_batch_id;

        RAISE WARNING 'Batch % failed at %: [%] %', p_batch_id, v_step, v_sqlstate, v_message;
    END;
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

    REFRESH MATERIALIZED VIEW public.mv_batch_affected_courses;
    ANALYZE public.mv_batch_affected_courses;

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
-- Name: refresh_course_student_activity_summary(bigint[]); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_course_student_activity_summary(IN p_course_ids bigint[])
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM public.course_student_activity_summary csas
    WHERE course_id = ANY (p_course_ids);

    INSERT INTO public.course_student_activity_summary (
        course_id,
        user_id,
        total_events,
        active_weeks,
        first_activity_at,
        last_activity_at,
        events_per_active_week,
        active_week_share,
        calculated_at
    )
    WITH affected_courses AS (
        SELECT c.course_id
        FROM public.courses c
        WHERE c.course_id = ANY (p_course_ids)
    ),

    student_events AS (
        SELECT
            ef.course_id,
            ef.user_id,
            ef.event_time,
            date_trunc('week', ef.event_time, 'Europe/Budapest') AS week_start

        FROM public.event_fact ef

        JOIN affected_courses ac
            ON ac.course_id = ef.course_id

        JOIN public.courses c
            ON c.course_id = ef.course_id

        JOIN public.enrollments e
            ON e.course_id = ef.course_id
           AND e.user_id = ef.user_id
           AND e.role_id = 5

        JOIN public.subjects s
            ON s.subject_id = c.subject_id

        JOIN public.dim_semester dse
            ON dse.semester_id = c.semester_id

        WHERE s.is_relevant
          AND ef.event_time >= (dse.first_teaching_day::timestamp AT TIME ZONE 'Europe/Budapest')
          AND ef.event_time < ((dse.teaching_period_end + 1)::timestamp AT TIME ZONE 'Europe/Budapest')
    ),

    course_week_counts AS (
        SELECT
            course_id,
            COUNT(DISTINCT week_start)::integer AS course_week_count
        FROM student_events
        GROUP BY course_id
    ),

    student_rollup AS (
        SELECT
            course_id,
            user_id,
            COUNT(*)::integer AS total_events,
            COUNT(DISTINCT week_start)::integer AS active_weeks,
            MIN(event_time) AS first_activity_at,
            MAX(event_time) AS last_activity_at
        FROM student_events
        GROUP BY
            course_id,
            user_id
    )

    SELECT
        sr.course_id,
        sr.user_id,
        sr.total_events,
        sr.active_weeks,
        sr.first_activity_at,
        sr.last_activity_at,

        ROUND(
            sr.total_events::numeric
            / NULLIF(sr.active_weeks, 0),
            6
        ) AS events_per_active_week,

        ROUND(
            sr.active_weeks::numeric
            / NULLIF(cwc.course_week_count, 0),
            6
        ) AS active_week_share,

        now()

    FROM student_rollup sr
    JOIN course_week_counts cwc
        ON cwc.course_id = sr.course_id;

    ANALYZE public.course_student_activity_summary;
END;
$$;


--
-- Name: refresh_course_weekly_activity(bigint[]); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_course_weekly_activity(IN p_course_ids bigint[])
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- Serialize overlapping refreshes before replacing their course-week rows.
    PERFORM c.course_id
    FROM public.courses c
    WHERE c.course_id = ANY (p_course_ids)
    ORDER BY c.course_id
    FOR NO KEY UPDATE;
    DELETE FROM public.course_weekly_activity cwa
    WHERE course_id = ANY (p_course_ids);

    INSERT INTO public.course_weekly_activity (
        course_id,
        week_start,
        event_count,
        currently_enrolled_students,
        ever_enrolled_students,
        active_students_week,
        total_course_events,
        norm_by_course_total,
        events_per_active_student,
        active_student_share_of_peak,
        event_count_vs_avg_week_proxy,
        events_per_currently_enrolled_student,
        active_share_of_currently_enrolled,
        calculated_at
    )
    WITH affected_courses AS (
        SELECT c.course_id, ds.first_teaching_day, ds.teaching_period_end
        FROM public.courses c
        JOIN public.subjects s ON s.subject_id = c.subject_id
        JOIN public.dim_semester ds ON ds.semester_id = c.semester_id
        WHERE c.course_id = ANY (p_course_ids)
          AND s.is_relevant
    ),

    enrollment_counts AS (
        SELECT
            e.course_id,

            COUNT(*) FILTER (
                WHERE e.is_currently_enrolled
            )::integer AS currently_enrolled_students,

            COUNT(*)::integer AS ever_enrolled_students

        FROM public.enrollments e
        JOIN affected_courses ac
            ON ac.course_id = e.course_id
        WHERE e.role_id = 5
        GROUP BY e.course_id
    ),

    weekly AS (
        SELECT
            ef.course_id,
            date_trunc('week', ef.event_time, 'Europe/Budapest') AS week_start,
            COUNT(*)::integer AS event_count,
            COUNT(DISTINCT ef.user_id)::integer AS active_students_week,
            COUNT(*) FILTER (WHERE e.is_currently_enrolled) AS current_roster_events,
            COUNT(DISTINCT ef.user_id) FILTER (
                WHERE e.is_currently_enrolled
            ) AS active_current_students

        FROM public.event_fact ef

        JOIN affected_courses ac
            ON ac.course_id = ef.course_id

        JOIN public.enrollments e
            ON e.course_id = ef.course_id
           AND e.user_id = ef.user_id
           AND e.role_id = 5

        WHERE ef.event_time >= (ac.first_teaching_day::timestamp AT TIME ZONE 'Europe/Budapest')
          AND ef.event_time < ((ac.teaching_period_end + 1)::timestamp AT TIME ZONE 'Europe/Budapest')

        GROUP BY
            ef.course_id,
            date_trunc('week', ef.event_time, 'Europe/Budapest')
    ),

    -- Generate local Monday midnights so weeks remain aligned across DST.
    reporting_weeks AS (
        SELECT
            ac.course_id,
            weeks.monday AT TIME ZONE 'Europe/Budapest' AS week_start
        FROM affected_courses ac
        CROSS JOIN LATERAL generate_series(
            date_trunc('week', ac.first_teaching_day::timestamp),
            ac.teaching_period_end::timestamp,
            interval '1 week'
        ) AS weeks(monday)
    ),

    course_totals AS (
        SELECT
            w.course_id,
            SUM(w.event_count)::integer AS total_course_events,
            AVG(w.event_count) AS avg_weekly_events,
            MAX(w.active_students_week) AS peak_active_students
        FROM weekly w
        GROUP BY w.course_id
    )

    SELECT
        rw.course_id,
        rw.week_start,
        COALESCE(w.event_count, 0),
        COALESCE(ec.currently_enrolled_students, 0),
        COALESCE(ec.ever_enrolled_students, 0),
        COALESCE(w.active_students_week, 0),
        COALESCE(ct.total_course_events, 0),
        ROUND(COALESCE(w.event_count, 0)::numeric / NULLIF(ct.total_course_events, 0), 6),
        ROUND(w.event_count::numeric / NULLIF(w.active_students_week, 0), 6),
        ROUND(COALESCE(w.active_students_week, 0)::numeric / NULLIF(ct.peak_active_students, 0), 6),
        ROUND(COALESCE(w.event_count, 0)::numeric / NULLIF(ct.avg_weekly_events, 0), 6),
        ROUND(COALESCE(w.current_roster_events, 0)::numeric / NULLIF(ec.currently_enrolled_students, 0), 6),
        ROUND(COALESCE(w.active_current_students, 0)::numeric / NULLIF(ec.currently_enrolled_students, 0), 6),
        now()
    FROM reporting_weeks rw
    LEFT JOIN weekly w USING (course_id, week_start)
    LEFT JOIN course_totals ct ON ct.course_id = rw.course_id
    LEFT JOIN enrollment_counts ec ON ec.course_id = rw.course_id;

    ANALYZE public.course_weekly_activity;
END;
$$;


--
-- Name: refresh_student_course_component_activity(bigint[]); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_student_course_component_activity(IN p_course_ids bigint[])
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM public.student_course_component_activity sca
    WHERE course_id = ANY (p_course_ids);

    INSERT INTO public.student_course_component_activity (
        course_id,
        user_id,
        day_start,
        component_id,
        target_id,
        event_count,
        distinct_event_names,
        active_days,
        first_event_time,
        last_event_time,
        calculated_at
    )
    WITH affected_courses AS (
        SELECT c.course_id
        FROM public.courses c
        WHERE c.course_id = ANY (p_course_ids)
    )
    SELECT
        ef.course_id,
        ef.user_id,
        date_trunc('day', ef.event_time, 'Europe/Budapest') AS day_start,
        ef.component_id,
        ef.target_id,
        COUNT(*)::integer AS event_count,
        COUNT(DISTINCT ef.event_name_id)::integer AS distinct_event_names,
        1 AS active_days,
        MIN(ef.event_time) AS first_event_time,
        MAX(ef.event_time) AS last_event_time,
        now()

    FROM public.event_fact ef

    JOIN affected_courses ac
        ON ac.course_id = ef.course_id

    JOIN public.courses c
        ON c.course_id = ef.course_id

    JOIN public.enrollments e
        ON e.course_id = ef.course_id
       AND e.user_id = ef.user_id
       AND e.role_id = 5

    JOIN public.subjects s
        ON s.subject_id = c.subject_id

    JOIN public.dim_semester dse
        ON dse.semester_id = c.semester_id

    WHERE s.is_relevant
      AND ef.component_id IS NOT NULL
      AND ef.target_id IS NOT NULL
      AND ef.event_time >= (dse.first_teaching_day::timestamp AT TIME ZONE 'Europe/Budapest')
      AND ef.event_time < ((dse.teaching_period_end + 1)::timestamp AT TIME ZONE 'Europe/Budapest')

    GROUP BY
        ef.course_id,
        ef.user_id,
        date_trunc('day', ef.event_time, 'Europe/Budapest'),
        ef.component_id,
        ef.target_id;

    ANALYZE public.student_course_component_activity;
END;
$$;


--
-- Name: refresh_target_activity_summary(bigint[]); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_target_activity_summary(IN p_course_ids bigint[])
    LANGUAGE plpgsql
    SET enable_nestloop TO 'false'
    AS $$
BEGIN
    DELETE FROM public.target_activity_summary tas
    USING public.dim_target dt
    WHERE dt.target_id = tas.target_id
      AND dt.parent_course_id = ANY (p_course_ids);

    INSERT INTO public.target_activity_summary (
        target_id,
        student_count,
        event_count,
        non_view_event_count,
        distinct_event_names_active,
        first_non_view_event_time,
        last_non_view_event_time,
        activity_window_minutes,
        peak_30min_students,
        peak_30min_student_share,
        post_finish_view_events,
        calculated_at
    )
    WITH affected_targets AS (
        SELECT dt.target_id, dt.parent_course_id
        FROM public.dim_target dt
        WHERE dt.parent_course_id = ANY (p_course_ids)
    ),

    student_events AS (
        SELECT
            ef.target_id,
            ef.user_id,
            ef.event_time,
            den.event_name,

            den.event_name NOT IN (
                'Course module viewed',
                'Quiz access was prevented',
                'The status of the submission has been viewed',
                'Quiz attempt reviewed',
                'Quiz report viewed'
            ) AS is_non_view

        FROM public.event_fact ef
        JOIN affected_targets atg
            ON atg.target_id = ef.target_id
           AND atg.parent_course_id = ef.course_id
        JOIN public.courses c ON c.course_id = ef.course_id
        JOIN public.subjects s ON s.subject_id = c.subject_id
        JOIN public.dim_semester ds ON ds.semester_id = c.semester_id
        JOIN public.enrollments e
            ON e.course_id = ef.course_id
           AND e.user_id = ef.user_id
           AND e.role_id = 5
        JOIN public.dim_event_name den
            ON den.event_name_id = ef.event_name_id
        WHERE s.is_relevant
          AND ef.event_time >= (ds.first_teaching_day::timestamp AT TIME ZONE 'Europe/Budapest')
          AND ef.event_time < ((ds.teaching_period_end + 1)::timestamp AT TIME ZONE 'Europe/Budapest')
    ),

    target_base AS (
        SELECT
            target_id,
            COUNT(DISTINCT user_id) AS student_count,
            COUNT(*) AS event_count,

            COUNT(*) FILTER (
                WHERE is_non_view
            ) AS non_view_event_count,

            COUNT(DISTINCT event_name) FILTER (
                WHERE is_non_view
            ) AS distinct_event_names_active,

            MIN(event_time) FILTER (
                WHERE is_non_view
            ) AS first_non_view_event_time,

            MAX(event_time) FILTER (
                WHERE is_non_view
            ) AS last_non_view_event_time,

            percentile_cont(0.05) WITHIN GROUP (
                ORDER BY EXTRACT(EPOCH FROM event_time)::double precision
            ) FILTER (
                WHERE is_non_view
            ) AS p05_non_view_epoch,

            percentile_cont(0.95) WITHIN GROUP (
                ORDER BY EXTRACT(EPOCH FROM event_time)::double precision
            ) FILTER (
                WHERE is_non_view
            ) AS p95_non_view_epoch

        FROM student_events
        GROUP BY target_id
    ),

    bucket_activity AS (
        SELECT
            target_id,

            date_bin(
                interval '30 minutes',
                event_time,
                timestamptz '2000-01-01 00:00:00+00'
            ) AS bucket_start,

            COUNT(DISTINCT user_id) AS active_students

        FROM student_events
        WHERE is_non_view
          AND event_time IS NOT NULL

        GROUP BY
            target_id,
            date_bin(
                interval '30 minutes',
                event_time,
                timestamptz '2000-01-01 00:00:00+00'
            )
    ),

    peak_activity AS (
        SELECT
            target_id,
            MAX(active_students) AS peak_30min_students
        FROM bucket_activity
        GROUP BY target_id
    ),

    post_finish AS (
        SELECT
            se.target_id,
            COUNT(*) AS post_finish_view_events

        FROM student_events se
        JOIN target_base tb
            ON tb.target_id = se.target_id

        WHERE se.event_name = 'Course module viewed'
          AND se.event_time > tb.last_non_view_event_time

        GROUP BY se.target_id
    )

    SELECT
        tb.target_id,
        tb.student_count,
        tb.event_count,
        tb.non_view_event_count,
        tb.distinct_event_names_active,
        tb.first_non_view_event_time,
        tb.last_non_view_event_time,

        (
            tb.p95_non_view_epoch - tb.p05_non_view_epoch
        ) / 60.0 AS activity_window_minutes,

        COALESCE(pa.peak_30min_students, 0),

        ROUND(
            COALESCE(pa.peak_30min_students, 0)::numeric
            / NULLIF(tb.student_count, 0),
            6
        ) AS peak_30min_student_share,

        COALESCE(pf.post_finish_view_events, 0),
        now()

    FROM target_base tb
    LEFT JOIN peak_activity pa
        ON pa.target_id = tb.target_id
    LEFT JOIN post_finish pf
        ON pf.target_id = tb.target_id;

	ANALYZE public.target_activity_summary;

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
-- Name: update_batch_statistics(bigint, integer, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_batch_statistics(p_batch_id bigint, p_raw_row_count integer, p_clean_row_count integer, p_invalid_row_count integer) RETURNS bigint
    LANGUAGE sql
    AS $$
    SELECT public.update_batch_statistics(p_batch_id, p_raw_row_count, p_clean_row_count,
                                          p_invalid_row_count, NULL::integer);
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
-- Name: update_courses(bigint[]); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.update_courses(IN p_course_ids bigint[])
    LANGUAGE plpgsql
    AS $$
BEGIN
    WITH affected_courses AS (
        SELECT c.course_id
        FROM public.courses c
        WHERE c.course_id = ANY (p_course_ids)
    ),

    enrollment_stats AS (
        SELECT
            e.course_id,
            COUNT(*)::integer AS enrolled_users
        FROM public.enrollments e
        JOIN affected_courses ac
            ON ac.course_id = e.course_id
        WHERE e.is_currently_enrolled
          AND e.role_id = 5
        GROUP BY e.course_id
    ),

    weekly_rollup AS (
        SELECT
            cwa.course_id,
            SUM(cwa.event_count)::integer AS total_events,

            COUNT(*) FILTER (
                WHERE cwa.active_share_of_currently_enrolled >= 0.15
            )::integer AS active_weeks

        FROM public.course_weekly_activity cwa
        JOIN affected_courses ac
            ON ac.course_id = cwa.course_id

        GROUP BY cwa.course_id
    )

    UPDATE public.courses c
    SET
        enrolled_users = COALESCE(es.enrolled_users, 0),
        total_events = COALESCE(wr.total_events, 0),
        active_weeks = COALESCE(wr.active_weeks, 0),
        calculated_at = now()

    FROM affected_courses ac
    LEFT JOIN enrollment_stats es
        ON es.course_id = ac.course_id
    LEFT JOIN weekly_rollup wr
        ON wr.course_id = ac.course_id

    WHERE c.course_id = ac.course_id;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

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
-- Name: student_class_scope; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.student_class_scope AS
 SELECT DISTINCT e.enrollment_id,
    e.user_id,
    t.course_id,
    t.timetable_id,
    t.course_group_id,
    t.start_time AS class_start_local,
    t.end_time AS class_end_local,
    (t.start_time AT TIME ZONE 'Europe/Budapest'::text) AS class_start_at,
    (t.end_time AT TIME ZONE 'Europe/Budapest'::text) AS class_end_at,
        CASE
            WHEN (t.course_group_id IS NULL) THEN 'course_only_missing_class_group'::text
            WHEN (EXISTS ( SELECT 1
               FROM public.enrollment_groups eg
              WHERE ((eg.enrollment_id = e.enrollment_id) AND (eg.course_group_id = t.course_group_id)))) THEN 'exact_group'::text
            ELSE 'course_only_missing_student_groups'::text
        END AS match_quality
   FROM ((public.timetable t
     JOIN public.enrollments e ON (((e.course_id = t.course_id) AND (e.role_id = 5))))
     JOIN public.dim_user u ON ((u.user_id = e.user_id)))
  WHERE ((u.user_role = 'student'::text) AND ((t.course_group_id IS NULL) OR (EXISTS ( SELECT 1
           FROM public.enrollment_groups eg
          WHERE ((eg.enrollment_id = e.enrollment_id) AND (eg.course_group_id = t.course_group_id)))) OR (NOT (EXISTS ( SELECT 1
           FROM public.enrollment_groups eg
          WHERE (eg.enrollment_id = e.enrollment_id))))));


--
-- Name: event_class_timing; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.event_class_timing AS
 SELECT ef.event_id,
    ef.course_id,
    c.subject_id,
    c.semester_id,
    ef.user_id,
    ef.component_id,
    ef.target_id,
    ef.event_name_id,
    ef.event_time,
    (ef.event_time AT TIME ZONE 'Europe/Budapest'::text) AS event_time_local,
    chosen.timetable_id,
    chosen.course_group_id,
    chosen.class_start_local,
    chosen.class_end_local,
    COALESCE(chosen.match_quality, 'unmatched'::text) AS match_quality,
    COALESCE(chosen.candidate_count, (0)::bigint) AS candidate_count,
        CASE
            WHEN (chosen.timetable_id IS NULL) THEN 'unmatched'::text
            WHEN (ef.event_time < chosen.class_start_at) THEN 'before'::text
            WHEN (ef.event_time < chosen.class_end_at) THEN 'during'::text
            ELSE 'after'::text
        END AS class_phase,
    (EXTRACT(epoch FROM (ef.event_time - chosen.class_start_at)) / 60.0) AS minutes_from_class_start,
    (EXTRACT(epoch FROM (ef.event_time - chosen.class_end_at)) / 60.0) AS minutes_from_class_end,
    (floor((EXTRACT(epoch FROM (ef.event_time - chosen.class_start_at)) / 3600.0)))::integer AS hour_from_class_start
   FROM ((((public.event_fact ef
     JOIN public.courses c ON ((c.course_id = ef.course_id)))
     JOIN public.enrollments e ON (((e.course_id = ef.course_id) AND (e.user_id = ef.user_id) AND (e.role_id = 5))))
     JOIN public.dim_user u ON (((u.user_id = ef.user_id) AND (u.user_role = 'student'::text))))
     LEFT JOIN LATERAL ( SELECT sc.enrollment_id,
            sc.user_id,
            sc.course_id,
            sc.timetable_id,
            sc.course_group_id,
            sc.class_start_local,
            sc.class_end_local,
            sc.class_start_at,
            sc.class_end_at,
            sc.match_quality,
            count(*) OVER () AS candidate_count
           FROM public.student_class_scope sc
          WHERE ((sc.course_id = ef.course_id) AND (sc.user_id = ef.user_id) AND (ef.event_time >= (sc.class_start_at - '24:00:00'::interval)) AND (ef.event_time < (sc.class_end_at + '48:00:00'::interval)))
          ORDER BY
                CASE
                    WHEN (ef.event_time < sc.class_start_at) THEN EXTRACT(epoch FROM (sc.class_start_at - ef.event_time))
                    WHEN (ef.event_time >= sc.class_end_at) THEN EXTRACT(epoch FROM (ef.event_time - sc.class_end_at))
                    ELSE (0)::numeric
                END, (sc.match_quality = 'exact_group'::text) DESC, (abs(EXTRACT(epoch FROM (ef.event_time - sc.class_start_at)))), sc.timetable_id
         LIMIT 1) chosen ON (true));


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
-- Name: mv_batch_affected_courses; Type: MATERIALIZED VIEW; Schema: public; Owner: -
--

CREATE MATERIALIZED VIEW public.mv_batch_affected_courses AS
 WITH affected_courses AS (
         SELECT DISTINCT ef.batch_id,
            ef.course_id,
            'logs'::text AS source_type
           FROM public.event_fact ef
          WHERE (ef.course_id IS NOT NULL)
        UNION ALL
         SELECT DISTINCT cp.batch_id,
            c_1.course_id,
            'participants'::text AS source_type
           FROM (public.clean_participants_data cp
             LEFT JOIN public.courses c_1 ON ((c_1.internal_course_id = cp.internal_course_id)))
        )
 SELECT ac.batch_id,
    ac.course_id,
    c.internal_course_id,
    c.subject_id,
    c.semester_id,
    bool_or((ac.source_type = 'logs'::text)) AS affected_by_logs,
    bool_or((ac.source_type = 'participants'::text)) AS affected_by_participants
   FROM ((affected_courses ac
     JOIN public.batches b ON ((b.batch_id = ac.batch_id)))
     JOIN public.courses c ON ((c.course_id = ac.course_id)))
  WHERE (((b.status = 'processing'::text) AND (b.current_step = 'warehouse_loaded'::text)) OR ((b.status = 'completed'::text) AND (b.current_step = 'completed'::text)))
  GROUP BY ac.batch_id, ac.course_id, c.internal_course_id, c.subject_id, c.semester_id
  WITH NO DATA;


--
-- Name: mv_student_class_scope; Type: MATERIALIZED VIEW; Schema: public; Owner: -
--

CREATE MATERIALIZED VIEW public.mv_student_class_scope AS
 SELECT DISTINCT e.enrollment_id,
    e.user_id,
    t.course_id,
    t.timetable_id,
    t.course_group_id,
    t.start_time AS class_start_local,
    t.end_time AS class_end_local,
    (t.start_time AT TIME ZONE 'Europe/Budapest'::text) AS class_start_at,
    (t.end_time AT TIME ZONE 'Europe/Budapest'::text) AS class_end_at,
        CASE
            WHEN (t.course_group_id IS NULL) THEN 'course_only_missing_class_group'::text
            WHEN (EXISTS ( SELECT 1
               FROM public.enrollment_groups eg
              WHERE ((eg.enrollment_id = e.enrollment_id) AND (eg.course_group_id = t.course_group_id)))) THEN 'exact_group'::text
            ELSE 'course_only_missing_student_groups'::text
        END AS match_quality
   FROM ((public.timetable t
     JOIN public.enrollments e ON (((e.course_id = t.course_id) AND (e.role_id = 5))))
     JOIN public.dim_user u ON ((u.user_id = e.user_id)))
  WHERE ((u.user_role = 'student'::text) AND ((t.course_group_id IS NULL) OR (EXISTS ( SELECT 1
           FROM public.enrollment_groups eg
          WHERE ((eg.enrollment_id = e.enrollment_id) AND (eg.course_group_id = t.course_group_id)))) OR (NOT (EXISTS ( SELECT 1
           FROM public.enrollment_groups eg
          WHERE (eg.enrollment_id = e.enrollment_id))))))
  WITH NO DATA;


--
-- Name: mv_event_class_timing; Type: MATERIALIZED VIEW; Schema: public; Owner: -
--

CREATE MATERIALIZED VIEW public.mv_event_class_timing AS
 SELECT ef.event_id,
    ef.course_id,
    c.subject_id,
    c.semester_id,
    ef.user_id,
    ef.component_id,
    ef.target_id,
    ef.event_name_id,
    ef.event_time,
    (ef.event_time AT TIME ZONE 'Europe/Budapest'::text) AS event_time_local,
    chosen.timetable_id,
    chosen.course_group_id,
    chosen.class_start_local,
    chosen.class_end_local,
    COALESCE(chosen.match_quality, 'unmatched'::text) AS match_quality,
    COALESCE(chosen.candidate_count, (0)::bigint) AS candidate_count,
        CASE
            WHEN (chosen.timetable_id IS NULL) THEN 'unmatched'::text
            WHEN (ef.event_time < chosen.class_start_at) THEN 'before'::text
            WHEN (ef.event_time < chosen.class_end_at) THEN 'during'::text
            ELSE 'after'::text
        END AS class_phase,
    (EXTRACT(epoch FROM (ef.event_time - chosen.class_start_at)) / 60.0) AS minutes_from_class_start,
    (EXTRACT(epoch FROM (ef.event_time - chosen.class_end_at)) / 60.0) AS minutes_from_class_end,
    (floor((EXTRACT(epoch FROM (ef.event_time - chosen.class_start_at)) / 3600.0)))::integer AS hour_from_class_start
   FROM ((((public.event_fact ef
     JOIN public.courses c ON ((c.course_id = ef.course_id)))
     JOIN public.enrollments e ON (((e.course_id = ef.course_id) AND (e.user_id = ef.user_id) AND (e.role_id = 5))))
     JOIN public.dim_user u ON (((u.user_id = ef.user_id) AND (u.user_role = 'student'::text))))
     LEFT JOIN LATERAL ( SELECT sc.enrollment_id,
            sc.user_id,
            sc.course_id,
            sc.timetable_id,
            sc.course_group_id,
            sc.class_start_local,
            sc.class_end_local,
            sc.class_start_at,
            sc.class_end_at,
            sc.match_quality,
            count(*) OVER () AS candidate_count
           FROM public.mv_student_class_scope sc
          WHERE ((sc.course_id = ef.course_id) AND (sc.user_id = ef.user_id) AND (ef.event_time >= (sc.class_start_at - '24:00:00'::interval)) AND (ef.event_time < (sc.class_end_at + '48:00:00'::interval)))
          ORDER BY
                CASE
                    WHEN (ef.event_time < sc.class_start_at) THEN EXTRACT(epoch FROM (sc.class_start_at - ef.event_time))
                    WHEN (ef.event_time >= sc.class_end_at) THEN EXTRACT(epoch FROM (ef.event_time - sc.class_end_at))
                    ELSE (0)::numeric
                END, (sc.match_quality = 'exact_group'::text) DESC, (abs(EXTRACT(epoch FROM (ef.event_time - sc.class_start_at)))), sc.timetable_id
         LIMIT 1) chosen ON (true))
  WITH NO DATA;


--
-- Name: mv_student_course_class_activity; Type: MATERIALIZED VIEW; Schema: public; Owner: -
--

CREATE MATERIALIZED VIEW public.mv_student_course_class_activity AS
 SELECT sc.course_id,
    c.subject_id,
    c.semester_id,
    sc.user_id,
    sc.timetable_id,
    sc.course_group_id,
    sc.class_start_local,
    sc.class_end_local,
    sc.match_quality,
    count(et.event_id) AS event_count,
    count(et.event_id) FILTER (WHERE (et.class_phase = 'before'::text)) AS before_event_count,
    count(et.event_id) FILTER (WHERE (et.class_phase = 'during'::text)) AS during_event_count,
    count(et.event_id) FILTER (WHERE (et.class_phase = 'after'::text)) AS after_event_count,
    count(DISTINCT et.target_id) AS distinct_target_count,
    min(et.event_time_local) AS first_activity_local,
    max(et.event_time_local) AS last_activity_local
   FROM ((public.mv_student_class_scope sc
     JOIN public.courses c ON ((c.course_id = sc.course_id)))
     LEFT JOIN public.mv_event_class_timing et ON (((et.timetable_id = sc.timetable_id) AND (et.user_id = sc.user_id))))
  GROUP BY sc.course_id, c.subject_id, c.semester_id, sc.user_id, sc.timetable_id, sc.course_group_id, sc.class_start_local, sc.class_end_local, sc.match_quality
  WITH NO DATA;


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
-- Name: student_course_class_activity; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.student_course_class_activity AS
 SELECT sc.course_id,
    c.subject_id,
    c.semester_id,
    sc.user_id,
    sc.timetable_id,
    sc.course_group_id,
    sc.class_start_local,
    sc.class_end_local,
    sc.match_quality,
    count(et.event_id) AS event_count,
    count(et.event_id) FILTER (WHERE (et.class_phase = 'before'::text)) AS before_event_count,
    count(et.event_id) FILTER (WHERE (et.class_phase = 'during'::text)) AS during_event_count,
    count(et.event_id) FILTER (WHERE (et.class_phase = 'after'::text)) AS after_event_count,
    count(DISTINCT et.target_id) AS distinct_target_count,
    min(et.event_time_local) AS first_activity_local,
    max(et.event_time_local) AS last_activity_local
   FROM ((public.student_class_scope sc
     JOIN public.courses c ON ((c.course_id = sc.course_id)))
     LEFT JOIN public.event_class_timing et ON (((et.timetable_id = sc.timetable_id) AND (et.user_id = sc.user_id))))
  GROUP BY sc.course_id, c.subject_id, c.semester_id, sc.user_id, sc.timetable_id, sc.course_group_id, sc.class_start_local, sc.class_end_local, sc.match_quality;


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


--
-- Name: vw_batch_semester; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_batch_semester AS
 WITH semester_candidates AS (
         SELECT DISTINCT l.batch_id,
            ds.semester_id
           FROM (public.clean_logs_data l
             LEFT JOIN public.dim_semester ds ON (((ds.academic_year = l.academic_year) AND (ds.semester = l.semester))))
        UNION
         SELECT DISTINCT p.batch_id,
            c.semester_id
           FROM (public.clean_participants_data p
             LEFT JOIN public.courses c ON ((c.internal_course_id = p.internal_course_id)))
        UNION
         SELECT DISTINCT r.batch_id,
            ds.semester_id
           FROM (public.clean_results_data r
             LEFT JOIN public.dim_semester ds ON (((ds.academic_year = r.academic_year) AND (ds.semester = r.semester))))
        UNION
         SELECT DISTINCT t.batch_id,
            ds.semester_id
           FROM (public.clean_timetable_data t
             LEFT JOIN public.dim_semester ds ON (((ds.academic_year = t.academic_year) AND (ds.semester = t.semester))))
        )
 SELECT b.batch_id,
        CASE
            WHEN ((count(sc.semester_id) = 1) AND (count(*) = 1)) THEN min(sc.semester_id)
            ELSE NULL::bigint
        END AS semester_id,
    count(DISTINCT sc.semester_id) AS semester_count
   FROM (public.batches b
     LEFT JOIN semester_candidates sc ON ((sc.batch_id = b.batch_id)))
  GROUP BY b.batch_id;


--
-- Name: vw_data_quality_coverage; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_data_quality_coverage AS
 SELECT ds.semester_id,
    ds.academic_year,
    ds.semester,
    st.source_type,
    count(b.batch_id) AS batch_count,
    sum(b.raw_row_count) AS raw_row_count,
    sum(b.invalid_row_count) AS invalid_row_count,
    ((sum(b.invalid_row_count))::numeric / (NULLIF(sum(b.raw_row_count), 0))::numeric) AS rejection_rate
   FROM (((public.dim_semester ds
     CROSS JOIN ( VALUES ('moodle_logs'::text), ('participants'::text), ('results'::text), ('timetable'::text)) st(source_type))
     LEFT JOIN public.vw_batch_semester bs ON ((bs.semester_id = ds.semester_id)))
     LEFT JOIN public.batches b ON (((b.batch_id = bs.batch_id) AND (b.source_type = st.source_type) AND (b.status = 'completed'::text))))
  GROUP BY ds.semester_id, ds.academic_year, ds.semester, st.source_type;


--
-- Name: vw_rejection_summary; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_rejection_summary AS
 SELECT r.batch_id,
    v.rejection_reason,
    count(*) AS rejected_row_count
   FROM (public.etl_rejected_rows r
     CROSS JOIN LATERAL ( VALUES ('invalid_event_time'::text,r.invalid_event_time), ('invalid_subject_name'::text,r.invalid_subject_name), ('invalid_subject_key'::text,r.invalid_subject_key), ('invalid_target_type'::text,r.invalid_target_type), ('invalid_other_target'::text,r.invalid_other_target), ('invalid_username'::text,r.invalid_username), ('invalid_ip_origin'::text,r.invalid_ip_origin), ('invalid_unknown_ip_origin'::text,r.invalid_unknown_ip_origin), ('invalid_ip'::text,r.invalid_ip), ('invalid_origin'::text,r.invalid_origin), ('invalid_component'::text,r.invalid_component), ('invalid_event_name_mapping'::text,r.invalid_event_name_mapping), ('invalid_event_type_mapping'::text,r.invalid_target_type_mapping), ('invalid_duplicate'::text,r.invalid_duplicate)) v(rejection_reason, is_invalid))
  WHERE v.is_invalid
  GROUP BY r.batch_id, v.rejection_reason;


--
-- Name: batch_source_files batch_source_files_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_source_files
    ADD CONSTRAINT batch_source_files_pkey PRIMARY KEY (batch_id, source_file_id);


--
-- Name: batch_supplementary_files batch_supplementary_files_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_supplementary_files
    ADD CONSTRAINT batch_supplementary_files_pkey PRIMARY KEY (batch_id, supplementary_file_id);


--
-- Name: batches batches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batches
    ADD CONSTRAINT batches_pkey PRIMARY KEY (batch_id);


--
-- Name: clean_logs_data clean_data_batch_source_file_row_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_logs_data
    ADD CONSTRAINT clean_data_batch_source_file_row_uk UNIQUE (batch_id, source_file_id, source_row_number);


--
-- Name: clean_logs_data clean_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_logs_data
    ADD CONSTRAINT clean_data_pkey PRIMARY KEY (clean_id);


--
-- Name: clean_participants_data clean_participants_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_participants_data
    ADD CONSTRAINT clean_participants_data_pkey PRIMARY KEY (participant_id);


--
-- Name: clean_results_data clean_results_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_results_data
    ADD CONSTRAINT clean_results_data_pkey PRIMARY KEY (clean_result_id);


--
-- Name: clean_timetable_data clean_timetable_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_timetable_data
    ADD CONSTRAINT clean_timetable_pkey PRIMARY KEY (clean_timetable_id);


--
-- Name: course_groups course_groups_course_group_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_groups
    ADD CONSTRAINT course_groups_course_group_uk UNIQUE (course_id, course_code, course_type);


--
-- Name: course_groups course_groups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_groups
    ADD CONSTRAINT course_groups_pkey PRIMARY KEY (course_group_id);


--
-- Name: course_student_activity_summary course_student_activity_summary_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_student_activity_summary
    ADD CONSTRAINT course_student_activity_summary_pkey PRIMARY KEY (course_id, user_id);


--
-- Name: course_weekly_activity course_weekly_activity_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_weekly_activity
    ADD CONSTRAINT course_weekly_activity_pkey PRIMARY KEY (course_id, week_start);


--
-- Name: courses courses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.courses
    ADD CONSTRAINT courses_pkey PRIMARY KEY (course_id);


--
-- Name: courses courses_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.courses
    ADD CONSTRAINT courses_unique UNIQUE (subject_id, semester_id, internal_course_id);


--
-- Name: curriculums curriculums_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.curriculums
    ADD CONSTRAINT curriculums_pkey PRIMARY KEY (curriculum_id);


--
-- Name: curriculums curriculums_programme_code_study_semester_study_year_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.curriculums
    ADD CONSTRAINT curriculums_programme_code_study_semester_study_year_key UNIQUE NULLS NOT DISTINCT (programme_code, study_semester, study_year);


--
-- Name: dim_component dim_component_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_component
    ADD CONSTRAINT dim_component_pkey PRIMARY KEY (component_id);


--
-- Name: dim_component dim_component_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_component
    ADD CONSTRAINT dim_component_uk UNIQUE (component);


--
-- Name: dim_event_name dim_event_name_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_event_name
    ADD CONSTRAINT dim_event_name_pkey PRIMARY KEY (event_name_id);


--
-- Name: dim_event_name dim_event_name_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_event_name
    ADD CONSTRAINT dim_event_name_uk UNIQUE (event_name);


--
-- Name: dim_ip_address dim_ip_address_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_ip_address
    ADD CONSTRAINT dim_ip_address_pkey PRIMARY KEY (ip_address_id);


--
-- Name: dim_ip_address dim_ip_address_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_ip_address
    ADD CONSTRAINT dim_ip_address_uk UNIQUE (ip_address);


--
-- Name: dim_origin dim_origin_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_origin
    ADD CONSTRAINT dim_origin_pkey PRIMARY KEY (origin_id);


--
-- Name: dim_origin dim_origin_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_origin
    ADD CONSTRAINT dim_origin_uk UNIQUE (origin);


--
-- Name: dim_semester dim_semester_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_semester
    ADD CONSTRAINT dim_semester_pkey PRIMARY KEY (semester_id);


--
-- Name: dim_semester dim_semester_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_semester
    ADD CONSTRAINT dim_semester_unique UNIQUE (academic_year, semester);


--
-- Name: dim_target dim_target_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_target
    ADD CONSTRAINT dim_target_pkey PRIMARY KEY (target_id);


--
-- Name: dim_user dim_user_internal_user_id_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_user
    ADD CONSTRAINT dim_user_internal_user_id_uk UNIQUE (username_ref, internal_user_id);


--
-- Name: dim_user dim_user_neptun_code_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_user
    ADD CONSTRAINT dim_user_neptun_code_uk UNIQUE (neptun_code);


--
-- Name: dim_user dim_user_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_user
    ADD CONSTRAINT dim_user_pkey PRIMARY KEY (user_id);


--
-- Name: enrollment_groups enrollment_groups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollment_groups
    ADD CONSTRAINT enrollment_groups_pkey PRIMARY KEY (group_enrollment_id);


--
-- Name: enrollment_groups enrollment_groups_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollment_groups
    ADD CONSTRAINT enrollment_groups_unique UNIQUE (enrollment_id, course_group_id);


--
-- Name: enrollments enrollment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollments
    ADD CONSTRAINT enrollment_pkey PRIMARY KEY (enrollment_id);


--
-- Name: enrollments enrollment_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollments
    ADD CONSTRAINT enrollment_unique UNIQUE (user_id, course_id);


--
-- Name: etl_rejected_participants etl_rejected_participants_batch_id_supplementary_file_id_so_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_participants
    ADD CONSTRAINT etl_rejected_participants_batch_id_supplementary_file_id_so_key UNIQUE NULLS NOT DISTINCT (batch_id, supplementary_file_id, source_row_number, source_item_number);


--
-- Name: etl_rejected_participants etl_rejected_participants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_participants
    ADD CONSTRAINT etl_rejected_participants_pkey PRIMARY KEY (rejection_id);


--
-- Name: etl_rejected_results etl_rejected_results_batch_id_supplementary_file_id_source__key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_results
    ADD CONSTRAINT etl_rejected_results_batch_id_supplementary_file_id_source__key UNIQUE NULLS NOT DISTINCT (batch_id, supplementary_file_id, source_row_number, source_item_number);


--
-- Name: etl_rejected_results etl_rejected_results_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_results
    ADD CONSTRAINT etl_rejected_results_pkey PRIMARY KEY (rejection_id);


--
-- Name: etl_rejected_rows etl_rejected_rows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_rows
    ADD CONSTRAINT etl_rejected_rows_pkey PRIMARY KEY (rejection_id);


--
-- Name: etl_rejected_timetable etl_rejected_timetable_batch_id_supplementary_file_id_sourc_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_timetable
    ADD CONSTRAINT etl_rejected_timetable_batch_id_supplementary_file_id_sourc_key UNIQUE NULLS NOT DISTINCT (batch_id, supplementary_file_id, source_row_number, source_item_number);


--
-- Name: etl_rejected_timetable etl_rejected_timetable_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_timetable
    ADD CONSTRAINT etl_rejected_timetable_pkey PRIMARY KEY (rejection_id);


--
-- Name: etl_run_batches etl_run_batches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_run_batches
    ADD CONSTRAINT etl_run_batches_pkey PRIMARY KEY (run_id, batch_id);


--
-- Name: etl_runs etl_runs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_runs
    ADD CONSTRAINT etl_runs_pkey PRIMARY KEY (run_id);


--
-- Name: event_fact event_fact_clean_id_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_clean_id_uk UNIQUE (clean_id);


--
-- Name: event_fact event_fact_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_pkey PRIMARY KEY (event_id);


--
-- Name: raw_logs_data raw_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_logs_data
    ADD CONSTRAINT raw_data_pkey PRIMARY KEY (raw_id);


--
-- Name: raw_participants_data raw_participants_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_participants_data
    ADD CONSTRAINT raw_participants_data_pkey PRIMARY KEY (supplementary_file_id, source_row_number);


--
-- Name: raw_results_data raw_results_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_results_data
    ADD CONSTRAINT raw_results_data_pkey PRIMARY KEY (supplementary_file_id, source_row_number);


--
-- Name: raw_source_files raw_source_files_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_source_files
    ADD CONSTRAINT raw_source_files_pkey PRIMARY KEY (source_file_id);


--
-- Name: raw_source_files raw_source_files_sha256_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_source_files
    ADD CONSTRAINT raw_source_files_sha256_key UNIQUE (sha256);


--
-- Name: raw_timetable_data raw_timetable_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_timetable_data
    ADD CONSTRAINT raw_timetable_data_pkey PRIMARY KEY (supplementary_file_id, source_row_number);


--
-- Name: results results_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.results
    ADD CONSTRAINT results_pkey PRIMARY KEY (result_id);


--
-- Name: semester_calendar semester_calendat_pk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.semester_calendar
    ADD CONSTRAINT semester_calendat_pk PRIMARY KEY (academic_year, semester);


--
-- Name: student_course_component_activity student_course_component_activity_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_pkey PRIMARY KEY (course_id, user_id, day_start, component_id, target_id);


--
-- Name: subject_curriculums subject_curriculums_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subject_curriculums
    ADD CONSTRAINT subject_curriculums_pkey PRIMARY KEY (subject_id, curriculum_id, semester_id);


--
-- Name: subjects subjects_pk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subjects
    ADD CONSTRAINT subjects_pk PRIMARY KEY (subject_id);


--
-- Name: supplementary_source_files supplementary_source_files_identity_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.supplementary_source_files
    ADD CONSTRAINT supplementary_source_files_identity_key UNIQUE (source_type, original_filename, sha256);


--
-- Name: supplementary_source_files supplementary_source_files_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.supplementary_source_files
    ADD CONSTRAINT supplementary_source_files_pkey PRIMARY KEY (supplementary_file_id);


--
-- Name: target_activity_summary target_activity_summary_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.target_activity_summary
    ADD CONSTRAINT target_activity_summary_pkey PRIMARY KEY (target_id);


--
-- Name: timetable timetable_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timetable
    ADD CONSTRAINT timetable_pkey PRIMARY KEY (timetable_id);


--
-- Name: timetable timetable_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timetable
    ADD CONSTRAINT timetable_unique UNIQUE (clean_timetable_id);


--
-- Name: subjects unique_subject; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subjects
    ADD CONSTRAINT unique_subject UNIQUE (subject_name, subject_key);


--
-- Name: dim_target uq_dim_target; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_target
    ADD CONSTRAINT uq_dim_target UNIQUE (target_type, target_name, parent_course_id);


--
-- Name: raw_logs_data uq_raw_source_row; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_logs_data
    ADD CONSTRAINT uq_raw_source_row UNIQUE (source_file_id, source_row_number);


--
-- Name: user_role_codes user_role_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_role_codes
    ADD CONSTRAINT user_role_codes_pkey PRIMARY KEY (role_id);


--
-- Name: user_role_codes user_role_codes_role_name_hu_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_role_codes
    ADD CONSTRAINT user_role_codes_role_name_hu_key UNIQUE (role_name_hu);


--
-- Name: user_role_codes user_role_codes_role_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_role_codes
    ADD CONSTRAINT user_role_codes_role_name_key UNIQUE (role_name);


--
-- Name: batch_source_files_file_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX batch_source_files_file_idx ON public.batch_source_files USING btree (source_file_id);


--
-- Name: batch_supplementary_files_file_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX batch_supplementary_files_file_idx ON public.batch_supplementary_files USING btree (supplementary_file_id);


--
-- Name: clean_participants_lineage_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX clean_participants_lineage_idx ON public.clean_participants_data USING btree (supplementary_file_id, source_row_number, source_item_number) WHERE (supplementary_file_id IS NOT NULL);


--
-- Name: clean_results_lineage_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX clean_results_lineage_idx ON public.clean_results_data USING btree (supplementary_file_id, source_row_number, source_item_number) WHERE (supplementary_file_id IS NOT NULL);


--
-- Name: clean_timetable_lineage_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX clean_timetable_lineage_idx ON public.clean_timetable_data USING btree (supplementary_file_id, source_row_number, source_item_number) WHERE (supplementary_file_id IS NOT NULL);


--
-- Name: idx_etl_run_batches_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_etl_run_batches_batch_id ON public.etl_run_batches USING btree (batch_id);


--
-- Name: idx_event_fact_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_batch_id ON public.event_fact USING btree (batch_id);


--
-- Name: idx_event_fact_course_user_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_course_user_time ON public.event_fact USING btree (course_id, user_id, event_time);


--
-- Name: idx_event_fact_subject_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_subject_time ON public.event_fact USING btree (subject_id, event_time) WITH (fillfactor='100', deduplicate_items='true');


--
-- Name: idx_event_fact_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_time ON public.event_fact USING btree (event_time);


--
-- Name: idx_scca_course_week; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_scca_course_week ON public.student_course_component_activity USING btree (course_id, week_start);


--
-- Name: idx_timetable_course_start; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timetable_course_start ON public.timetable USING btree (course_id, start_time);


--
-- Name: ix_mv_batch_affected_courses_course; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_mv_batch_affected_courses_course ON public.mv_batch_affected_courses USING btree (course_id);


--
-- Name: mv_class_activity_class_user_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX mv_class_activity_class_user_uq ON public.mv_student_course_class_activity USING btree (timetable_id, user_id);


--
-- Name: mv_class_activity_course_start_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_class_activity_course_start_idx ON public.mv_student_course_class_activity USING btree (course_id, class_start_local);


--
-- Name: mv_class_scope_course_user_time_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_class_scope_course_user_time_idx ON public.mv_student_class_scope USING btree (course_id, user_id, class_start_at);


--
-- Name: mv_class_scope_student_class_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX mv_class_scope_student_class_uq ON public.mv_student_class_scope USING btree (timetable_id, user_id);


--
-- Name: mv_event_timing_class_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_event_timing_class_user_idx ON public.mv_event_class_timing USING btree (timetable_id, user_id);


--
-- Name: mv_event_timing_course_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_event_timing_course_user_idx ON public.mv_event_class_timing USING btree (course_id, user_id);


--
-- Name: mv_event_timing_event_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX mv_event_timing_event_uq ON public.mv_event_class_timing USING btree (event_id);


--
-- Name: ux_mv_batch_affected_courses; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ux_mv_batch_affected_courses ON public.mv_batch_affected_courses USING btree (batch_id, course_id);


--
-- Name: batch_source_files batch_source_files_batch_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_source_files
    ADD CONSTRAINT batch_source_files_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id) ON DELETE CASCADE;


--
-- Name: batch_source_files batch_source_files_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_source_files
    ADD CONSTRAINT batch_source_files_file_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);


--
-- Name: batch_supplementary_files batch_supplementary_files_batch_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_supplementary_files
    ADD CONSTRAINT batch_supplementary_files_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id) ON DELETE CASCADE;


--
-- Name: batch_supplementary_files batch_supplementary_files_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batch_supplementary_files
    ADD CONSTRAINT batch_supplementary_files_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);


--
-- Name: clean_logs_data clean_data_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_logs_data
    ADD CONSTRAINT clean_data_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: clean_logs_data clean_logs_data_raw_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_logs_data
    ADD CONSTRAINT clean_logs_data_raw_id_fkey FOREIGN KEY (raw_id) REFERENCES public.raw_logs_data(raw_id);


--
-- Name: clean_participants_data clean_participants_batch_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_participants_data
    ADD CONSTRAINT clean_participants_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);


--
-- Name: clean_participants_data clean_participants_batch_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_participants_data
    ADD CONSTRAINT clean_participants_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: clean_participants_data clean_participants_raw_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_participants_data
    ADD CONSTRAINT clean_participants_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_participants_data(supplementary_file_id, source_row_number);


--
-- Name: clean_results_data clean_results_batch_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_results_data
    ADD CONSTRAINT clean_results_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);


--
-- Name: clean_results_data clean_results_batch_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_results_data
    ADD CONSTRAINT clean_results_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: clean_results_data clean_results_raw_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_results_data
    ADD CONSTRAINT clean_results_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_results_data(supplementary_file_id, source_row_number);


--
-- Name: clean_timetable_data clean_timetable_batch_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_timetable_data
    ADD CONSTRAINT clean_timetable_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);


--
-- Name: clean_timetable_data clean_timetable_batch_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_timetable_data
    ADD CONSTRAINT clean_timetable_batch_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: clean_timetable_data clean_timetable_raw_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_timetable_data
    ADD CONSTRAINT clean_timetable_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_timetable_data(supplementary_file_id, source_row_number);


--
-- Name: course_groups course_groups_course_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_groups
    ADD CONSTRAINT course_groups_course_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- Name: course_student_activity_summary course_student_activity_summary_course_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_student_activity_summary
    ADD CONSTRAINT course_student_activity_summary_course_id FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- Name: course_student_activity_summary course_student_activity_summary_user_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_student_activity_summary
    ADD CONSTRAINT course_student_activity_summary_user_id FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- Name: course_weekly_activity course_weekly_activity_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_weekly_activity
    ADD CONSTRAINT course_weekly_activity_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- Name: courses courses_semester_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.courses
    ADD CONSTRAINT courses_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES public.dim_semester(semester_id);


--
-- Name: courses courses_subject_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.courses
    ADD CONSTRAINT courses_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.subjects(subject_id);


--
-- Name: dim_target dim_target_parent_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_target
    ADD CONSTRAINT dim_target_parent_course_id_fkey FOREIGN KEY (parent_course_id) REFERENCES public.courses(course_id);


--
-- Name: enrollment_groups enrollment_course_group_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollment_groups
    ADD CONSTRAINT enrollment_course_group_id_fkey FOREIGN KEY (course_group_id) REFERENCES public.course_groups(course_group_id);


--
-- Name: enrollments enrollment_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollments
    ADD CONSTRAINT enrollment_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- Name: enrollment_groups enrollment_enrollment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollment_groups
    ADD CONSTRAINT enrollment_enrollment_id_fkey FOREIGN KEY (enrollment_id) REFERENCES public.enrollments(enrollment_id);


--
-- Name: enrollments enrollment_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollments
    ADD CONSTRAINT enrollment_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- Name: etl_rejected_participants etl_rejected_participants_batch_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_participants
    ADD CONSTRAINT etl_rejected_participants_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);


--
-- Name: etl_rejected_participants etl_rejected_participants_raw_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_participants
    ADD CONSTRAINT etl_rejected_participants_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_participants_data(supplementary_file_id, source_row_number);


--
-- Name: etl_rejected_results etl_rejected_results_batch_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_results
    ADD CONSTRAINT etl_rejected_results_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);


--
-- Name: etl_rejected_results etl_rejected_results_raw_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_results
    ADD CONSTRAINT etl_rejected_results_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_results_data(supplementary_file_id, source_row_number);


--
-- Name: etl_rejected_timetable etl_rejected_timetable_batch_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_timetable
    ADD CONSTRAINT etl_rejected_timetable_batch_file_fkey FOREIGN KEY (batch_id, supplementary_file_id) REFERENCES public.batch_supplementary_files(batch_id, supplementary_file_id);


--
-- Name: etl_rejected_timetable etl_rejected_timetable_raw_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_timetable
    ADD CONSTRAINT etl_rejected_timetable_raw_fkey FOREIGN KEY (supplementary_file_id, source_row_number) REFERENCES public.raw_timetable_data(supplementary_file_id, source_row_number);


--
-- Name: etl_run_batches etl_run_batches_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_run_batches
    ADD CONSTRAINT etl_run_batches_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: etl_run_batches etl_run_batches_run_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_run_batches
    ADD CONSTRAINT etl_run_batches_run_id_fkey FOREIGN KEY (run_id) REFERENCES public.etl_runs(run_id);


--
-- Name: event_fact event_fact_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.dim_ip_address(ip_address_id);


--
-- Name: event_fact event_fact_aff_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_aff_user_id_fkey FOREIGN KEY (affected_user_id) REFERENCES public.dim_user(user_id);


--
-- Name: event_fact event_fact_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: event_fact event_fact_clean_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_clean_id_fkey FOREIGN KEY (clean_id) REFERENCES public.clean_logs_data(clean_id);


--
-- Name: event_fact event_fact_component_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_component_id_fkey FOREIGN KEY (component_id) REFERENCES public.dim_component(component_id);


--
-- Name: event_fact event_fact_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- Name: event_fact event_fact_event_name_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_event_name_id_fkey FOREIGN KEY (event_name_id) REFERENCES public.dim_event_name(event_name_id);


--
-- Name: event_fact event_fact_origin_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_origin_id_fkey FOREIGN KEY (origin_id) REFERENCES public.dim_origin(origin_id);


--
-- Name: event_fact event_fact_semester_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES public.dim_semester(semester_id);


--
-- Name: event_fact event_fact_source_file_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);


--
-- Name: event_fact event_fact_subject_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.subjects(subject_id);


--
-- Name: event_fact event_fact_target_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_target_id_fkey FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);


--
-- Name: event_fact event_fact_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- Name: enrollments fk_enrollments_user_role; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.enrollments
    ADD CONSTRAINT fk_enrollments_user_role FOREIGN KEY (role_id) REFERENCES public.user_role_codes(role_id);


--
-- Name: etl_rejected_rows fk_etl_rejected_rows_batch; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_rows
    ADD CONSTRAINT fk_etl_rejected_rows_batch FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: raw_logs_data raw_data_source_file_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_logs_data
    ADD CONSTRAINT raw_data_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);


--
-- Name: raw_participants_data raw_participants_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_participants_data
    ADD CONSTRAINT raw_participants_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);


--
-- Name: raw_results_data raw_results_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_results_data
    ADD CONSTRAINT raw_results_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);


--
-- Name: raw_timetable_data raw_timetable_file_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_timetable_data
    ADD CONSTRAINT raw_timetable_file_fkey FOREIGN KEY (supplementary_file_id) REFERENCES public.supplementary_source_files(supplementary_file_id);


--
-- Name: results results_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.results
    ADD CONSTRAINT results_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- Name: results results_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.results
    ADD CONSTRAINT results_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- Name: student_course_component_activity scca_component_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT scca_component_fkey FOREIGN KEY (component_id) REFERENCES public.dim_component(component_id);


--
-- Name: student_course_component_activity scca_course_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT scca_course_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- Name: student_course_component_activity scca_target_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT scca_target_fkey FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);


--
-- Name: student_course_component_activity scca_user_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT scca_user_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- Name: subject_curriculums subject_curriculums_curriculum_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subject_curriculums
    ADD CONSTRAINT subject_curriculums_curriculum_id_fkey FOREIGN KEY (curriculum_id) REFERENCES public.curriculums(curriculum_id);


--
-- Name: subject_curriculums subject_curriculums_semester_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subject_curriculums
    ADD CONSTRAINT subject_curriculums_semester_id_fkey FOREIGN KEY (semester_id) REFERENCES public.dim_semester(semester_id);


--
-- Name: subject_curriculums subject_curriculums_subject_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subject_curriculums
    ADD CONSTRAINT subject_curriculums_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.subjects(subject_id);


--
-- Name: target_activity_summary target_activity_summary_target_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.target_activity_summary
    ADD CONSTRAINT target_activity_summary_target_id_fkey FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);


--
-- Name: timetable timetable_clean_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timetable
    ADD CONSTRAINT timetable_clean_id_fkey FOREIGN KEY (clean_timetable_id) REFERENCES public.clean_timetable_data(clean_timetable_id);


--
-- Name: timetable timetable_course_group_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timetable
    ADD CONSTRAINT timetable_course_group_id_fkey FOREIGN KEY (course_group_id) REFERENCES public.course_groups(course_group_id);


--
-- Name: timetable timetable_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timetable
    ADD CONSTRAINT timetable_course_id_fkey FOREIGN KEY (course_id) REFERENCES public.courses(course_id);


--
-- PostgreSQL database dump complete
--

\unrestrict Mse41FBYMsV0sGqNtvcszbHTTxPm6TjWcuwgdalylo4jRwRyEY5NgBypfyvFNyN

