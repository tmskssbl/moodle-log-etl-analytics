--
-- PostgreSQL database dump
--

\restrict qZBwqlp4G2LJqBWjUhcEWrrx8rj8Qpc0ednVb12jccfbkcDIWb7QUGc528dsh00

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
			FROM clean_data 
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
			FROM clean_data 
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
			FROM clean_data 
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
			FROM clean_data 
			WHERE batch_id = p_batch_id 
				AND ip_address_ref IS NOT NULL 
		ON CONFLICT DO NOTHING; 	
	END;
$$;


--
-- Name: add_to_dim_semester(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_semester(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_source text;
    v_code   text;
BEGIN
    SELECT source_file
    INTO v_source
    FROM public.batches
    WHERE batch_id = p_batch_id;

    v_code := substring(v_source FROM 'logs_([0-9]{5})_');

    INSERT INTO public.dim_semester (
        batch_id,
        semester_code,
        academic_year,
        semester
    )
    VALUES (
        p_batch_id,
        v_code,
        substring(v_code FROM 1 FOR 2)
            || '/'
            || substring(v_code FROM 3 FOR 2),
        CASE substring(v_code FROM 5 FOR 1)
            WHEN '1' THEN 'I'
            WHEN '2' THEN 'II'
        END
    )
    ON CONFLICT (batch_id)
    DO NOTHING;

    UPDATE public.dim_semester
    SET start_date = '2024-09-09 00:00:00 Europe/Budapest'::timestamptz,
        end_date   = '2024-12-15 23:59:59 Europe/Budapest'::timestamptz
    WHERE semester_code = '24251';

    UPDATE public.dim_semester
    SET start_date = '2025-02-10 00:00:00 Europe/Budapest'::timestamptz,
        end_date   = '2025-05-17 23:59:59 Europe/Budapest'::timestamptz
    WHERE semester_code = '24252';

    UPDATE public.dim_semester
    SET start_date = '2025-09-08 00:00:00 Europe/Budapest'::timestamptz,
        end_date   = '2025-12-13 23:59:59 Europe/Budapest'::timestamptz
    WHERE semester_code = '25261';

    UPDATE public.dim_semester
    SET start_date = '2026-02-09 00:00:00 Europe/Budapest'::timestamptz,
        end_date   = '2026-05-16 23:59:59 Europe/Budapest'::timestamptz
    WHERE semester_code = '25262';

	UPDATE public.dim_semester
	SET start_date = '2023-09-11 00:00:00 Europe/Budapest'::timestamptz,
	    end_date   = '2023-12-09 23:59:59 Europe/Budapest'::timestamptz
	WHERE semester_code = '23241';
	
	UPDATE public.dim_semester
	SET start_date = '2024-03-04 00:00:00 Europe/Budapest'::timestamptz,
	    end_date   = '2024-05-25 23:59:59 Europe/Budapest'::timestamptz
	WHERE semester_code = '23242';

END;
$$;


--
-- Name: add_to_dim_subject(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_subject(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO dim_subject (
        subject_name,
        subject_category,
        is_relevant
    )
    SELECT DISTINCT
        cd.subject_name,
        CASE
            WHEN lower(cd.subject_name) ~ '(teszt|test course|demo|sandbox)'
                THEN 'test_demo'
            WHEN lower(cd.subject_name) ~ '(testnevelés|kamarazene|band|zene|önkéntes tevékenység|career week)'
                THEN 'non_academic'
            WHEN lower(cd.subject_name) ~ '(szakmai gyakorlat|internship|thesis work|szakdolgozat|önálló laboratórium|tutored research)'
                THEN 'special_activity'
            ELSE 'academic'
        END AS subject_category,
        CASE
            WHEN lower(cd.subject_name) ~ '(teszt|test course|demo|sandbox|testnevelés|kamarazene|band|zene|önkéntes tevékenység|career week)'
                THEN FALSE
            ELSE TRUE
        END AS is_relevant
    FROM clean_data cd
    WHERE cd.batch_id = p_batch_id
    ON CONFLICT (subject_name) DO NOTHING;
END;
$$;


--
-- Name: add_to_dim_target(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_target(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE NOTICE 'filling target dimension';

    INSERT INTO public.dim_target (
        target_type,
        target_name,
        parent_course_version_id
    )
    SELECT DISTINCT
        cd.target_type,
        cd.target_name,
        cbs.course_version_id
    FROM public.clean_data cd
    JOIN public.dim_subject ds
        ON ds.subject_name = cd.subject_name
    JOIN public.course_batch_status cbs
        ON cbs.batch_id = cd.batch_id
       AND cbs.subject_id = ds.subject_id
       AND cbs.course_key = cd.course_key
    WHERE cd.batch_id = p_batch_id
      AND cd.target_type IS NOT NULL
      AND (
          cd.target_type = 'Other'
          OR cd.target_type ILIKE 'Deleted%'
          OR cd.target_name IS NOT NULL
      )
      AND cd.course_key IS NOT NULL
    ON CONFLICT (
        target_type,
        target_name,
        parent_course_version_id
    )
    DO NOTHING;

    RAISE NOTICE 'filling target dimension ended';
END;
$$;


--
-- Name: add_to_dim_user(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_dim_user(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN

    WITH users AS (
        SELECT DISTINCT
            username_ref
        FROM public.clean_data
        WHERE batch_id = p_batch_id
          AND username_ref IS NOT NULL

        UNION

        SELECT DISTINCT
            affected_username_ref
        FROM public.clean_data
        WHERE batch_id = p_batch_id
          AND affected_username_ref IS NOT NULL
    ),

    role_events AS (
        SELECT
            COALESCE(
                dc.affected_username_ref,
                dc.username_ref
            ) AS username_ref,

            substring(
                dc.description
                FROM 'assigned the role with id ''([0-9]+)'''
            )::integer AS role_id

        FROM public.clean_data dc
        WHERE dc.batch_id = p_batch_id
          AND dc.event_name = 'Role assigned'
          AND dc.description IS NOT NULL
    ),

    collapsed_users AS (
        SELECT
            u.username_ref,

            CASE
    			WHEN bool_or(re.role_id = 3)
        			THEN 'teacher'
    			ELSE 'student'
			END AS user_role

        FROM users u

        LEFT JOIN role_events re
            ON re.username_ref = u.username_ref

        GROUP BY u.username_ref
    )

    INSERT INTO public.dim_user (
        username_ref,
        user_role
    )
    SELECT
        username_ref,
        user_role
    FROM collapsed_users

    ON CONFLICT (username_ref)
    DO UPDATE SET
        user_role =
            CASE
                WHEN dim_user.user_role IN (
                    'system',
                    'admin',
                    'MB-fac'
                )
                    THEN dim_user.user_role

                WHEN EXCLUDED.user_role = 'teacher'
                    THEN 'teacher'

                WHEN dim_user.user_role = 'teacher'
                    THEN 'teacher'

                ELSE 'student'
            END;


    UPDATE public.dim_user
    SET user_role =
        CASE
            WHEN username_ref = '65110ff4464d'
                THEN 'system'

            WHEN username_ref = '18e105f3c19e'
                THEN 'admin'
        END

    WHERE username_ref IN (
        '65110ff4464d',
        '18e105f3c19e'
    );

END;
$$;


--
-- Name: add_to_event_fact(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.add_to_event_fact(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO public.event_fact (
        clean_id,
        subject_id,
        event_time,
        user_id,
        affected_user_id,
        target_id,
        component_id,
        event_name_id,
        origin_id,
        address_id,
        batch_id,
		course_version_id
    )
    SELECT
        cd.clean_id,
        ds.subject_id,
        cd.event_time,
        du.user_id,
        dau.user_id,
		dt.target_id,
        dcomp.component_id,
        den.event_name_id,
        dor.origin_id,
        dip.ip_address_id,
        cd.batch_id,
		cbs.course_version_id
    FROM public.clean_data cd
    LEFT JOIN public.dim_subject ds
        ON ds.subject_name = cd.subject_name
    LEFT JOIN public.dim_user du
        ON du.username_ref = cd.username_ref
    LEFT JOIN public.dim_user dau
        ON dau.username_ref = cd.affected_username_ref
    LEFT JOIN public.dim_component dcomp
        ON dcomp.component = cd.component
    LEFT JOIN public.dim_event_name den
        ON den.event_name = cd.event_name
    LEFT JOIN public.dim_origin dor
        ON dor.origin = cd.origin
    LEFT JOIN public.dim_ip_address dip
        ON dip.ip_address = cd.ip_address_ref
	LEFT JOIN public.course_batch_status cbs 
		ON cd.batch_id = cbs.batch_id
	   AND cbs.subject_id = ds.subject_id
	   AND cbs.course_key = cd.course_key
	LEFT JOIN public.dim_target dt
		ON cbs.course_version_id = dt.parent_course_version_id
	   AND dt.target_name IS NOT DISTINCT FROM cd.target_name
	   AND dt.target_type = cd.target_type
    WHERE cd.batch_id = p_batch_id
    ON CONFLICT (clean_id) DO NOTHING;
END;
$$;


--
-- Name: classify_course_activity_patterns(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.classify_course_activity_patterns(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    WITH weekly AS (
        SELECT
            cwa.course_version_id,
            cwa.week_start,
            cwa.event_count,
            cwa.total_course_events,
            cwa.active_students_week,
            cwa.currently_enrolled_students,
            cwa.active_share_of_currently_enrolled,

            AVG(cwa.event_count) OVER (
                PARTITION BY cwa.course_version_id
            ) AS avg_weekly_events,

			(FLOOR(
        		EXTRACT(
					EPOCH FROM (cwa.week_start::timestamp - ds.start_date::timestamp)) / 604800) + 1
			)::integer AS semester_week_nr,

			CEIL(
    			EXTRACT(
					EPOCH FROM (ds.end_date::timestamp + interval '1 day' - ds.start_date::timestamp)) / 604800
			)::integer AS semester_week_count,

			CEIL(
	            CEIL(
	                EXTRACT(
	                    EPOCH FROM (
	                        ds.end_date::timestamp + interval '1 day' - ds.start_date::timestamp
							)
						) / 604800
	            ) / 2.0
	        )::integer AS semester_mid_week
			
        FROM course_weekly_activity cwa
        JOIN course_batch_status cbs
            ON cbs.course_version_id = cwa.course_version_id
		JOIN dim_semester ds ON cbs.batch_id = ds.batch_id
        WHERE cbs.batch_id = p_batch_id
    ),

    stats AS (
    SELECT
        course_version_id,

        COUNT(*) FILTER (
            WHERE active_share_of_currently_enrolled >= 0.15
        )::integer AS threshold_active_weeks,

        SUM(event_count)::integer AS total_events,

		--there are unusual patterns in enrollment numbers, so this is not the best metric
        MAX(currently_enrolled_students)::integer AS enrolled_users,

        ROUND(
            SUM(event_count)::numeric
            / NULLIF(MAX(currently_enrolled_students), 0),
            6
        ) AS total_events_per_enrolled_student,

        COUNT(*) FILTER (
            WHERE event_count >= avg_weekly_events * 2
        )::integer AS peak_week_count,

        ROUND(
            MAX(event_count)::numeric / NULLIF(AVG(event_count), 0),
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
		) AS second_half_event_share,

        ROUND(
            COUNT(*) FILTER (
                WHERE active_share_of_currently_enrolled >= 0.15
            )::numeric / NULLIF(MAX(semester_week_count), 0),
            6
        ) AS active_week_share

    FROM weekly
    GROUP BY course_version_id
),

    classified AS (
        SELECT
            cbs.course_version_id,

			--intensity
            CASE
			    WHEN COALESCE(s.total_events, 0) = 0 THEN 'no_activity'
			
			    WHEN COALESCE(s.total_events, 0) < 500
			      OR COALESCE(s.threshold_active_weeks, 0) < 2
			        THEN 'very_low'
			
			    WHEN COALESCE(s.total_events, 0) < 2500
			      OR COALESCE(s.threshold_active_weeks, 0) < 4
			        THEN 'low'
			
			    WHEN COALESCE(s.total_events, 0) < 15000
			      OR COALESCE(s.threshold_active_weeks, 0) < 8
			        THEN 'medium'
			
			    ELSE 'high'
			END AS activity_intensity,

			--intensity reasoning
            CASE
                WHEN COALESCE(s.total_events, 0) = 0
                    THEN 'No usable student activity was found for this course version.'

                WHEN COALESCE(s.total_events, 0) < 500
                  OR COALESCE(s.threshold_active_weeks, 0) < 2
                    THEN 'Very low activity volume or fewer than 2 threshold-active weeks.'

                WHEN COALESCE(s.total_events, 0) < 2500
                  OR COALESCE(s.threshold_active_weeks, 0) < 4
                    THEN 'Low activity volume or fewer than 4 threshold-active weeks.'

                WHEN COALESCE(s.total_events, 0) < 15000
                  OR COALESCE(s.threshold_active_weeks, 0) < 8
                    THEN 'Medium activity volume; temporal classification is usable, but should be interpreted carefully.'

                ELSE 'High activity volume with enough active weeks for stronger temporal classification.'
            END AS activity_intensity_reason,

			--inactive
            (
		    	COALESCE(s.total_events, 0) < 500
		   		OR COALESCE(s.threshold_active_weeks, 0) < 2
			) AS is_inactive,

			--pattern
            CASE
                WHEN COALESCE(s.total_events, 0) = 0
                    THEN 'inactive'

                WHEN COALESCE(s.total_events, 0) < 2500
                  OR COALESCE(s.threshold_active_weeks, 0) < 4
                    THEN 'insufficient_data'

                WHEN s.peak_week_count BETWEEN 3 AND 4
                  AND s.peak_to_avg_ratio >= 2.0
                    THEN 'multi_peak'

                WHEN s.peak_week_count BETWEEN 1 AND 2
                  AND s.peak_to_avg_ratio >= 2.5
                    THEN 'peak_driven'

                WHEN s.first_half_event_share >= 0.65
                    THEN 'front_loaded'

                WHEN s.second_half_event_share >= 0.65
                    THEN 'back_loaded'

                WHEN s.peak_to_avg_ratio < 2.0
                  AND s.threshold_active_weeks >= 8
                    THEN 'steady'

                ELSE 'mixed'
            END AS activity_pattern,

			--pattern reasoning
            CASE
                WHEN COALESCE(s.total_events, 0) = 0
                    THEN 'No usable student activity was found.'

                WHEN COALESCE(s.total_events, 0) < 2500
                  OR COALESCE(s.threshold_active_weeks, 0) < 4
                    THEN 'Not enough activity volume or active weeks for reliable temporal pattern classification.'

                WHEN s.peak_week_count >= 3
                  AND s.peak_to_avg_ratio >= 2.0
                    THEN 'Several weeks are at least 2x the course weekly average.'

                WHEN s.peak_week_count BETWEEN 1 AND 2
                  AND s.peak_to_avg_ratio >= 2.5
                    THEN 'One or two dominant activity peaks.'

                WHEN s.first_half_event_share >= 0.65
                    THEN 'At least 65% of activity is in the first half of the semester.'

                WHEN s.second_half_event_share >= 0.65
                    THEN 'At least 65% of activity is in the second half of the semester.'

                WHEN s.peak_to_avg_ratio < 2.0
                  AND s.threshold_active_weeks >= 8
                    THEN 'Activity has no dominant peak and appears across many threshold-active semester weeks.'

                ELSE 'No dominant temporal pattern detected.'
            END AS activity_pattern_reason,

            s.peak_week_count,
            s.peak_to_avg_ratio,
            s.first_half_event_share,
            s.second_half_event_share,
            s.active_week_share,
            s.threshold_active_weeks,
            s.total_events,
            s.enrolled_users,
            s.total_events_per_enrolled_student
        FROM course_batch_status cbs
        LEFT JOIN stats s
            ON s.course_version_id = cbs.course_version_id
        WHERE cbs.batch_id = p_batch_id
    )

    UPDATE course_batch_status cbs
    SET
        activity_intensity = classified.activity_intensity,
        activity_intensity_reason = classified.activity_intensity_reason,
        is_inactive = classified.is_inactive,

        activity_pattern = classified.activity_pattern,
        activity_pattern_reason = classified.activity_pattern_reason,

        activity_peak_week_count = classified.peak_week_count,
        activity_peak_to_avg_ratio = classified.peak_to_avg_ratio,
        first_half_event_share = classified.first_half_event_share,
        second_half_event_share = classified.second_half_event_share,
        active_week_share = classified.active_week_share,

        active_weeks = COALESCE(classified.threshold_active_weeks, 0),
        total_events = COALESCE(classified.total_events, 0),
        enrolled_users = COALESCE(classified.enrolled_users, 0),
        total_events_per_enrolled_student = classified.total_events_per_enrolled_student,

        calculated_at = now()
    FROM classified
    WHERE classified.course_version_id = cbs.course_version_id
      AND cbs.batch_id = p_batch_id;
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

    -- Create a new ETL processing batch.
    INSERT INTO public.batches (
        source_file_id,
        source_file,
        status,
        current_step,
        load_started_at,
        updated_at
    )
    VALUES (
        p_source_file_id,
        v_source_file,
        'created',
        'batch_created',
        clock_timestamp(),
        clock_timestamp()
    )
    RETURNING batch_id
    INTO v_batch_id;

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

    INSERT INTO public.batches (
        source_file,
        status,
        current_step,
        load_started_at,
        updated_at
    )
    VALUES (
        p_source_file,
        'created',
        'batch_created',
        clock_timestamp(),
        clock_timestamp()
    )
    RETURNING batch_id
    INTO v_batch_id;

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
-- Name: ingest_alteryx_clean(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.ingest_alteryx_clean(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO public.clean_data (
        batch_id,
        source_row_number,
        event_time,
        username_ref,
        affected_username_ref,
        subject_name,
        course_key,
        component,
        target_type,
        target_name,
        event_name,
        description,
        origin,
        ip_address_ref,
        ip_origin
    )
    SELECT
        batch_id,
        source_row_number,
        event_time,
        username_ref,
        affected_username_ref,
        subject_name,
        course_key,
        component,
        target_type,
        target_name,
        event_name,
        description,
        origin,
        ip_address_ref,
        ip_origin
    FROM public.alteryx_clean_stage
    WHERE batch_id = p_batch_id
    ON CONFLICT (batch_id, source_row_number) DO NOTHING;

	DELETE FROM public.alteryx_clean_stage
    WHERE batch_id = p_batch_id;
END;
$$;


--
-- Name: load_course_batch_status(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_course_batch_status(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO public.course_batch_status (
        batch_id,
        subject_id,
        course_key
    )
    SELECT DISTINCT
        dc.batch_id,
        ds.subject_id,
        dc.course_key
    FROM public.clean_data dc
    JOIN public.dim_subject ds
        ON ds.subject_name = dc.subject_name
    WHERE dc.batch_id = p_batch_id
      AND dc.course_key IS NOT NULL
      AND ds.subject_id IS NOT NULL
    ON CONFLICT (batch_id, subject_id, course_key)
    DO NOTHING;
END;
$$;


--
-- Name: load_course_enrollment_fact(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_course_enrollment_fact(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    WITH enrollment_events AS (
        SELECT
            cbs.course_version_id,
            du.user_id,
            dc.event_time,
            dc.event_name,

            CASE
                WHEN dc.event_name = 'Role assigned'
                THEN substring(
                    dc.description
                    FROM 'assigned the role with id ''([0-9]+)'''
                )::integer
            END AS assigned_role_id

        FROM public.clean_data dc

        JOIN public.dim_subject ds
            ON dc.subject_name = ds.subject_name

        JOIN public.course_batch_status cbs
            ON cbs.course_key = dc.course_key
           AND cbs.batch_id = dc.batch_id
           AND cbs.subject_id = ds.subject_id

        JOIN public.dim_user du
            ON du.username_ref =
               COALESCE(dc.affected_username_ref, dc.username_ref)

        WHERE dc.batch_id = p_batch_id
          AND dc.course_key IS NOT NULL
          AND COALESCE(
                dc.affected_username_ref,
                dc.username_ref
              ) IS NOT NULL

          AND dc.event_name IN (
              'User enrolled in course',
              'User unenrolled from course',
              'User enrolment updated',
              'Role assigned'
          )
    ),

    collapsed AS (
        SELECT
            course_version_id,
            user_id,

            MIN(event_time) FILTER (
                WHERE event_name IN (
                    'User enrolled in course',
                    'User enrolment updated'
                )
            ) AS enrolled_at,

            MAX(event_time) FILTER (
                WHERE event_name = 'User unenrolled from course'
            ) AS unenrolled_at,

            COUNT(*) AS source_event_count,

            MAX(assigned_role_id) FILTER (
                WHERE event_name = 'Role assigned'
            ) AS role_id

        FROM enrollment_events
        GROUP BY
            course_version_id,
            user_id
    )

    INSERT INTO public.course_enrollment_fact (
        course_version_id,
        user_id,
        enrolled_at,
        unenrolled_at,
        is_currently_enrolled,
        source_event_count,
        calculated_at,
        role_id
    )

    SELECT
        c.course_version_id,
        c.user_id,
        c.enrolled_at,
        c.unenrolled_at,

        CASE
            WHEN c.unenrolled_at IS NULL THEN true
            WHEN c.enrolled_at IS NOT NULL
                 AND c.enrolled_at > c.unenrolled_at THEN true
            ELSE false
        END AS is_currently_enrolled,

        c.source_event_count,
        now(),
        c.role_id

    FROM collapsed c

    ON CONFLICT (course_version_id, user_id)
    DO UPDATE SET
        enrolled_at = EXCLUDED.enrolled_at,
        unenrolled_at = EXCLUDED.unenrolled_at,
        is_currently_enrolled = EXCLUDED.is_currently_enrolled,
        source_event_count = EXCLUDED.source_event_count,
        calculated_at = now(),
        role_id = EXCLUDED.role_id;

END;
$$;


--
-- Name: load_schema(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.load_schema(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_error_message  text;
    v_error_sqlstate text;
    v_error_detail   text;
    v_error_hint     text;
    v_error_context  text;
BEGIN
    IF p_batch_id IS NULL THEN
        RAISE EXCEPTION 'No batch ID was provided.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.batches
        WHERE batch_id = p_batch_id
    ) THEN
        RAISE EXCEPTION 'Batch % does not exist.', p_batch_id;
    END IF;

    UPDATE public.batches
    SET
        status = 'processing',
        current_step = 'load_schema_started',
        load_finished_at = NULL,
        error_message = NULL,
        error_sqlstate = NULL,
        error_detail = NULL,
        error_hint = NULL,
        error_context = NULL,
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    RAISE NOTICE '[%] Started batch %: % clean rows',
        clock_timestamp(),
        p_batch_id,
        (
            SELECT COUNT(*)
            FROM public.clean_data
            WHERE batch_id = p_batch_id
        );

    UPDATE public.batches
    SET
        current_step = 'dropping_event_fact_indexes',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    DROP INDEX IF EXISTS public.idx_event_fact_course_time;
    DROP INDEX IF EXISTS public.idx_event_fact_time;

    UPDATE public.batches
    SET
        current_step = 'loading_dim_semester',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_semester(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_dim_subject',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_subject(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_dim_user',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_user(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_dim_component',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_component(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_dim_event_name',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_event_name(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_dim_origin',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_origin(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_dim_ip_address',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_ip_address(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_course_batch_status',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.load_course_batch_status(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_dim_target',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_dim_target(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_event_fact',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.add_to_event_fact(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'loading_course_enrollment_fact',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.load_course_enrollment_fact(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'refreshing_course_weekly_activity',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.refresh_course_weekly_activity(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'updating_course_batch_status_stats',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.update_course_batch_status_stats(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'classifying_course_activity_patterns',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.classify_course_activity_patterns(p_batch_id);

    UPDATE public.batches
    SET
        current_step = 'refreshing_course_student_activity_summary',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CALL public.refresh_course_student_activity_summary(p_batch_id);

     UPDATE public.batches
     SET
         current_step = 'refreshing_student_course_component_activity',
         updated_at = clock_timestamp()
     WHERE batch_id = p_batch_id;
    
    CALL public.refresh_student_course_component_activity(p_batch_id);

	CALL public.refresh_target_activity_summary(p_batch_id);

	

    UPDATE public.batches
    SET
        current_step = 'rebuilding_event_fact_indexes',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    CREATE INDEX IF NOT EXISTS idx_event_fact_course_time
        ON public.event_fact (subject_id, event_time);

    CREATE INDEX IF NOT EXISTS idx_event_fact_time
        ON public.event_fact (event_time);

    UPDATE public.batches
    SET
        current_step = 'analyzing_tables',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    ANALYZE public.event_fact;
    ANALYZE public.course_weekly_activity;
    ANALYZE public.course_batch_status;

    UPDATE public.batches
    SET
        status = 'loaded',
        current_step = 'loaded',
        updated_at = clock_timestamp()
    WHERE batch_id = p_batch_id;

    RAISE NOTICE '[%] Finished batch %',
        clock_timestamp(),
        p_batch_id;

EXCEPTION
    WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS
            v_error_message  = MESSAGE_TEXT,
            v_error_sqlstate = RETURNED_SQLSTATE,
            v_error_detail   = PG_EXCEPTION_DETAIL,
            v_error_hint     = PG_EXCEPTION_HINT,
            v_error_context  = PG_EXCEPTION_CONTEXT;

        UPDATE public.batches
        SET
            status = 'failed',
            load_finished_at = clock_timestamp(),
            updated_at = clock_timestamp(),
            error_message = v_error_message,
            error_sqlstate = v_error_sqlstate,
            error_detail = NULLIF(v_error_detail, ''),
            error_hint = NULLIF(v_error_hint, ''),
            error_context = NULLIF(v_error_context, '')
        WHERE batch_id = p_batch_id;

        RAISE WARNING
            'Batch % failed at step %: [%] %',
            p_batch_id,
            (
                SELECT current_step
                FROM public.batches
                WHERE batch_id = p_batch_id
            ),
            v_error_sqlstate,
            v_error_message;
END;
$$;


--
-- Name: refresh_course_student_activity_summary(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_course_student_activity_summary(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM public.course_student_activity_summary csas
    USING public.course_batch_status cbs
    WHERE csas.course_version_id = cbs.course_version_id
      AND cbs.batch_id = p_batch_id;

    INSERT INTO public.course_student_activity_summary (
        course_version_id,
        user_id,
        total_events,
        active_weeks,
        first_activity_at,
        last_activity_at,
        events_per_active_week,
        active_week_share,
        calculated_at
    )
    WITH course_week_counts AS (
        SELECT
            cwa.course_version_id,
            COUNT(DISTINCT cwa.week_start)::numeric AS course_week_count
        FROM public.course_weekly_activity cwa
        JOIN public.course_batch_status cbs
            ON cbs.course_version_id = cwa.course_version_id
        WHERE cbs.batch_id = p_batch_id
        GROUP BY cwa.course_version_id
    ),
    student_rollup AS (
	    SELECT
	        ef.course_version_id,
	        ef.user_id,
	        COUNT(*)::integer AS total_events,
	        COUNT(DISTINCT date_trunc('week', ef.event_time))::integer AS active_weeks,
	        MIN(ef.event_time) AS first_activity_at,
	        MAX(ef.event_time) AS last_activity_at
	    FROM public.event_fact ef
	    JOIN public.course_enrollment_fact cef
	        ON cef.course_version_id = ef.course_version_id
	       AND cef.user_id = ef.user_id
	       AND cef.role_id = 5
	    JOIN public.dim_semester ds
	        ON ds.batch_id = ef.batch_id
	    WHERE ef.batch_id = p_batch_id
	      AND ef.course_version_id IS NOT NULL
	      AND ef.event_time >= ds.start_date
	      AND ef.event_time < ds.end_date
	    GROUP BY
	        ef.course_version_id,
	        ef.user_id
	)
    SELECT
        sr.course_version_id,
        sr.user_id,
        sr.total_events,
        sr.active_weeks,
        sr.first_activity_at,
        sr.last_activity_at,
        ROUND(
            sr.total_events::numeric
            / NULLIF(sr.active_weeks, 0),
            6
        ),
        ROUND(
            sr.active_weeks::numeric
            / NULLIF(cwc.course_week_count, 0),
            6
        ),
        now()
    FROM student_rollup sr
    LEFT JOIN course_week_counts cwc
        ON cwc.course_version_id = sr.course_version_id;

    ANALYZE public.course_student_activity_summary;
END;
$$;


--
-- Name: refresh_course_weekly_activity(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_course_weekly_activity(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM public.course_weekly_activity cwa
    USING public.course_batch_status cbs
    WHERE cwa.course_version_id = cbs.course_version_id
      AND cbs.batch_id = p_batch_id;

    INSERT INTO public.course_weekly_activity (
        course_version_id,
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
    WITH weekly AS (
        SELECT
            ef.course_version_id,
            date_trunc('week', ef.event_time) AS week_start,
            COUNT(*)::integer AS event_count,
            COUNT(DISTINCT ef.user_id)::integer AS active_students_week
        FROM public.event_fact ef
        JOIN public.course_enrollment_fact cef
            ON cef.course_version_id = ef.course_version_id
           AND cef.user_id = ef.user_id
           AND cef.role_id = 5
        JOIN public.dim_subject dsu
            ON dsu.subject_id = ef.subject_id
        JOIN public.dim_semester dse
            ON dse.batch_id = ef.batch_id
        WHERE ef.batch_id = p_batch_id
          AND dsu.is_relevant
          AND ef.event_time >= dse.start_date
          AND ef.event_time < dse.end_date + interval '1 day'
        GROUP BY
            ef.course_version_id,
            date_trunc('week', ef.event_time)
    ),
    enrollment AS (
        SELECT
            cef.course_version_id,
            COUNT(*) AS currently_enrolled_students,
            COUNT(*)::integer AS ever_enrolled_students
        FROM public.course_enrollment_fact cef
        JOIN public.course_batch_status cbs
            ON cbs.course_version_id = cef.course_version_id
        WHERE cbs.batch_id = p_batch_id
          AND cef.role_id = 5
        GROUP BY
            cef.course_version_id
    ),
    course_totals AS (
        SELECT
            w.course_version_id,
            SUM(w.event_count)::integer AS total_course_events,
            COUNT(*) FILTER (
                WHERE w.active_students_week::numeric
                    / NULLIF(e.currently_enrolled_students, 0) >= 0.15
            )::integer AS active_weeks,
            MAX(w.active_students_week)::integer AS max_active_students_in_a_week
        FROM weekly w
        LEFT JOIN enrollment e
            ON e.course_version_id = w.course_version_id
        GROUP BY
            w.course_version_id
    )
    SELECT
        w.course_version_id,
        w.week_start,
        w.event_count,
        e.currently_enrolled_students,
        e.ever_enrolled_students,
        w.active_students_week,
        ct.total_course_events,
        ROUND(
            w.event_count::numeric
            / NULLIF(ct.total_course_events, 0),
            6
        ),
        ROUND(
            w.event_count::numeric
            / NULLIF(w.active_students_week, 0),
            6
        ),
        ROUND(
            w.active_students_week::numeric
            / NULLIF(ct.max_active_students_in_a_week, 0),
            6
        ),
        ROUND(
            w.event_count::numeric
            / NULLIF(ct.active_weeks, 0),
            6
        ),
        ROUND(
            w.event_count::numeric
            / NULLIF(e.currently_enrolled_students, 0),
            6
        ),
        ROUND(
            w.active_students_week::numeric
            / NULLIF(e.currently_enrolled_students, 0),
            6
        ),
        now()
    FROM weekly w
    JOIN course_totals ct
        ON ct.course_version_id = w.course_version_id
    LEFT JOIN enrollment e
        ON e.course_version_id = w.course_version_id;

    ANALYZE public.course_weekly_activity;
END;
$$;


--
-- Name: refresh_student_course_component_activity(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_student_course_component_activity(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM public.student_course_component_activity sca
    USING public.course_batch_status cbs
    WHERE sca.course_version_id = cbs.course_version_id
      AND cbs.batch_id = p_batch_id;

    INSERT INTO public.student_course_component_activity (
        course_version_id,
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
    SELECT
        ef.course_version_id,
        ef.user_id,
        date_trunc('day', ef.event_time) AS day_start,
        ef.component_id,
        ef.target_id,
        COUNT(*)::integer AS event_count,
        COUNT(DISTINCT ef.event_name_id)::integer AS distinct_event_names,
        COUNT(DISTINCT ef.event_time::date)::integer AS active_days,
        MIN(ef.event_time) AS first_event_time,
        MAX(ef.event_time) AS last_event_time,
        now()
    FROM public.event_fact ef
    JOIN public.course_enrollment_fact cef
        ON cef.course_version_id = ef.course_version_id
       AND cef.user_id = ef.user_id
       AND cef.role_id = 5
    JOIN public.dim_subject dsu
        ON dsu.subject_id = ef.subject_id
    JOIN public.dim_semester dse
        ON dse.batch_id = ef.batch_id
    LEFT JOIN public.dim_target dt
        ON dt.target_id = ef.target_id
    WHERE ef.batch_id = p_batch_id
      AND dsu.is_relevant
      AND ef.course_version_id IS NOT NULL
      AND ef.event_time >= dse.start_date
      AND ef.event_time < dse.end_date + interval '1 day'
    GROUP BY
        ef.course_version_id,
        ef.user_id,
        date_trunc('day', ef.event_time),
        ef.component_id,
        ef.target_id;

    ANALYZE public.student_course_component_activity;
END;
$$;


--
-- Name: refresh_target_activity_summary(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.refresh_target_activity_summary(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE NOTICE 'Refreshing target activity summary for batch %', p_batch_id;

    WITH student_events AS (
	    SELECT
	        ef.target_id,
	        ef.user_id,
	        ef.event_time,
	        den.event_name
	    FROM public.event_fact ef
	    JOIN public.course_enrollment_fact cef
	        ON cef.course_version_id = ef.course_version_id
	       AND cef.user_id = ef.user_id
	       AND cef.role_id = 5
	    JOIN public.dim_event_name den
	        ON den.event_name_id = ef.event_name_id
	    WHERE ef.batch_id = p_batch_id
	      AND ef.target_id IS NOT NULL
	),

    target_base AS (
        SELECT
            target_id,

            COUNT(DISTINCT user_id) AS student_count,
            COUNT(*) AS event_count,

            COUNT(*) FILTER (
                WHERE event_name NOT IN ('Course module viewed', 'Quiz access was prevented', 'The status of the submission has been viewed', 'Quiz attempt reviewed', 'Quiz report viewed')
            ) AS non_view_event_count,

            COUNT(DISTINCT event_name) FILTER (
                WHERE event_name NOT IN ('Course module viewed', 'Quiz access was prevented', 'The status of the submission has been viewed', 'Quiz attempt reviewed', 'Quiz report viewed')
            ) AS distinct_event_names_active,

            MIN(event_time) FILTER (
                WHERE event_name NOT IN ('Course module viewed', 'Quiz access was prevented', 'The status of the submission has been viewed', 'Quiz attempt reviewed', 'Quiz report viewed')
            ) AS first_non_view_event_time,

            MAX(event_time) FILTER (
                WHERE event_name NOT IN ('Course module viewed', 'Quiz access was prevented', 'The status of the submission has been viewed', 'Quiz attempt reviewed', 'Quiz report viewed')
				
            ) AS last_non_view_event_time,

            to_timestamp(
			    percentile_cont(0.05)
			        WITHIN GROUP (
			            ORDER BY EXTRACT(EPOCH FROM event_time)
			        )
			        FILTER (
			            WHERE event_name NOT IN ('Course module viewed', 'Quiz access was prevented', 'The status of the submission has been viewed', 'Quiz attempt reviewed', 'Quiz report viewed')
			        )
			) AS p05_non_view_time,

			to_timestamp(
			    percentile_cont(0.95)
			        WITHIN GROUP (
			            ORDER BY EXTRACT(EPOCH FROM event_time)
			        )
			        FILTER (
			            WHERE event_name NOT IN ('Course module viewed', 'Quiz access was prevented', 'The status of the submission has been viewed', 'Quiz attempt reviewed', 'Quiz report viewed')
			        )
			) AS p95_non_view_time

        FROM student_events
        GROUP BY target_id
    ),

    bucket_activity AS (
        SELECT
            target_id,

            date_bin(
                INTERVAL '30 minutes',
                event_time,
                TIMESTAMPTZ '2000-01-01 00:00:00+00'
            ) AS bucket_start,

            COUNT(DISTINCT user_id) AS active_students

        FROM student_events
        WHERE event_name NOT IN ('Course module viewed', 'Quiz access was prevented', 'The status of the submission has been viewed', 'Quiz attempt reviewed', 'Quiz report viewed')

        GROUP BY
            target_id,
            date_bin(
                INTERVAL '30 minutes',
                event_time,
                TIMESTAMPTZ '2000-01-01 00:00:00+00'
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

            COUNT(*) FILTER (
                WHERE se.event_name = 'Course module viewed'
                  AND se.event_time > tb.last_non_view_event_time
            ) AS post_finish_view_events

        FROM student_events se
        JOIN target_base tb
            ON tb.target_id = se.target_id

        GROUP BY se.target_id
    )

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

    SELECT
        tb.target_id,
        tb.student_count,
        tb.event_count,
        tb.non_view_event_count,
        tb.distinct_event_names_active,
        tb.first_non_view_event_time,
        tb.last_non_view_event_time,

        EXTRACT(
            EPOCH FROM (
                tb.p95_non_view_time
                - tb.p05_non_view_time
            )
        ) / 60.0,

        COALESCE(pa.peak_30min_students, 0),

        COALESCE(
            pa.peak_30min_students::numeric
            / NULLIF(tb.student_count, 0),
            0
        ),

        COALESCE(pf.post_finish_view_events, 0),

        now()

    FROM target_base tb

    LEFT JOIN peak_activity pa
        ON pa.target_id = tb.target_id

    LEFT JOIN post_finish pf
        ON pf.target_id = tb.target_id

    ON CONFLICT (target_id)
    DO UPDATE SET
        student_count =
            EXCLUDED.student_count,

        event_count =
            EXCLUDED.event_count,

        non_view_event_count =
            EXCLUDED.non_view_event_count,

        distinct_event_names_active =
            EXCLUDED.distinct_event_names_active,

        first_non_view_event_time =
            EXCLUDED.first_non_view_event_time,

        last_non_view_event_time =
            EXCLUDED.last_non_view_event_time,

        activity_window_minutes =
            EXCLUDED.activity_window_minutes,

        peak_30min_students =
            EXCLUDED.peak_30min_students,

        peak_30min_student_share =
            EXCLUDED.peak_30min_student_share,

        post_finish_view_events =
            EXCLUDED.post_finish_view_events,

        calculated_at =
            now();

    RAISE NOTICE 'Target activity summary refreshed for batch %', p_batch_id;
END;
$$;


--
-- Name: run_schema_load(bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.run_schema_load(p_batch_id bigint) RETURNS bigint
    LANGUAGE plpgsql
    AS $$
BEGIN
	CALL ingest_alteryx_clean(p_batch_id);
    CALL public.load_schema(p_batch_id);
    RETURN p_batch_id;
END;
$$;


--
-- Name: update_batch_statistics(bigint, integer, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_batch_statistics(p_batch_id bigint, p_raw_row_count integer, p_clean_row_count integer, p_invalid_row_count integer) RETURNS bigint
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
        status            = 'processing',
        current_step      = 'statistics_updated',
        updated_at        = now()
    WHERE batch_id = p_batch_id;

    RETURN p_batch_id;
END;
$$;


--
-- Name: update_course_batch_status_stats(bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.update_course_batch_status_stats(IN p_batch_id bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- Calculating active weeks and total student events per course.
    -- Active week threshold: at least 15% of currently enrolled students.
    WITH weekly_rollup AS (
        SELECT
            cwa.course_version_id,
            SUM(cwa.event_count)::integer AS total_events,

            COUNT(*) FILTER (
                WHERE cwa.active_share_of_currently_enrolled >= 0.15
            )::integer AS active_weeks
        FROM public.course_weekly_activity cwa
        JOIN public.course_batch_status cbs
            ON cbs.course_version_id = cwa.course_version_id
        WHERE cbs.batch_id = p_batch_id
        GROUP BY cwa.course_version_id
    ),
    enrollment_stats AS (
        SELECT
            cbs.course_version_id,
            COUNT(*)::integer AS enrolled_users
        FROM public.course_enrollment_fact cef
        JOIN public.course_batch_status cbs
            ON cbs.course_version_id = cef.course_version_id
        WHERE cbs.batch_id = p_batch_id
          AND cef.is_currently_enrolled = true
          AND cef.role_id = 5
        GROUP BY cbs.course_version_id
    )
    UPDATE public.course_batch_status cbs
    SET
        enrolled_users = COALESCE(e.enrolled_users, 0),
        total_events = COALESCE(wr.total_events, 0),
        active_weeks = COALESCE(wr.active_weeks, 0),
        calculated_at = now()
    FROM weekly_rollup wr
    LEFT JOIN enrollment_stats e
        ON e.course_version_id = wr.course_version_id
    WHERE cbs.course_version_id = wr.course_version_id
      AND cbs.batch_id = p_batch_id;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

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


--
-- Name: alteryx_clean_stage alteryx_clean_stage_batch_source_row_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.alteryx_clean_stage
    ADD CONSTRAINT alteryx_clean_stage_batch_source_row_uk UNIQUE (batch_id, source_row_number);


--
-- Name: alteryx_clean_stage alteryx_clean_stage_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.alteryx_clean_stage
    ADD CONSTRAINT alteryx_clean_stage_pkey PRIMARY KEY (clean_id);


--
-- Name: batches batches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batches
    ADD CONSTRAINT batches_pkey PRIMARY KEY (batch_id);


--
-- Name: clean_data clean_data_batch_source_row_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_data
    ADD CONSTRAINT clean_data_batch_source_row_uk UNIQUE (batch_id, source_row_number);


--
-- Name: clean_data clean_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_data
    ADD CONSTRAINT clean_data_pkey PRIMARY KEY (clean_id);


--
-- Name: course_batch_status course_batch_status_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_batch_status
    ADD CONSTRAINT course_batch_status_pkey PRIMARY KEY (course_version_id);


--
-- Name: course_enrollment_fact course_enrollment_fact_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_enrollment_fact
    ADD CONSTRAINT course_enrollment_fact_pkey PRIMARY KEY (course_version_id, user_id);


--
-- Name: course_student_activity_summary course_student_activity_summary_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_student_activity_summary
    ADD CONSTRAINT course_student_activity_summary_pkey PRIMARY KEY (course_version_id, user_id);


--
-- Name: course_batch_status course_version_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_batch_status
    ADD CONSTRAINT course_version_unique UNIQUE (batch_id, subject_id, course_key);


--
-- Name: course_weekly_activity course_weekly_activity_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_weekly_activity
    ADD CONSTRAINT course_weekly_activity_pkey PRIMARY KEY (course_version_id, week_start);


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
    ADD CONSTRAINT dim_semester_pkey PRIMARY KEY (batch_id);


--
-- Name: dim_semester dim_semester_semester_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_semester
    ADD CONSTRAINT dim_semester_semester_code_key UNIQUE (semester_code);


--
-- Name: dim_subject dim_subject_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_subject
    ADD CONSTRAINT dim_subject_pkey PRIMARY KEY (subject_id);


--
-- Name: dim_subject dim_subject_unique_subject_name; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_subject
    ADD CONSTRAINT dim_subject_unique_subject_name UNIQUE (subject_name);


--
-- Name: dim_target dim_target_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_target
    ADD CONSTRAINT dim_target_pkey PRIMARY KEY (target_id);


--
-- Name: dim_user dim_user_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_user
    ADD CONSTRAINT dim_user_pkey PRIMARY KEY (user_id);


--
-- Name: dim_user dim_user_uk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_user
    ADD CONSTRAINT dim_user_uk UNIQUE (username_ref);


--
-- Name: etl_rejected_rows etl_rejected_rows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_rows
    ADD CONSTRAINT etl_rejected_rows_pkey PRIMARY KEY (rejection_id);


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
-- Name: raw_data raw_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_data
    ADD CONSTRAINT raw_data_pkey PRIMARY KEY (raw_id);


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
-- Name: student_course_component_activity student_course_component_activity_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_pkey PRIMARY KEY (course_version_id, user_id, day_start, component_id, target_id);


--
-- Name: target_activity_summary target_activity_summary_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.target_activity_summary
    ADD CONSTRAINT target_activity_summary_pkey PRIMARY KEY (target_id);


--
-- Name: dim_target uq_dim_target; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_target
    ADD CONSTRAINT uq_dim_target UNIQUE (target_type, target_name, parent_course_version_id);


--
-- Name: raw_data uq_raw_source_row; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_data
    ADD CONSTRAINT uq_raw_source_row UNIQUE (source_file_id, source_row_number);


--
-- Name: idx_batches_source_file_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_batches_source_file_id ON public.batches USING btree (source_file_id);


--
-- Name: idx_clean_data_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_batch_id ON public.clean_data USING btree (batch_id);


--
-- Name: idx_clean_data_event_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_event_time ON public.clean_data USING btree (event_time);


--
-- Name: idx_clean_data_subject_course; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_subject_course ON public.clean_data USING btree (subject_name, course_key);


--
-- Name: idx_clean_data_username; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_username ON public.clean_data USING btree (username_ref);


--
-- Name: idx_event_fact_course_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_course_time ON public.event_fact USING btree (subject_id, event_time);


--
-- Name: idx_event_fact_subject_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_subject_time ON public.event_fact USING btree (subject_id, event_time);


--
-- Name: idx_event_fact_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_time ON public.event_fact USING btree (event_time);


--
-- Name: alteryx_clean_stage alteryx_clean_stage_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.alteryx_clean_stage
    ADD CONSTRAINT alteryx_clean_stage_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: batches batches_source_file_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.batches
    ADD CONSTRAINT batches_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);


--
-- Name: clean_data clean_data_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.clean_data
    ADD CONSTRAINT clean_data_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: course_batch_status course_batch_status_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_batch_status
    ADD CONSTRAINT course_batch_status_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: course_batch_status course_batch_status_course_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_batch_status
    ADD CONSTRAINT course_batch_status_course_id_fkey FOREIGN KEY (subject_id) REFERENCES public.dim_subject(subject_id);


--
-- Name: course_enrollment_fact course_enrollment_fact_course_version_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_enrollment_fact
    ADD CONSTRAINT course_enrollment_fact_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES public.course_batch_status(course_version_id);


--
-- Name: course_enrollment_fact course_enrollment_fact_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_enrollment_fact
    ADD CONSTRAINT course_enrollment_fact_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- Name: course_weekly_activity course_weekly_activity_course_version_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_weekly_activity
    ADD CONSTRAINT course_weekly_activity_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES public.course_batch_status(course_version_id);


--
-- Name: course_student_activity_summary csas_course_version_fk; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_student_activity_summary
    ADD CONSTRAINT csas_course_version_fk FOREIGN KEY (course_version_id) REFERENCES public.course_batch_status(course_version_id);


--
-- Name: course_student_activity_summary csas_user_fk; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.course_student_activity_summary
    ADD CONSTRAINT csas_user_fk FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- Name: dim_semester dim_semester_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_semester
    ADD CONSTRAINT dim_semester_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: dim_target dim_target_parent_course_version_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.dim_target
    ADD CONSTRAINT dim_target_parent_course_version_id_fkey FOREIGN KEY (parent_course_version_id) REFERENCES public.course_batch_status(course_version_id);


--
-- Name: event_fact event_fact_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.dim_ip_address(ip_address_id);


--
-- Name: event_fact event_fact_affected_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_affected_user_id_fkey FOREIGN KEY (affected_user_id) REFERENCES public.dim_user(user_id);


--
-- Name: event_fact event_fact_batch_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_batch_id_fkey FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: event_fact event_fact_component_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_component_id_fkey FOREIGN KEY (component_id) REFERENCES public.dim_component(component_id);


--
-- Name: event_fact event_fact_course_version_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES public.course_batch_status(course_version_id);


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
-- Name: event_fact event_fact_subject_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_fact
    ADD CONSTRAINT event_fact_subject_id_fkey FOREIGN KEY (subject_id) REFERENCES public.dim_subject(subject_id);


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
-- Name: etl_rejected_rows fk_etl_rejected_rows_batch; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.etl_rejected_rows
    ADD CONSTRAINT fk_etl_rejected_rows_batch FOREIGN KEY (batch_id) REFERENCES public.batches(batch_id);


--
-- Name: target_activity_summary fk_target_activity_summary_target; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.target_activity_summary
    ADD CONSTRAINT fk_target_activity_summary_target FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);


--
-- Name: raw_data raw_data_source_file_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.raw_data
    ADD CONSTRAINT raw_data_source_file_id_fkey FOREIGN KEY (source_file_id) REFERENCES public.raw_source_files(source_file_id);


--
-- Name: student_course_component_activity student_course_component_activity_component_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_component_id_fkey FOREIGN KEY (component_id) REFERENCES public.dim_component(component_id);


--
-- Name: student_course_component_activity student_course_component_activity_course_version_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_course_version_id_fkey FOREIGN KEY (course_version_id) REFERENCES public.course_batch_status(course_version_id);


--
-- Name: student_course_component_activity student_course_component_activity_target_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_target_id_fkey FOREIGN KEY (target_id) REFERENCES public.dim_target(target_id);


--
-- Name: student_course_component_activity student_course_component_activity_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.student_course_component_activity
    ADD CONSTRAINT student_course_component_activity_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.dim_user(user_id);


--
-- PostgreSQL database dump complete
--

\unrestrict qZBwqlp4G2LJqBWjUhcEWrrx8rj8Qpc0ednVb12jccfbkcDIWb7QUGc528dsh00

