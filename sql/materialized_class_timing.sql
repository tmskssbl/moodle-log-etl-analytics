-- Run once in pgAdmin after views.sql. Existing regular views remain unchanged.
-- Cancel previous long-running reads in pgAdmin and Tableau before running.
-- Definitions only: WITH NO DATA prevents expensive work during creation.
-- Deliberately no IF NOT EXISTS: stop rather than silently reuse stale definitions.
BEGIN;
CREATE MATERIALIZED VIEW public.mv_student_class_scope AS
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
  )
WITH NO DATA;

CREATE MATERIALIZED VIEW public.mv_event_class_timing AS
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
    FROM public.mv_student_class_scope sc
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
) chosen ON true
WITH NO DATA;

CREATE MATERIALIZED VIEW public.mv_student_course_class_activity AS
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
FROM public.mv_student_class_scope sc
JOIN public.courses c ON c.course_id = sc.course_id
LEFT JOIN public.mv_event_class_timing et
  ON et.timetable_id = sc.timetable_id AND et.user_id = sc.user_id
GROUP BY sc.course_id, c.subject_id, c.semester_id, sc.user_id,
    sc.timetable_id, sc.course_group_id, sc.class_start_local,
    sc.class_end_local, sc.match_quality
WITH NO DATA;

CREATE UNIQUE INDEX mv_class_scope_student_class_uq
    ON public.mv_student_class_scope (timetable_id, user_id);
CREATE INDEX mv_class_scope_course_user_time_idx
    ON public.mv_student_class_scope (course_id, user_id, class_start_at);
CREATE UNIQUE INDEX mv_event_timing_event_uq
    ON public.mv_event_class_timing (event_id);
CREATE INDEX mv_event_timing_course_user_idx
    ON public.mv_event_class_timing (course_id, user_id);
CREATE INDEX mv_event_timing_class_user_idx
    ON public.mv_event_class_timing (timetable_id, user_id);
CREATE UNIQUE INDEX mv_class_activity_class_user_uq
    ON public.mv_student_course_class_activity (timetable_id, user_id);
CREATE INDEX mv_class_activity_course_start_idx
    ON public.mv_student_course_class_activity (course_id, class_start_local);
COMMIT;

-- Populate by running refresh_class_timing_materialized.sql next.
-- Tableau replacements (keep the same relationship keys):
-- event_class_timing -> mv_event_class_timing
-- student_course_class_activity -> mv_student_course_class_activity
-- Existing regular views still calculate live results; do not use them for these sheets.
