CREATE TABLE IF NOT EXISTS raw_data_stage (
	course_name TEXT,
	event_time TEXT,
	username TEXT,
	affected_username TEXT,
	event_context TEXT,
	component TEXT,
	event_name TEXT,
	description TEXT,
	origin TEXT,
	ip_address TEXT
);

CREATE TABLE IF NOT EXISTS BATCHES(
	batch_id BIGSERIAL PRIMARY KEY,
	source_file TEXT NOT NULL,
	loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw_data (
	row_id BIGSERIAL PRIMARY KEY,
	batch_id BIGINT REFERENCES BATCHES(batch_id),
	course_name TEXT,
	event_time TEXT,
	username TEXT,
	affected_username TEXT,
	event_context TEXT,
	component TEXT,
	event_name TEXT,
	description TEXT,
	origin TEXT,
	ip_address TEXT
);

CREATE TABLE IF NOT EXISTS clean_data (
	row_id BIGSERIAL PRIMARY KEY,
	batch_id BIGINT REFERENCES batches(batch_id),
	raw_row_id BIGINT REFERENCES raw_data(row_id),
	course_name TEXT,
	course_id TEXT,
	event_time TIMESTAMPTZ,
	username TEXT,
	affected_username TEXT,
	target_type TEXT,
	target_name TEXT,
	component TEXT,
	event_name TEXT,
	description TEXT,
	origin TEXT,
	ip_address TEXT
);