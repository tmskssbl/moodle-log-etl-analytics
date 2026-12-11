"""Import anonymized Moodle participant CSV exports."""

import re

from supplementary import csv_rows, run


FILENAME_PATTERN = re.compile(r"courseid_([0-9]+)_participants(?:_hash(?:ed)?)?(?:_test)?\.csv", re.I)
HEADERS = ("username_ref", "Neptun ID", "Groups")


if __name__ == "__main__":
    run("participants", FILENAME_PATTERN,
        lambda content: csv_rows(content, ",", HEADERS))
