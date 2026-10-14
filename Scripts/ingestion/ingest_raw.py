from pathlib import Path
import hashlib
import os

import psycopg
from psycopg import sql


LANDING = Path(r"D:\itk\Szakdolgozat\logs\Landing")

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
    with conn.transaction():
        row = conn.execute(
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
            RETURNING source_file_id, ingestion_status
            """,
            (path.name, str(path), checksum, size),
        ).fetchone()

    return row


def mark_failed(conn, file_id, message):
    with conn.transaction():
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
            INSERT INTO public.raw_data (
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
            FROM public.raw_data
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


def main():
    dsn = os.environ["PG_DSN"]

    paths = sorted(
        LANDING.glob("logs_*_hash.csv")
    )

    with psycopg.connect(
        dsn, autocommit=True
    ) as conn:
        for path in paths:
            print(f"Processing {path.name}", flush=True)

            checksum = file_hash(path)
            size = path.stat().st_size

            file_id, status = register_file(
                conn, path, checksum, size
            )

            if status == "completed":
                print("  Already imported. Skipping.")
                continue

            # Checking for partial loads
            existing = conn.execute(
                """
                SELECT COUNT(*)
                FROM public.raw_data
                WHERE source_file_id = %s
                """,
                (file_id,),
            ).fetchone()[0]

            if existing:
                raise RuntimeError(
                    f"File {file_id} has {existing} "
                    "RAW rows but is not completed. "
                    "Manual reconciliation required."
                )

            try:
                count = import_file(
                    conn, path, file_id
                )
                print(
                    f"  Imported {count:,} records.",
                    flush=True,
                )
            except Exception as exc:
                mark_failed(conn, file_id, str(exc))
                print(
                    f"  FAILED: {exc}", flush=True
                )
                raise


if __name__ == "__main__":
    main()
