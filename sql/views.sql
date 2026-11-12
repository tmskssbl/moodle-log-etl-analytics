-- Timetable-relative activity. All timetable timestamps are Europe/Budapest.
-- Student role follows the existing aggregate procedures (enrollments.role_id=5).
-- Membership/roles are snapshots, not complete historical enrollment intervals.

CREATE OR REPLACE VIEW public.student_class_scope AS
SELECT DISTINCT
    e.enrollment_id, e.user_id, t.course_id, t.timetable_id,
    t.course_group_id, t.start_time AS class_start_local,
    t.end_time AS class_end_local,
    t.start_time AT TIME ZONE 'Europe/Budapest' AS class_start_at,
    t.end_time AT TIME ZONE 'Europe/Budapest' AS class_end_at,
    CASE
        WHEN t.course_group_id IS NULL THEN 'course_only_missing_class_group'
        WHEN EXISTS (
            SELECT 1 FROM public.enrollment_groups eg
            WHERE eg.enrollment_id = e.enrollment_id
              AND eg.course_group_id = t.course_group_id
        ) THEN 'exact_group'
        ELSE 'course_only_missing_student_groups'
    END AS match_quality
FROM public.timetable t
JOIN public.enrollments e ON e.course_id = t.course_id AND e.role_id = 5
JOIN public.dim_user u ON u.user_id = e.user_id
WHERE u.user_role = 'student'
  AND (
      t.course_group_id IS NULL
      OR EXISTS (
          SELECT 1 FROM public.enrollment_groups eg
          WHERE eg.enrollment_id = e.enrollment_id
            AND eg.course_group_id = t.course_group_id
      )
      OR NOT EXISTS (
          SELECT 1 FROM public.enrollment_groups eg
          WHERE eg.enrollment_id = e.enrollment_id
      )
  );

-- One row per eligible student event, including unmatched events.
-- Windows: [start-24 hours, end+48 hours). During: [start,end).
-- Choose the nearest class interval; ties prefer exact group, then nearest
-- start, then timetable_id. An event is counted at most once across classes.
CREATE OR REPLACE VIEW public.event_class_timing AS
SELECT
    ef.event_id, ef.course_id, c.subject_id, c.semester_id,
    ef.user_id, ef.component_id, ef.target_id, ef.event_name_id,
    ef.event_time,
    ef.event_time AT TIME ZONE 'Europe/Budapest' AS event_time_local,
    chosen.timetable_id, chosen.course_group_id,
    chosen.class_start_local, chosen.class_end_local,
    COALESCE(chosen.match_quality, 'unmatched') AS match_quality,
    COALESCE(chosen.candidate_count, 0) AS candidate_count,
    CASE
        WHEN chosen.timetable_id IS NULL THEN 'unmatched'
        WHEN ef.event_time < chosen.class_start_at THEN 'before'
        WHEN ef.event_time < chosen.class_end_at THEN 'during'
        ELSE 'after'
    END AS class_phase,
    EXTRACT(EPOCH FROM (ef.event_time - chosen.class_start_at)) / 60.0
        AS minutes_from_class_start,
    EXTRACT(EPOCH FROM (ef.event_time - chosen.class_end_at)) / 60.0
        AS minutes_from_class_end,
    FLOOR(EXTRACT(EPOCH FROM (ef.event_time - chosen.class_start_at)) / 3600.0)::integer
        AS hour_from_class_start
FROM public.event_fact ef
JOIN public.courses c ON c.course_id = ef.course_id
JOIN public.enrollments e
  ON e.course_id = ef.course_id AND e.user_id = ef.user_id AND e.role_id = 5
JOIN public.dim_user u ON u.user_id = ef.user_id AND u.user_role = 'student'
LEFT JOIN LATERAL (
    SELECT sc.*, COUNT(*) OVER () AS candidate_count
    FROM public.student_class_scope sc
    WHERE sc.course_id = ef.course_id AND sc.user_id = ef.user_id
      AND ef.event_time >= sc.class_start_at - interval '24 hours'
      AND ef.event_time < sc.class_end_at + interval '48 hours'
    ORDER BY
        CASE
            WHEN ef.event_time < sc.class_start_at
                THEN EXTRACT(EPOCH FROM (sc.class_start_at - ef.event_time))
            WHEN ef.event_time >= sc.class_end_at
                THEN EXTRACT(EPOCH FROM (ef.event_time - sc.class_end_at))
            ELSE 0
        END,
        (sc.match_quality = 'exact_group') DESC,
        ABS(EXTRACT(EPOCH FROM (ef.event_time - sc.class_start_at))),
        sc.timetable_id
    LIMIT 1
) chosen ON true;

-- One row per eligible student/class, including zero assigned events.
-- Counts use the exclusive nearest-class assignment above, not every event
-- in each overlapping class window. Do not physically join this to event rows.
CREATE OR REPLACE VIEW public.student_course_class_activity AS
SELECT
    sc.course_id, c.subject_id, c.semester_id, sc.user_id,
    sc.timetable_id, sc.course_group_id, sc.class_start_local,
    sc.class_end_local, sc.match_quality,
    COUNT(et.event_id) AS event_count,
    COUNT(et.event_id) FILTER (WHERE et.class_phase = 'before') AS before_event_count,
    COUNT(et.event_id) FILTER (WHERE et.class_phase = 'during') AS during_event_count,
    COUNT(et.event_id) FILTER (WHERE et.class_phase = 'after') AS after_event_count,
    COUNT(DISTINCT et.target_id) AS distinct_target_count,
    MIN(et.event_time_local) AS first_activity_local,
    MAX(et.event_time_local) AS last_activity_local
FROM public.student_class_scope sc
JOIN public.courses c ON c.course_id = sc.course_id
LEFT JOIN public.event_class_timing et
  ON et.timetable_id = sc.timetable_id AND et.user_id = sc.user_id
GROUP BY sc.course_id, c.subject_id, c.semester_id, sc.user_id,
    sc.timetable_id, sc.course_group_id, sc.class_start_local,
    sc.class_end_local, sc.match_quality;
