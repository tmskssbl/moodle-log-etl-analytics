"""Split a pg_dump schema snapshot into editable setup files (no SQL rewriting)."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
snapshot = (ROOT / "snapshots" / "schema.sql").read_text(encoding="utf-8")
pattern = r"(?m)^--\n-- Name: .*?; Type: ([^;]+); Schema: .*?\n--\n"
matches = list(re.finditer(pattern, snapshot))
if not matches:
    raise SystemExit("No pg_dump object headers found")
destinations = {
    "TABLE": "tables.sql", "SEQUENCE": "tables.sql",
    "SEQUENCE OWNED BY": "tables.sql", "DEFAULT": "tables.sql",
    "FUNCTION": "functions.sql", "PROCEDURE": "procedures.sql",
    "CONSTRAINT": "constraints.sql", "FK CONSTRAINT": "constraints.sql", "TRIGGER": "constraints.sql",
    "VIEW": "views.sql", "MATERIALIZED VIEW": "views.sql",
    "INDEX": "indexes.sql",
}
unknown = {m[1] for m in matches} - destinations.keys()
if unknown:
    raise SystemExit(f"Unsupported object types: {sorted(unknown)}")
footer = snapshot.index("--\n-- PostgreSQL database dump complete", matches[-1].end())
groups = {name: [] for name in dict.fromkeys(destinations.values())}
for i, match in enumerate(matches):
    end = matches[i + 1].start() if i + 1 < len(matches) else footer
    groups[destinations[match[1]]].append(snapshot[match.start():end])
for filename, blocks in groups.items():
    (ROOT / filename).write_text("".join(blocks), encoding="utf-8", newline="\n")
session = snapshot[:matches[0].start()]
session = re.sub(r"(?m)^\\restrict .*\n", "", session)
(ROOT / "session.sql").write_text(session, encoding="utf-8", newline="\n")
print(f"Preserved {len(matches)} object blocks across {len(groups)} SQL files.")
