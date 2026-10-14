from __future__ import annotations

import csv
import re
from io import StringIO
from pathlib import Path

EXPECTED_COLUMNS = 10
TIME_RE = re.compile(r"\d{1,2}:\d{2}:\d{2}")


def parse_record(text: str, *, strict: bool = True) -> list[str]:
    """Parse one complete logical CSV record."""
    return next(
        csv.reader(
            StringIO(text),
            delimiter=",",
            quotechar='"',
            strict=strict,
        )
    )


def normalize_record_start(line: str) -> tuple[str, bool]:
    """
    Repair the observed missing opening quote on the first field.

    Example:
        Molecular Pathology (...)","24/09/25, 17:05:16",...
    becomes:
        "Molecular Pathology (...)","24/09/25, 17:05:16",...
    """
    line = line.rstrip("\r\n")

    if line and not line.startswith('"') and re.match(r'^.*?\)"\s*,', line):
        return '"' + line, True

    return line, False


def is_logical_record_start(line: str) -> bool:
    """
    Identify a new Moodle log record by its second field (Time).

    This is more reliable than counting quotes because a malformed row can
    contain an unmatched quote and otherwise absorb every following row.
    """
    normalized, _ = normalize_record_start(line)

    try:
        fields = parse_record(normalized, strict=False)
    except (csv.Error, StopIteration):
        return False

    return len(fields) >= 2 and bool(TIME_RE.search(fields[1]))


def extract_first_column(line: str) -> str:
    normalized, _ = normalize_record_start(line)
    fields = parse_record(normalized, strict=False)

    if not fields:
        raise ValueError("Empty CSV line")

    return fields[0]


def csv_quote_field(value: str) -> str:
    """
    Return one field in explicitly quoted CSV form.

    Example:
        Course name
    becomes:
        "Course name"
    """
    output = StringIO()

    writer = csv.writer(
        output,
        delimiter=",",
        quotechar='"',
        quoting=csv.QUOTE_ALL,
        lineterminator="",
    )
    writer.writerow([value])

    return output.getvalue()


def remove_repeated_first_column(
    continuation_line: str,
    first_column_value: str,
) -> tuple[str, bool, bool]:
    """
    Remove the repeated course name from a continuation line.

    Handles:

        "Course name",            continuation
        Course name",             continuation
        Course name,              continuation

    Returns:
        repaired continuation
        whether the repeated first column was removed
        whether a missing opening quote was detected
    """
    line = continuation_line.rstrip("\r\n").lstrip()

    quoted_field = csv_quote_field(first_column_value)

    quoted_prefix = quoted_field + ","

    # Remove the first quote from:
    #     "Course name",
    # producing:
    #     Course name",
    missing_opening_quote_prefix = quoted_field[1:] + ","

    unquoted_prefix = first_column_value + ","

    # Correctly quoted repeated course name.
    if line.startswith(quoted_prefix):
        return (
            line[len(quoted_prefix):].lstrip(),
            True,
            False,
        )

    # Repeated course name whose opening quote is missing.
    if line.startswith(missing_opening_quote_prefix):
        return (
            line[len(missing_opening_quote_prefix):].lstrip(),
            True,
            True,
        )

    # Fully unquoted repeated course name.
    if line.startswith(unquoted_prefix):
        return (
            line[len(unquoted_prefix):].lstrip(),
            True,
            False,
        )

    return line, False, False


def assemble_record(
    physical_lines: list[str],
    start_line_number: int,
) -> tuple[list[str], int, int]:
    """Assemble, repair and validate one logical record."""
    first_line, opening_quote_fixed = normalize_record_start(
        physical_lines[0]
    )
    first_column = extract_first_column(first_line)

    repaired_parts = [first_line]
    repeated_columns_removed = 0
    missing_opening_quotes_fixed = int(opening_quote_fixed)

    for continuation_line in physical_lines[1:]:
        (
            continuation,
            repeated_removed,
            continuation_quote_fixed,
        ) = remove_repeated_first_column(
            continuation_line,
            first_column,
        )

        repaired_parts.append(continuation)

        repeated_columns_removed += int(repeated_removed)
        missing_opening_quotes_fixed += int(
            continuation_quote_fixed
        )

    record_text = " ".join(repaired_parts)

    try:
        fields = parse_record(record_text, strict=True)
    except csv.Error as exc:
        raise ValueError(
            f"Malformed CSV record beginning at physical line "
            f"{start_line_number}: {exc}\n"
            f"Record: {record_text}"
        ) from exc

    if len(fields) != EXPECTED_COLUMNS:
        raise ValueError(
            f"Record beginning at physical line "
            f"{start_line_number} contains {len(fields)} fields; "
            f"expected {EXPECTED_COLUMNS}.\n"
            f"Record: {record_text}"
        )

    return (
        fields,
        missing_opening_quotes_fixed,
        repeated_columns_removed,
    )

def repair_csv(
    input_path: str | Path,
    output_path: str | Path | None = None,
    expected_columns: int = EXPECTED_COLUMNS,
) -> dict[str, int]:
    input_path = Path(input_path)

    if output_path is None:
        output_path = input_path.with_name(
            f"{input_path.stem}_fixed{input_path.suffix}"
        )
    else:
        output_path = Path(output_path)

    statistics = {
        "logical_records_written": 0,
        "fragmented_records_repaired": 0,
        "missing_opening_quotes_fixed": 0,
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

        header_line = infile.readline()

        if not header_line:
            raise ValueError("The input CSV file is empty.")

        header = parse_record(header_line, strict=True)

        if len(header) != expected_columns:
            raise ValueError(
                f"Header contains {len(header)} columns; "
                f"expected {expected_columns}."
            )

        writer = csv.writer(
            outfile,
            quoting=csv.QUOTE_MINIMAL,
        )
        writer.writerow(header)

        current_lines: list[str] = []
        current_start_line: int | None = None

        def flush_current() -> None:
            nonlocal current_lines, current_start_line

            if not current_lines or current_start_line is None:
                return

            fields, quote_fixes, repeated_removed = assemble_record(
                current_lines,
                current_start_line,
            )
            writer.writerow(fields)

            statistics["logical_records_written"] += 1
            statistics["missing_opening_quotes_fixed"] += quote_fixes

            if len(current_lines) > 1:
                statistics["fragmented_records_repaired"] += 1

            current_lines = []
            current_start_line = None

        for physical_line_number, physical_line in enumerate(infile, start=2):
            line = physical_line.rstrip("\r\n")

            if is_logical_record_start(line):
                flush_current()
                current_lines = [line]
                current_start_line = physical_line_number
            else:
                if not current_lines:
                    raise ValueError(
                        f"Orphan continuation at physical line "
                        f"{physical_line_number}: {line}"
                    )
                current_lines.append(line)

        flush_current()

    # Final independent validation of the generated CSV.
    with output_path.open("r", encoding="utf-8", newline="") as check_file:
        for output_line_number, row in enumerate(csv.reader(check_file), start=1):
            if len(row) != expected_columns:
                raise ValueError(
                    f"Output validation failed at logical row "
                    f"{output_line_number}: {len(row)} columns."
                )

    return statistics


if __name__ == "__main__":
    result = repair_csv(
        input_path="logs_25261_samplebrokenlines.csv",
        expected_columns=10,
    )

    for key, value in result.items():
        print(f"{key}: {value}")