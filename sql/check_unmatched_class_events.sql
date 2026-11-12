-- Read-only diagnostic. Replace -1 with the course_id selected in Tableau.
-- Includes matched events so the result also shows the overall coverage.
WITH params AS (
    SELECT -1::bigint AS course_id
),
course_timetable AS MATERIALIZED (
    SELECT t.timetable_id,
           t.start_time AT TIME ZONE 'Europe/Budapest' AS start_at,
           t.end_time AT TIME ZONE 'Europe/Budapest' AS end_at
    FROM public.timetable t
    JOIN params p ON p.course_id = t.course_id
),
eligible_classes AS MATERIALIZED (
    SELECT sc.user_id, sc.class_start_at, sc.class_end_at
    FROM public.student_class_scope sc
    JOIN params p ON p.course_id = sc.course_id
),
events AS MATERIALIZED (
    SELECT et.event_id, et.user_id, et.event_time, et.event_time_local,
           et.timetable_id
    FROM public.event_class_timing et
    JOIN params p ON p.course_id = et.course_id
),
classified AS (
    SELECT e.*,
        CASE
            WHEN e.timetable_id IS NOT NULL THEN 'Matched'
            WHEN e.event_time IS NULL THEN 'Missing event timestamp'
            WHEN NOT EXISTS (SELECT 1 FROM course_timetable)
                THEN 'No timetable rows for this course'
            WHEN NOT EXISTS (
                SELECT 1 FROM eligible_classes sc WHERE sc.user_id = e.user_id
            ) THEN 'No eligible classes for this student (group restriction)'
            WHEN NOT EXISTS (
                SELECT 1 FROM course_timetable t
                WHERE e.event_time >= t.start_at - interval '24 hours'
                  AND e.event_time < t.end_at + interval '48 hours'
            ) THEN 'Outside all course class windows'
            WHEN NOT EXISTS (
                SELECT 1 FROM eligible_classes sc
                WHERE sc.user_id = e.user_id
                  AND e.event_time >= sc.class_start_at - interval '24 hours'
                  AND e.event_time < sc.class_end_at + interval '48 hours'
            ) THEN 'Class in window exists, but student group excludes it'
            ELSE 'Unexpected unmatched: eligible class exists in window'
        END AS reason
    FROM events e
)
SELECT reason,
       COUNT(*) AS event_count,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_course_events,
       COUNT(DISTINCT user_id) AS student_count,
       MIN(event_time_local) AS first_event_local,
       MAX(event_time_local) AS last_event_local
FROM classified
GROUP BY reason
ORDER BY event_count DESC;
