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


