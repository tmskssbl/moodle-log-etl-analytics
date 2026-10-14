from __future__ import annotations

import csv
import re
from datetime import datetime
from pathlib import Path


TARGET_FORMAT = "%d/%m/%y, %H:%M:%S"

HUNGARIAN_MONTHS = {
    "január": 1,
    "február": 2,
    "március": 3,
    "április": 4,
    "május": 5,
    "június": 6,
    "július": 7,
    "augusztus": 8,
    "szeptember": 9,
    "október": 10,
    "november": 11,
    "december": 12,
}

HUNGARIAN_DATE_PATTERN = re.compile(
    r"""
    ^
    (?P<year>\d{4})\.\s*
    (?P<month>[^\d\s]+)\s+
    (?P<day>\d{1,2})\.,\s*
    (?P<hour>\d{1,2}):
    (?P<minute>\d{2}):
    (?P<second>\d{2})
    $
    """,
    re.VERBOSE | re.IGNORECASE,
)


def normalize_event_time(value: str) -> str:
    """
    Return the timestamp in DD/MM/YY, HH:MM:SS format.

    Supported input formats:
        19/01/26, 20:07:02
        2026. július 8., 21:41:37
    """
    value = value.strip()

    if not value:
        raise ValueError("Empty event time")

    # Already in the required format.
    try:
        parsed = datetime.strptime(value, TARGET_FORMAT)
        return parsed.strftime(TARGET_FORMAT)
    except ValueError:
        pass

    # Hungarian localized format.
    match = HUNGARIAN_DATE_PATTERN.fullmatch(value)

    if not match:
        raise ValueError(
            f"Unsupported event time format: {value!r}"
        )

    month_name = match.group("month").lower()
    month_number = HUNGARIAN_MONTHS.get(month_name)

    if month_number is None:
        raise ValueError(
            f"Unsupported Hungarian month: {month_name!r}"
        )

    parsed = datetime(
        year=int(match.group("year")),
        month=month_number,
        day=int(match.group("day")),
        hour=int(match.group("hour")),
        minute=int(match.group("minute")),
        second=int(match.group("second")),
    )

    return parsed.strftime(TARGET_FORMAT)


def normalize_csv_dates(
    input_path: str | Path,
    output_path: str | Path | None = None,
    time_column: str = "Time",
) -> dict[str, int]:
    input_path = Path(input_path)

    if output_path is None:
        output_path = input_path.with_name(
            f"{input_path.stem}_dates_fixed{input_path.suffix}"
        )
    else:
        output_path = Path(output_path)

    statistics = {
        "rows_processed": 0,
        "dates_already_valid": 0,
        "dates_converted": 0,
    }

    with input_path.open(
        "r",
        encoding="utf-8-sig",
        newline="",
    ) as infile, output_path.open(
        "w",
        encoding="utf-8",
        newline="",
    ) as outfile:

        reader = csv.DictReader(infile)

        if reader.fieldnames is None:
            raise ValueError("The CSV file has no header.")

        if time_column not in reader.fieldnames:
            raise ValueError(
                f"Column {time_column!r} was not found. "
                f"Available columns: {reader.fieldnames}"
            )

        writer = csv.DictWriter(
            outfile,
            fieldnames=reader.fieldnames,
            quoting=csv.QUOTE_MINIMAL,
        )
        writer.writeheader()

        for row_number, row in enumerate(reader, start=2):
            original_value = row[time_column]
            normalized_value = normalize_event_time(original_value)

            statistics["rows_processed"] += 1

            if normalized_value == original_value.strip():
                statistics["dates_already_valid"] += 1
            else:
                statistics["dates_converted"] += 1

            row[time_column] = normalized_value
            writer.writerow(row)

    print(f"Created: {output_path}")

    return statistics


if __name__ == "__main__":
    stats = normalize_csv_dates(
        input_path="logs_25261_samplebrokenlines_fixed.csv",
        time_column="Time",
    )

    print(stats)