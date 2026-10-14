--
-- Name: idx_batches_source_file_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_batches_source_file_id ON public.batches USING btree (source_file_id);


--
-- Name: idx_clean_data_batch_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_batch_id ON public.clean_data USING btree (batch_id);


--
-- Name: idx_clean_data_event_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_event_time ON public.clean_data USING btree (event_time);


--
-- Name: idx_clean_data_subject_course; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_subject_course ON public.clean_data USING btree (subject_name, course_key);


--
-- Name: idx_clean_data_username; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_clean_data_username ON public.clean_data USING btree (username_ref);


--
-- Name: idx_event_fact_course_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_course_time ON public.event_fact USING btree (subject_id, event_time);


--
-- Name: idx_event_fact_subject_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_subject_time ON public.event_fact USING btree (subject_id, event_time);


--
-- Name: idx_event_fact_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_fact_time ON public.event_fact USING btree (event_time);


