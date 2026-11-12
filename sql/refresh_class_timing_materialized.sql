-- Run after materialized_class_timing.sql, then after relevant ETL changes.
-- Initial event matching can still take time. Summary reads stored matches only.
-- One transaction publishes a consistent set; normal refresh blocks readers.
BEGIN ISOLATION LEVEL REPEATABLE READ;
REFRESH MATERIALIZED VIEW public.mv_student_class_scope;
ANALYZE public.mv_student_class_scope;
REFRESH MATERIALIZED VIEW public.mv_event_class_timing;
ANALYZE public.mv_event_class_timing;
REFRESH MATERIALIZED VIEW public.mv_student_course_class_activity;
ANALYZE public.mv_student_course_class_activity;
COMMIT;

SELECT COUNT(*) AS student_class_rows
FROM public.mv_student_course_class_activity;

SELECT match_quality, COUNT(*) AS event_count
FROM public.mv_event_class_timing
WHERE course_id = 14351
GROUP BY match_quality;
