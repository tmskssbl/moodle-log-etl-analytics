--Checking for duplicates in imported data

--Number of rows, distinct rows and duplicate rows
WITH
dist AS (
	SELECT COUNT(*) AS c_distinct FROM (SELECT DISTINCT * FROM raw_data_stage)
),
total AS (
	SELECT COUNT(*) AS c_total FROM raw_data_stage
	 )
SELECT c_distinct, c_total, c_total - c_distinct AS c_dupl FROM dist, total;



SELECT COUNT(*), * FROM raw_data_stage
GROUP BY 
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
HAVING COUNT(*) > 1
ORDER BY COUNT(*) DESC;


--Examples
SELECT * FROM raw_data_stage
WHERE event_time = '1/12/24, 21:04:58';

SELECT * FROM raw_data_stage
WHERE event_time = '13/10/24, 01:06:19';

SELECT * FROM clean_data;
		
