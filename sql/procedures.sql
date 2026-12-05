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
    RAISE NOTICE 'filling target dimension';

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

    -- A roster confirms membership. Use the student role only if no role is recorded.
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
        role_id = COALESCE(enrollments.role_id, EXCLUDED.role_id),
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
          AND (
              -- Accept a single subject–semester course.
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
	timetable AS (
    	SELECT DISTINCT
       		subject_name,
        	subject_key,
        	level,
        	language
    	FROM clean_timetable_data
	)
    SELECT DISTINCT
        cd.subject_name,
		cd.subject_key,
        CASE
            WHEN lower(cd.subject_name) ~ '(teszt|test course|demo|sandbox)'
                THEN 'test_demo'
            WHEN lower(cd.subject_name) ~ '(testnevelés|kamarazene|band|zene|önkéntes tevékenység|career week)'
                THEN 'non_academic'
            WHEN lower(cd.subject_name) ~ '(szakmai gyakorlat|internship|thesis work|szakdolgozat|önálló laboratórium|tutored research)'
                THEN 'special_activity'
            ELSE 'academic'
        END AS subject_category,
		ctd.level,
    	ctd.language,
        CASE
            WHEN lower(cd.subject_name) ~ '(teszt|test course|demo|sandbox|testnevelés|kamarazene|band|zene|önkéntes tevékenység|career week)'
                THEN FALSE
            ELSE TRUE
        END AS is_relevant
    FROM unique_subjects AS cd
	LEFT JOIN timetable AS ctd
	  ON ctd.subject_key = cd.subject_key
	 AND ctd.subject_name = cd.subject_name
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
    v_matching_files bigint;
    v_fact_row_count bigint;
    v_step text := 'routing_warehouse_load';
    v_message text;
    v_sqlstate text;
    v_detail text;
    v_hint text;
    v_context text;
BEGIN
    SELECT b.source_type INTO v_source_type
    FROM public.batches AS b WHERE b.batch_id = p_batch_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Unknown batch ID: %', p_batch_id;
    END IF;

    BEGIN
        SELECT count(*), count(*) FILTER (WHERE f.source_type = v_source_type)
        INTO v_file_count, v_matching_files
        FROM (
            SELECT 'logs'::text AS source_type
            FROM public.batch_source_files AS l WHERE l.batch_id = p_batch_id
            UNION ALL
            SELECT sf.source_type
            FROM public.batch_supplementary_files AS l
            JOIN public.supplementary_source_files AS sf USING (supplementary_file_id)
            WHERE l.batch_id = p_batch_id
        ) AS f;

        IF v_file_count <> 1 OR v_matching_files <> 1 THEN
            RAISE EXCEPTION 'Batch % has type %, % file links, and % matching links',
                p_batch_id, v_source_type, v_file_count, v_matching_files;
        END IF;

        v_step := 'loading_warehouse_' || v_source_type;
        CASE v_source_type
            WHEN 'logs' THEN
                CALL public.load_dim_semester(p_batch_id);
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
          AND ef.event_time >= dse.teaching_period_start
          AND ef.event_time < (((dse.teaching_period_end AT TIME ZONE 'Europe/Budapest')::date + interval '1 day') AT TIME ZONE 'Europe/Budapest')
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
    -- Rebuild the selected courses from all qualifying events.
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
        SELECT c.course_id
        FROM public.courses c
        WHERE c.course_id = ANY (p_course_ids)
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

        JOIN public.courses c
            ON c.course_id = ef.course_id

        JOIN public.subjects s
            ON s.subject_id = c.subject_id

        JOIN public.dim_semester dse
            ON dse.semester_id = c.semester_id

        JOIN public.enrollments e
            ON e.course_id = ef.course_id
           AND e.user_id = ef.user_id
           AND e.role_id = 5

        WHERE s.is_relevant
          AND ef.event_time >= dse.teaching_period_start
          AND ef.event_time < (((dse.teaching_period_end AT TIME ZONE 'Europe/Budapest')::date + interval '1 day') AT TIME ZONE 'Europe/Budapest')

        GROUP BY
            ef.course_id,
            date_trunc('week', ef.event_time, 'Europe/Budapest')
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
        w.course_id,
        w.week_start,
        w.event_count,
        ec.currently_enrolled_students,
        ec.ever_enrolled_students,
        w.active_students_week,
        ct.total_course_events,

        ROUND(
            w.event_count::numeric
            / NULLIF(ct.total_course_events, 0),
            6
        ) AS norm_by_course_total,

        ROUND(
            w.event_count::numeric
            / NULLIF(w.active_students_week, 0),
            6
        ) AS events_per_active_student,

        ROUND(
            w.active_students_week::numeric
            / NULLIF(ct.peak_active_students, 0),
            6
        ) AS active_student_share_of_peak,

        ROUND(
            w.event_count::numeric
            / NULLIF(ct.avg_weekly_events, 0),
            6
        ) AS event_count_vs_avg_week_proxy,

        ROUND(
            w.current_roster_events::numeric
            / NULLIF(ec.currently_enrolled_students, 0),
            6
        ) AS events_per_currently_enrolled_student,

        ROUND(
            w.active_current_students::numeric
            / NULLIF(ec.currently_enrolled_students, 0),
            6
        ) AS active_share_of_currently_enrolled,

        now()

    FROM weekly w
    JOIN course_totals ct
        ON ct.course_id = w.course_id
    JOIN enrollment_counts ec
        ON ec.course_id = w.course_id;

	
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
      AND ef.event_time >= dse.teaching_period_start
      AND ef.event_time < (((dse.teaching_period_end AT TIME ZONE 'Europe/Budapest')::date + interval '1 day') AT TIME ZONE 'Europe/Budapest')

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
          AND ef.event_time >= ds.teaching_period_start
          AND ef.event_time < (((ds.teaching_period_end AT TIME ZONE 'Europe/Budapest')::date + interval '1 day') AT TIME ZONE 'Europe/Budapest')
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

