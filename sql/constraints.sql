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


