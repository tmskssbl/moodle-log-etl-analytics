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


