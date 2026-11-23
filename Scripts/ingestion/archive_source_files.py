import argparse
import hashlib
import os
import shutil
from datetime import date
from pathlib import Path

import psycopg

# File registry, file ID, batch link, source type.
REGISTRIES = (
    ("raw_source_files", "source_file_id", "batch_source_files", "'logs'"),
    ("supplementary_source_files", "supplementary_file_id", "batch_supplementary_files", "f.source_type"),
)


def matches(path, expected_hash):
    digest = hashlib.sha256()
    with path.open("rb") as file:
        before = os.fstat(file.fileno())
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    after = path.stat()
    return (digest.hexdigest() == expected_hash and os.path.samestat(before, after)
            and before.st_mtime_ns == after.st_mtime_ns)


def move_file(source, target, expected_hash, dry_run):
    existing = target.exists()
    if existing or dry_run:
        if not matches(target if existing else source, expected_hash):
            raise ValueError(f"Checksum mismatch for {target.name}")
    else:
        target.parent.mkdir(parents=True, exist_ok=True)
        part = target.parent.with_suffix(".partial")
        part.unlink(missing_ok=True)
        try:
            shutil.copyfile(source, part)
            if not matches(part, expected_hash):
                raise ValueError(f"Checksum mismatch for {source.name}")
            if os.name == "nt":
                part.rename(target)
            else:
                os.link(part, target)
        finally:
            part.unlink(missing_ok=True)
    # A later delivery can reuse the same filename.
    if not dry_run and source != target and source.is_file() and matches(source, expected_hash):
        source.unlink()


def archive_pending(conn, landing, archive, dry_run=False):
    landing, archive = Path(landing).resolve(), Path(archive).resolve()
    for table, key, links, kind in REGISTRIES:
        ids = conn.execute(f"SELECT {key} FROM public.{table} WHERE archived_at IS NULL ORDER BY {key}").fetchall()
        for (file_id,) in ids:
            with conn.transaction():
                row = conn.execute(f"""SELECT {kind}, f.original_filename, f.archive_path, f.sha256
                    FROM public.{table} f WHERE f.{key} = %s AND f.archived_at IS NULL FOR UPDATE
                """, (file_id,)).fetchone()
                if row is None:
                    continue
                state = conn.execute(f"""SELECT b.status, b.current_step FROM public.{links} l
                    JOIN public.batches b USING (batch_id) WHERE l.{key} = %s
                    ORDER BY b.batch_id DESC LIMIT 1 FOR SHARE OF b
                """, (file_id,)).fetchone()
                if state != ("completed", "completed"):
                    continue
                source_type, filename, registered_path, checksum = row
                source = landing / registered_path
                stamp = date.today().strftime("%y%m%d")
                folder = stamp + "_" + str(file_id)
                target = archive / source_type / folder / filename
                source_ok = source == target or source.resolve().is_relative_to(landing)
                if Path(filename).name != filename or not source_ok or not target.resolve().is_relative_to(archive):
                    raise ValueError(f"Unexpected registered path for {filename}")
                move_file(source, target, checksum, dry_run)
                if not dry_run:
                    conn.execute(f"UPDATE public.{table} SET archive_path=%s, archived_at=clock_timestamp() WHERE {key}=%s",
                                 (str(target), file_id))
            print(f"{'Would archive' if dry_run else 'Archived'} {filename} -> {target}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dsn", default=os.getenv("PG_DSN", ""))
    parser.add_argument("--landing", type=Path, default=Path(__file__).resolve().parent / "../../Datasources/Landing")
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    landing = args.landing.resolve()
    with psycopg.connect(args.dsn, autocommit=True) as connection:
        archive_pending(connection, landing, args.archive or landing.parent / "Archive", args.dry_run)
