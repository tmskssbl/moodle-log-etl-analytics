--
-- Name: idx_batches_source_file_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_batches_source_file_id ON public.batches USING btree (source_file_id);


--
-- Name: idx_event_fact_course_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_course_time ON public.event_fact USING btree (subject_id, event_time) WITH (fillfactor='100', deduplicate_items='true');


--
-- Name: idx_event_fact_subject_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_subject_time ON public.event_fact USING btree (subject_id, event_time) WITH (fillfactor='100', deduplicate_items='true');


--
-- Name: idx_event_fact_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_time ON public.event_fact USING btree (event_time) WITH (fillfactor='100', deduplicate_items='true');


