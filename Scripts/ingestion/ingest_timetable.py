"""Import the ITK timetable workbook (Sheet1)."""

from io import BytesIO
import re

from openpyxl import load_workbook

from supplementary import map_rows, run


FILENAME_PATTERN = re.compile(r"itk_orarend_([0-9]{2})([0-9]{2})_([12])felev(?:_test)?\.xlsx", re.I)
HEADERS = (
    "Nap",
    "Időpont",
    "Hét napja",
    "Tárgykod",
    "Tárgynév",
    "KurzusKód",
    "Kurzus típus",
    "Oktató",
    "Oktató neptunkódja",
    "Terem",
    "Órarend",
    "Órarend kódja",
    "Naptari hét sorszáma",
    "Órahossz",
    "Terem férőhley",
)


def read_rows(content):
    workbook = load_workbook(BytesIO(content), read_only=True, data_only=True)
    try:
        if "Sheet1" not in workbook:
            raise ValueError("Expected a worksheet named Sheet1")
        rows = workbook["Sheet1"].values
        yield from map_rows(next(rows, ()), rows, HEADERS, first_row=2)
    finally:
        workbook.close()


if __name__ == "__main__":
    run("timetable", FILENAME_PATTERN, read_rows)
