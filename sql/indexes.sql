--
-- Name: batch_source_files_file_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX batch_source_files_file_idx ON public.batch_source_files USING btree (source_file_id);


--
-- Name: batch_supplementary_files_file_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX batch_supplementary_files_file_idx ON public.batch_supplementary_files USING btree (supplementary_file_id);


--
-- Name: clean_participants_lineage_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX clean_participants_lineage_idx ON public.clean_participants_data USING btree (supplementary_file_id, source_row_number, source_item_number) WHERE (supplementary_file_id IS NOT NULL);


--
-- Name: clean_results_lineage_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX clean_results_lineage_idx ON public.clean_results_data USING btree (supplementary_file_id, source_row_number, source_item_number) WHERE (supplementary_file_id IS NOT NULL);


--
-- Name: clean_timetable_lineage_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX clean_timetable_lineage_idx ON public.clean_timetable_data USING btree (supplementary_file_id, source_row_number, source_item_number) WHERE (supplementary_file_id IS NOT NULL);


--
-- Name: idx_event_fact_course_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_course_time ON public.event_fact USING btree (subject_id, event_time);


--
-- Name: idx_event_fact_course_user_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_course_user_time ON public.event_fact USING btree (course_id, user_id, event_time);


--
-- Name: idx_event_fact_subject_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_subject_time ON public.event_fact USING btree (subject_id, event_time) WITH (fillfactor='100', deduplicate_items='true');


--
-- Name: idx_event_fact_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_time ON public.event_fact USING btree (event_time);


--
-- Name: idx_timetable_course_start; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timetable_course_start ON public.timetable USING btree (course_id, start_time);


--
-- Name: mv_class_activity_class_user_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX mv_class_activity_class_user_uq ON public.mv_student_course_class_activity USING btree (timetable_id, user_id);


--
-- Name: mv_class_activity_course_start_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_class_activity_course_start_idx ON public.mv_student_course_class_activity USING btree (course_id, class_start_local);


--
-- Name: mv_class_scope_course_user_time_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_class_scope_course_user_time_idx ON public.mv_student_class_scope USING btree (course_id, user_id, class_start_at);


--
-- Name: mv_class_scope_student_class_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX mv_class_scope_student_class_uq ON public.mv_student_class_scope USING btree (timetable_id, user_id);


--
-- Name: mv_event_timing_class_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_event_timing_class_user_idx ON public.mv_event_class_timing USING btree (timetable_id, user_id);


--
-- Name: mv_event_timing_course_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX mv_event_timing_course_user_idx ON public.mv_event_class_timing USING btree (course_id, user_id);


--
-- Name: mv_event_timing_event_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX mv_event_timing_event_uq ON public.mv_event_class_timing USING btree (event_id);



CREATE INDEX idx_event_fact_batch_id ON public.event_fact (batch_id);
