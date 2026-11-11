import argparse
from pathlib import Path
import hashlib
import json
import os
import sys

import psycopg
from psycopg import sql


COLUMNS = [
    "course_name",
    "event_time_raw",
    "user_full_name",
    "affected_user",
    "event_context",
    "component",
    "event_name",
    "description",
    "origin",
    "ip_address",
    "ip_origin",
]


def file_hash(path):
    digest = hashlib.sha256()

    with path.open("rb") as f:
        for chunk in iter(
            lambda: f.read(4 * 1024 * 1024), b""
        ):
            digest.update(chunk)

    return digest.hexdigest()


def register_file(conn, path, checksum, size):
    return conn.execute(
        """
        INSERT INTO public.raw_source_files (
            original_filename,
            archive_path,
            sha256,
            file_size_bytes
        )
        VALUES (%s, %s, %s, %s)
        ON CONFLICT (sha256)
        DO UPDATE SET sha256 = EXCLUDED.sha256
        RETURNING source_file_id
        """,
        (path.name, str(path), checksum, size),
    ).fetchone()[0]


def mark_failed(conn, file_id, message):
    conn.execute(
        """
        UPDATE public.raw_source_files
        SET ingestion_status = 'failed',
            ingestion_finished_at = clock_timestamp(),
            ingestion_error = %s
        WHERE source_file_id = %s
        """,
        (message[:4000], file_id),
    )


def import_file(conn, path, file_id):
    # One transaction for the complete import.
    # Any failure rolls back all RAW inserts.
    with conn.transaction():
        conn.execute(
            """
            UPDATE public.raw_source_files
            SET ingestion_status = 'importing',
                ingestion_started_at = clock_timestamp(),
                ingestion_finished_at = NULL,
                ingestion_error = NULL
            WHERE source_file_id = %s
            """,
            (file_id,),
        )

        conn.execute(
            """
            CREATE TEMP TABLE csv_import (
                source_row_number bigint
                    GENERATED ALWAYS AS IDENTITY,
                course_name text,
                event_time_raw text,
                user_full_name text,
                affected_user text,
                event_context text,
                component text,
                event_name text,
                description text,
                origin text,
                ip_address text,
                ip_origin text
            ) ON COMMIT DROP
            """
        )

        copy_query = sql.SQL(
            """
            COPY csv_import ({})
            FROM STDIN
            WITH (
                FORMAT csv,
                HEADER true,
                DELIMITER ';',
                ENCODING 'UTF8'
            )
            """
        ).format(
            sql.SQL(", ").join(
                map(sql.Identifier, COLUMNS)
            )
        )

        with conn.cursor() as cur:
            with cur.copy(copy_query) as copy:
                with path.open("rb") as source:
                    while chunk := source.read(
                        4 * 1024 * 1024
                    ):
                        copy.write(chunk)

        # Assign source row numbers and transfer to RAW.
        insert_query = sql.SQL(
            """
            INSERT INTO public.raw_logs_data (
                source_file_id,
                source_row_number,
                {}
            )
            SELECT %s, source_row_number, {}
            FROM csv_import
            ORDER BY source_row_number
            """
        ).format(
            sql.SQL(", ").join(
                map(sql.Identifier, COLUMNS)
            ),
            sql.SQL(", ").join(
                map(sql.Identifier, COLUMNS)
            ),
        )

        conn.execute(insert_query, (file_id,))

        imported = conn.execute(
            "SELECT COUNT(*) FROM csv_import"
        ).fetchone()[0]

        stored = conn.execute(
            """
            SELECT COUNT(*)
            FROM public.raw_logs_data
            WHERE source_file_id = %s
            """,
            (file_id,),
        ).fetchone()[0]

        if imported != stored:
            raise RuntimeError(
                f"Count mismatch: {imported} != {stored}"
            )

        conn.execute(
            """
            UPDATE public.raw_source_files
            SET ingestion_status = 'completed',
                imported_row_count = %s,
                ingestion_finished_at = clock_timestamp(),
                ingestion_error = NULL
            WHERE source_file_id = %s
            """,
            (stored, file_id),
        )

    return stored


def ingest_file(conn, path, file_id):
    failure = None
    with conn.transaction():
        # Keep the lock through the import or failure update so retries cannot race.
        status = conn.execute(
            """
            SELECT ingestion_status FROM public.raw_source_files
            WHERE source_file_id = %s FOR UPDATE
            """,
            (file_id,),
        ).fetchone()[0]
        if status == "completed":
            return None

        existing = conn.execute(
            "SELECT COUNT(*) FROM public.raw_logs_data WHERE source_file_id = %s",
            (file_id,),
        ).fetchone()[0]
        if existing:
            raise RuntimeError(
                f"File {file_id} has {existing} RAW rows but is not completed. "
                "Manual reconciliation required."
            )

        try:
            return import_file(conn, path, file_id)
        except Exception as exc:
            failure = exc
            mark_failed(conn, file_id, str(exc))

    raise failure


def claim_batches(conn, files):
    handoff = []
    # Import all files first, then commit the claims together. Locking in
    # file ID order avoids deadlocks between overlapping sets of files.
    with conn.transaction():
        for file_id, path in sorted(files.items()):
            batch_id = conn.execute(
                "SELECT public.claim_moodle_batch(%s::bigint)", (file_id,),
            ).fetchone()[0]
            if batch_id is None:
                print(f"  File {file_id}: processing already complete or in progress.",
                      file=sys.stderr, flush=True)
                continue

            handoff.append({
                "FullPath": str(path),
                "FileName": path.name,
                "source_file_id": file_id,
                "batch_id": batch_id,
            })
    return handoff


def main():
    parser = argparse.ArgumentParser(description="Load selected Moodle log exports into RAW")
    parser.add_argument("--claim-batches", action="store_true",
                        help="claim processing batches and write the Alteryx handoff as JSON")
    parser.add_argument("files", nargs="+", type=Path, help="paths to logs_*_hash.csv exports")
    args = parser.parse_args()
    paths = [path.resolve() for path in args.files]
    for path in paths:
        if not path.is_file() or not path.match("logs_*_hash.csv"):
            parser.error(f"Expected an existing logs_*_hash.csv file: {path}")

    dsn = os.environ.get("PG_DSN")
    if not dsn:
        parser.exit(1, "Set PG_DSN before running ingestion.\n")

    progress = sys.stderr if args.claim_batches else sys.stdout
    ready_files = {}
    with psycopg.connect(
        dsn, autocommit=True
    ) as conn:
        for path in paths:
            print(f"Processing {path.name}", file=progress, flush=True)

            checksum = file_hash(path)
            size = path.stat().st_size

            file_id = register_file(conn, path, checksum, size)

            try:
                count = ingest_file(conn, path, file_id)
            except Exception as exc:
                print(f"  FAILED: {exc}", file=progress, flush=True)
                raise
            if count is None:
                print("  Already imported. Skipping raw import.", file=progress, flush=True)
            else:
                print(f"  Imported {count:,} records.", file=progress, flush=True)
            ready_files.setdefault(file_id, path)

        if args.claim_batches:
            handoff = claim_batches(conn, ready_files)

    if args.claim_batches:
        print(json.dumps(handoff), flush=True)


if __name__ == "__main__":
    main()
