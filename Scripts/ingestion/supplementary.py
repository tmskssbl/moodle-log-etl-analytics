"""Register and stage supplementary files for Alteryx cleaning."""

import argparse
import csv
import hashlib
from io import StringIO
import json
import os
from pathlib import Path

import psycopg
from psycopg import sql
from psycopg.types.json import Jsonb


LANDING_ROOT = Path(__file__).resolve().parents[2] / "other sources" / "Landing"


def map_rows(headers, rows, fields, first_row):
    headers = [str(header).strip() if header is not None else "" for header in headers]
    missing = [header for header in fields if headers.count(header) != 1]
    if missing:
        raise ValueError("Missing or ambiguous headers: " + ", ".join(missing))

    for number, values in enumerate(rows, first_row):
        if not values or all(value in (None, "") for value in values):
            continue
        values = [None if value is None else str(value) for value in values]
        if len(values) != len(headers):
            yield number, values, "Unexpected number of columns"
            continue
        yield number, {key: value for key, value in zip(headers, values) if key}, None


def csv_rows(content, delimiter, fields):
    reader = csv.reader(StringIO(content.decode("utf-8-sig"), newline=""),
                        delimiter=delimiter, strict=True)
    # Row numbers count logical CSV records after the header, as in ingest_logs.py.
    yield from map_rows(next(reader, []), reader, fields, first_row=1)


def copy_rows(conn, table, columns, rows):
    statement = sql.SQL("COPY public.{} ({}) FROM STDIN").format(
        sql.Identifier(table), sql.SQL(", ").join(map(sql.Identifier, columns))
    )
    with conn.cursor().copy(statement) as copy:
        for row in rows:
            copy.write_row(row)


def raw_row(file_id, number, values, error):
    payload = values if isinstance(values, dict) else {"malformed_values": values}
    return file_id, number, Jsonb(payload), error


def copy_raw_rows(conn, source_type, rows):
    copy_rows(conn, f"raw_{source_type}_data",
              ("supplementary_file_id", "source_row_number", "payload", "rejection_reason"), rows)


def register_file(conn, path, source_type, content):
    checksum = hashlib.sha256(content).hexdigest()
    return conn.execute(
        """
        INSERT INTO public.supplementary_source_files
            (source_type, original_filename, archive_path, sha256, file_size_bytes)
        VALUES (%s, %s, %s, %s, %s)
        ON CONFLICT (source_type, original_filename, sha256)
        DO UPDATE SET sha256 = EXCLUDED.sha256
        RETURNING supplementary_file_id
        """, (source_type, path.name, str(path), checksum, len(content)),
    ).fetchone()[0]


def register_files(conn, paths, source_type):
    registered = {}
    for path in paths:
        # Hash the same bytes that will be processed.
        content = path.read_bytes()
        file_id = register_file(conn, path, source_type, content)
        registered.setdefault(file_id, (path, content))
    return registered


def locked_files(conn, file_ids):
    # Consistent lock order lets concurrent invocations overlap safely.
    return conn.execute(
        """
        SELECT supplementary_file_id, ingestion_status, clean_output_row_count
        FROM public.supplementary_source_files
        WHERE supplementary_file_id = ANY(%s::bigint[])
        ORDER BY supplementary_file_id FOR UPDATE
        """, (list(file_ids),),
    )


def stage_files(conn, paths, source_type, read_rows, claim_batches=False):
    registered = register_files(conn, paths, source_type)
    handoff = []
    with conn.transaction():
        for file_id, status, clean_count in locked_files(conn, registered):
            path, content = registered[file_id]
            if status == "completed" and clean_count is not None:
                continue
            if status != "completed":
                rows = [raw_row(file_id, number, values, error)
                        for number, values, error in read_rows(content)]
                if not rows:
                    raise ValueError(f"{path.name}: no data rows in source file")
                copy_raw_rows(conn, source_type, rows)
                conn.execute(
                    """
                    UPDATE public.supplementary_source_files
                    SET ingestion_status = 'completed', imported_row_count = %s,
                        ingestion_started_at = COALESCE(ingestion_started_at, clock_timestamp()),
                        ingestion_finished_at = clock_timestamp(), ingestion_error = NULL,
                        archive_path = %s
                    WHERE supplementary_file_id = %s
                    """, (len(rows), str(path), file_id),
                )
            item = {"FullPath": str(path), "FileName": path.name,
                    "supplementary_file_id": file_id}
            if claim_batches:
                batch_id = conn.execute(
                    "SELECT public.claim_supplementary_batch(%s::bigint)", (file_id,),
                ).fetchone()[0]
                if batch_id is None:
                    continue
                item["batch_id"] = batch_id
            handoff.append(item)
    return handoff


def run(source_type, filename_pattern, read_rows):
    default_landing = LANDING_ROOT / source_type
    parser = argparse.ArgumentParser(description=f"Load supplementary {source_type} files")
    parser.add_argument("files", nargs="*", type=Path,
                        help="explicit files to import instead of scanning the landing folder")
    parser.add_argument("--landing", type=Path,
                        help=f"folder to scan (default: {default_landing})")
    parser.add_argument("--report-json", action="store_true",
                        help="report staged files as JSON")
    parser.add_argument("--stage-raw", action="store_true",
                        help="write raw JSONB only and return supplementary file IDs as JSON")
    parser.add_argument("--claim-batches", action="store_true",
                        help="with --stage-raw, claim cleaning batches and return their IDs")
    args = parser.parse_args()
    if args.files and args.landing is not None:
        parser.error("Choose explicit files or --landing, not both.")
    if args.claim_batches and not args.stage_raw:
        parser.error("--claim-batches requires --stage-raw.")

    landing = args.landing or default_landing
    paths = args.files or sorted(
        path for path in landing.glob("*")
        if filename_pattern.fullmatch(path.name) and path.is_file()
    )
    if not paths:
        if args.report_json or args.stage_raw:
            print("[]")
        else:
            print(f"No {source_type} files found in {landing}")
        return

    dsn = os.environ.get("PG_DSN")
    if not dsn:
        parser.exit(1, "Set PG_DSN before running ingestion.\n")
    with psycopg.connect(dsn, autocommit=True) as conn:
        try:
            paths = [path.resolve() for path in paths]
            for path in paths:
                if not filename_pattern.fullmatch(path.name):
                    raise ValueError(f"Unexpected {source_type} filename: {path.name}")
            handoff = stage_files(conn, paths, source_type, read_rows,
                                  claim_batches=args.claim_batches)
        except (OSError, RuntimeError, ValueError) as exc:
            parser.exit(1, f"{exc}\n")

    if args.report_json or args.stage_raw:
        print(json.dumps(handoff), flush=True)
    else:
        print(f"{len(handoff)} {source_type} file(s) ready for Alteryx cleaning.")
