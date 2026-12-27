#!/usr/bin/env python3
"""Builds a sheet to check the device type of tickets from a Zammad export.

The export from Zammad (xlsx) holds names and e-mail addresses, it and the sheet stay on the
computer and do not belong in the repo. The sheet leaves out the columns not needed for the check,
links every ticket by its number, splits the catalog key ORA.Restarters.anstiftung into its three
numbers with their names from katalog/kategorien.tsv and adds empty columns with drop-down lists for
the right ORA group, Restarters category and anstiftung category.

Zammad opens a ticket by its number under #ticket/zoom/number/<number>, see
quellen/zammad/app/assets/javascripts/app/controllers/ticket_zoom.coffee. The column Device type
holds the catalog key, or the name if the export shows names, both are understood.

Needs openpyxl, run it in a container, for example:
    podman run --rm -v "$PWD":/w:Z -w /w docker.io/library/python:3.13-slim \
      sh -c 'pip install -q openpyxl && python3 MANUEL/eval/categorizer/review_sheet.py export.xlsx pruefung.xlsx'

Usage:
    python3 MANUEL/eval/categorizer/review_sheet.py <export.xlsx> <sheet.xlsx> [base URL]
"""

import csv
import re
import sys
from pathlib import Path

from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "decision"))
from messages import sheet_rows  # noqa: E402

CATALOG = Path(__file__).resolve().parents[2] / "katalog" / "kategorien.tsv"
BASE_URL = "https://helpdesk.makerspace-gt.de"

# Columns of the export that the check does not need, names and contact data among them
DROP = {
    "State", "Priority", "Group", "Owner", "Customer", "Organization", "Create Channel", "Sender", "Tags",
    "Time Units Total", "Donations in euros", "Needs of the repair group", "Created At", "Updated At",
    "Closed At", "Last Closed At", "Close Escalation At", "Close In Min", "Close Diff In Min",
    "First Response At", "First Response Escalation At", "First Response In Min", "First Response Diff In Min",
    "Update Escalation At", "Update In Min", "Update Diff In Min", "Last Contact At", "Last Contact Agent At",
    "Last Contact Customer At", "Article Count", "Escalation At",
}
# Shown first, in this order, the rest of the kept columns follows
FRONT = ["#", "Title", "Problem as reported", "Brand", "Model or type"]
KEY = re.compile(r"^(\d+)\.(\d+)\.(\d+)(?:\.\d+)?$")
CHECK = ["ORA richtig", "Restarters richtig", "anstiftung richtig", "Anmerkung"]


def load_catalog():
    """Entries by key, and keys by lower-case name, so an export with names works as well."""
    with open(CATALOG, newline="", encoding="utf-8") as handle:
        rows = list(csv.DictReader(handle, delimiter="\t", quoting=csv.QUOTE_NONE))
    by_key = {row["key"]: row for row in rows if row["key"]}
    by_name = {}
    for row in rows:
        for name in (row["name_en"], row["name"]):
            if name:
                by_name.setdefault(name.strip().lower(), row["key"])
    return by_key, by_name


def resolve(value, by_key, by_name):
    """Catalog key of a cell of Device type, or None. Takes the last part of a path like A::B."""
    value = (value or "").strip()
    if not value:
        return None
    if KEY.match(value):
        return value
    for candidate in (value, value.split("::")[-1]):
        key = by_name.get(candidate.strip().lower())
        if key:
            return key
    return None


def lists(by_key):
    """The values for the drop-down lists, each as number and name."""
    ora, restarters, anstiftung = {}, {}, {}
    for key, row in by_key.items():
        match = KEY.match(key)
        if not match:
            continue
        o, r, a = (int(part) for part in match.groups())
        ora.setdefault(o, row["ora_group"])
        restarters.setdefault(r, row["restarters_category"])
        anstiftung.setdefault(a, row["name"])
    return [[f"{n} {name}" for n, name in sorted(values.items())] for values in (ora, restarters, anstiftung)]


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    source, target = sys.argv[1], sys.argv[2]
    base = (sys.argv[3] if len(sys.argv) > 3 else BASE_URL).rstrip("/")
    by_key, by_name = load_catalog()
    head, rows = sheet_rows(source)
    index = {name: i for i, name in enumerate(head)}
    if "#" not in index or "Device type" not in index:
        sys.exit("Spalten # und Device type fehlen im Export")
    rest = [name for name in head if name not in DROP and name not in FRONT and name != "Device type"]
    columns = (["Link"] + [name for name in FRONT if name in index] + ["Device type", "Schlüssel", "ORA", "Restarters",
               "anstiftung"] + CHECK + rest)

    book = Workbook()
    sheet = book.active
    sheet.title = "Prüfung"
    sheet.append(columns)
    for cell in sheet[1]:
        cell.font = Font(bold=True)
    unknown = 0
    for row in rows:
        cell = lambda name: row[index[name]] if index.get(name, len(row)) < len(row) else ""  # noqa: E731
        number = cell("#").lstrip("#").strip()
        if not number:
            continue
        key = resolve(cell("Device type"), by_key, by_name)
        entry = by_key.get(key or "")
        parts = KEY.match(key).groups() if key and KEY.match(key) else ("", "", "")
        if cell("Device type") and not entry:
            unknown += 1
        line = ([f"{base}/#ticket/zoom/number/{number}"] + [cell(name) for name in FRONT if name in index]
                + [entry["name"] if entry else cell("Device type"), key or ""]
                + ([f"{parts[0]} {entry['ora_group']}", f"{parts[1]} {entry['restarters_category']}",
                    f"{parts[2]} {entry['name']}"] if entry else ["", "", ""])
                + ["" for _ in CHECK] + [cell(name) for name in rest])
        sheet.append(line)
        link = sheet.cell(row=sheet.max_row, column=1)
        link.hyperlink, link.value, link.font = link.value, f"#{number}", Font(color="0563C1", underline="single")

    # Drop-down lists from a hidden sheet, free text stays allowed for cases outside the catalog
    hidden = book.create_sheet("Listen")
    hidden.sheet_state = "hidden"
    for column, values in enumerate(lists(by_key), start=1):
        for row_number, value in enumerate(values, start=1):
            hidden.cell(row=row_number, column=column, value=value)
        letter = get_column_letter(column)
        validation = DataValidation(type="list", formula1=f"=Listen!${letter}$1:${letter}${len(values)}",
                                    allow_blank=True, showErrorMessage=False)
        sheet.add_data_validation(validation)
        target_letter = get_column_letter(columns.index(CHECK[column - 1]) + 1)
        validation.add(f"{target_letter}2:{target_letter}{max(sheet.max_row, 2)}")

    fill = PatternFill("solid", fgColor="FFF2CC")
    for name in CHECK:
        letter = get_column_letter(columns.index(name) + 1)
        for row_number in range(1, sheet.max_row + 1):
            sheet[f"{letter}{row_number}"].fill = fill
    widths = {"Link": 11, "Title": 40, "Problem as reported": 50, "Device type": 28, "ORA": 26, "Restarters": 30,
              "anstiftung": 30, "ORA richtig": 26, "Restarters richtig": 30, "anstiftung richtig": 30, "Anmerkung": 30}
    for position, name in enumerate(columns, start=1):
        sheet.column_dimensions[get_column_letter(position)].width = widths.get(name, 16)
    sheet.freeze_panes = "C2"
    sheet.auto_filter.ref = sheet.dimensions
    book.save(target)
    print(f"{sheet.max_row - 1} Tickets nach {target}, Device type nicht im Katalog: {unknown}")


if __name__ == "__main__":
    main()
