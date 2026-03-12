#!/bin/bash


# -e flag forces the script to end if any of the commands fail. We do not want to load unprocessed data.
set -euo pipefail
START_TIME=$(date +%s)

# creating variables for database login and filename

DB="etl_test1"
USER="postgres"
HOST="192.168.48.1"
FILE="${1:-}"


# Checking wether a filename/path was given as argument (-z flag: string lenght is 0) and its valididity. Suggest correct usage, if not.

if [ -z "$FILE" ]; then
    echo "Usage: ./load_log.sh <csv_file>"
    exit 1
fi

if [ ! -f "$FILE" ]; then
    echo "Error: file '$FILE' not found."
    exit 1
fi

# Creating a temporary file, sorting and deduplicating the data at this stage

echo "Processing $FILE"

TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT

BEFORE=$(wc -l < "$FILE")
echo "Deduplicating..."
head -n 1 "$FILE" > "$TMP"
tail -n +2 "$FILE" | LC_ALL=C sort -u >> "$TMP"
AFTER=$(wc -l < "$TMP")

echo "Rows before: $BEFORE"
echo "Rows after:  $AFTER"
echo "Duplicates removed: $((BEFORE - AFTER))"

echo "Creating batch record..."
BATCH_ID=$(psql -h "$HOST" -U "$USER" -d "$DB" -t -A -q \
  -c "INSERT INTO batches (source_file, loaded_at, row_count_raw, row_count_dedup) VALUES ('$FILE', to_timestamp($START_TIME), $BEFORE, $AFTER) RETURNING batch_id;")

echo "Batch ID: $BATCH_ID"

# Connecting to PostgreSQL server and loading in the raw data with the use of \COPY

echo "Loading into PostgreSQL..."



psql -h "$HOST" -U "$USER" -d "$DB" -q \
-c "\copy raw_data_stage (course_name,event_time,username,affected_username,event_context,component,event_name,description,origin,ip_address) FROM '$TMP' WITH (FORMAT csv, HEADER true, DELIMITER ';', NULL '-')"

echo "Adding batch ID..."
psql -h "$HOST" -U "$USER" -d "$DB" -q \
-c "UPDATE raw_data_stage SET batch_id = $BATCH_ID WHERE batch_id IS NULL;"
echo "Cleaning data..."
psql -h "$HOST" -U "$USER" -d "$DB" -q -c "CALL ingest_imported();"
psql -h "$HOST" -U "$USER" -d "$DB" -q -c "CALL clean_raw();"
END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))

psql -h "$HOST" -U "$USER" -d "$DB" -q \
-c "UPDATE batches SET load_finished_at = to_timestamp($END_TIME) WHERE batch_id = $BATCH_ID;"
echo "Process finished."
echo "Elapsed time: ${ELAPSED}s"