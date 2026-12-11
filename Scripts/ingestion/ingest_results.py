"""Import anonymized Neptun result CSV exports."""

import re

from supplementary import csv_rows, run


VALUE = "Bejegyzés értéke"
TYPE = "Bejegyzés típusa"
HISTORY = "Korábbi eredmény"
FILENAME_PATTERN = re.compile(r"(.+)_([0-9]{2})([0-9]{2})([12])_eredmenyek(?:_hash(?:ed)?)?(?:_test)?\.csv", re.I)
HEADERS = ("username_ref", "Neptunkód", VALUE, TYPE, HISTORY)


if __name__ == "__main__":
    run("results", FILENAME_PATTERN,
        lambda content: csv_rows(content, ";", HEADERS))
