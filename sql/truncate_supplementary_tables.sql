BEGIN;

TRUNCATE TABLE
    public.batch_supplementary_files,
    public.supplementary_source_files,
    public.raw_participants_data,
    public.raw_results_data,
    public.raw_timetable_data,
    public.clean_participants_data,
    public.clean_results_data,
    public.clean_timetable_data,
    public.timetable
RESTART IDENTITY RESTRICT;

DELETE FROM public.batches AS b
USING supplementary_batches_to_reset AS reset
WHERE b.batch_id = reset.batch_id;

COMMIT;
