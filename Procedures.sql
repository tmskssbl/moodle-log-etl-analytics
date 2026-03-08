CREATE OR REPLACE PROCEDURE ingest_imported(p_batch_id BIGINT)
LANGUAGE plpgsql
AS $$
BEGIN
	INSERT INTO raw_data (
		batch_id,
		course_name,
		event_time,
		username,
		affected_username,
		event_context,
		component,
		event_name,
		description,
		origin,
		ip_address
	)
	SELECT 
		p_batch_id,
		course_name,
		event_time,
		username,
		affected_username,
		event_context,
		component,
		event_name,
		description,
		origin,
		ip_address
	FROM raw_data_stage;
	TRUNCATE raw_data_stage;
	RAISE NOTICE 'DONE';
END;
$$;

CREATE OR REPLACE PROCEDURE clean_raw()
LANGUAGE plpgsql
AS $$
BEGIN
	INSERT INTO clean_data(
		batch_id,
		raw_row_id,
		course_name,
		course_id,
		event_time,
		username,
		affected_username,
		target_type,
		target_name,
		component,
		event_name,
		description,
		origin,
		ip_address
	)
	SELECT 
		batch_id,
		row_id,
		substring(course_name for (position('(' in course_name))), 
		substring(course_name FROM '[A-Z]{1}-[A-Z]{2,}[-_]{1}[0-9A-Z_]{2,}'),
		to_timestamp(event_time, 'DD/MM/YY HH24:MI:SS') AT TIME ZONE 'Europe/Budapest',
		username,
		affected_username,
		CASE
			WHEN event_context = 'Other' THEN 'Other'
			ELSE substring(event_context FOR position(':' in event_context))
		END AS target_type,
		CASE
			WHEN event_context = 'Other' THEN NULL
			ELSE substring(event_context FROM position(':' in event_context)+1)
		END AS target_name,
		component,
		event_name,
		description,
		origin,
		ip_address
	FROM raw_data;
END;
$$;
