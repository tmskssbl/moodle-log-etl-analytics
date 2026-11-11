--
-- Name: idx_event_fact_course_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_course_time ON public.event_fact USING btree (subject_id, event_time);


--
-- Name: idx_event_fact_subject_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_subject_time ON public.event_fact USING btree (subject_id, event_time) WITH (fillfactor='100', deduplicate_items='true');


--
-- Name: idx_event_fact_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_time ON public.event_fact USING btree (event_time);


-- Timetable-relative activity worksheet.
CREATE INDEX idx_timetable_course_start ON public.timetable (course_id, start_time);
CREATE INDEX idx_event_fact_course_user_time ON public.event_fact (course_id, user_id, event_time);

CREATE INDEX batch_source_files_file_idx
    ON public.batch_source_files (source_file_id);

CREATE INDEX batch_supplementary_files_file_idx
    ON public.batch_supplementary_files (supplementary_file_id);

CREATE UNIQUE INDEX clean_participants_lineage_idx
    ON public.clean_participants_data (supplementary_file_id, source_row_number, source_item_number)
    WHERE supplementary_file_id IS NOT NULL;

CREATE UNIQUE INDEX clean_results_lineage_idx
    ON public.clean_results_data (supplementary_file_id, source_row_number, source_item_number)
    WHERE supplementary_file_id IS NOT NULL;

CREATE UNIQUE INDEX clean_timetable_lineage_idx
    ON public.clean_timetable_data (supplementary_file_id, source_row_number, source_item_number)
    WHERE supplementary_file_id IS NOT NULL;
