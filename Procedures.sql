
CREATE OR REPLACE PROCEDURE public.clean_raw(
	)
LANGUAGE 'plpgsql'
AS $BODY$
	BEGIN INSERT INTO clean_data(batch_id, raw_row_id, course_name, course_id, event_time, username, affected_username, target_type, target_name, component, event_name, description, origin, ip_address) SELECT batch_id, row_id, TRIM(substring(course_name for (position('(' in course_name)-1))), substring(course_name FROM '[A-Z]{1}-[A-Z]{2,}[-_]{1}[0-9A-Z_]{2,}'), to_timestamp(event_time, 'DD/MM/YY HH24:MI:SS') AT TIME ZONE 'Europe/Budapest', username, affected_username,		CASE			WHEN event_context = 'Other' THEN 'Other'			ELSE substring(event_context FOR position(':' in event_context))		END AS target_type,		CASE			WHEN event_context = 'Other' THEN NULL			ELSE substring(event_context FROM position(':' in event_context)+1)		END AS target_name,		component,		event_name,		description,		origin,		ip_address	FROM raw_data; END; 
$BODY$;

CREATE OR REPLACE PROCEDURE public.ingest_imported(
	)
LANGUAGE 'plpgsql'
AS $BODY$
	BEGIN INSERT INTO raw_data (batch_id, course_name, event_time, username, affected_username, event_context, component, event_name, description, origin, ip_address) SELECT batch_id, course_name, event_time, username, affected_username, event_context, component, event_name, description, origin, ip_address FROM raw_data_stage ON CONFLICT DO NOTHING; TRUNCATE raw_data_stage; END; 
$BODY$;

