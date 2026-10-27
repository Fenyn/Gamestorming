"""Inventory publication metadata in the PF2E packs loaded by Ungilded.

Usage: python tools/legal/audit_pack_licenses.py PACK_ROOT OUTPUT_JSON
The report contains counts and publication names, never rules text.
"""

import json
import sys
from collections import Counter
from pathlib import Path


PACKS = (
    "conditions",
    "spells",
    "equipment",
    "pathfinder-monster-core",
    "pathfinder-bestiary",
)


def inventory(pack_root: Path) -> dict:
    report = {"packs": {}, "publications": {}, "licenses": {}}
    publications = Counter()
    licenses = Counter()
    for pack in PACKS:
        folder = pack_root / pack
        if not folder.is_dir():
            report["packs"][pack] = {"error": "pack directory missing"}
            continue
        entry = {
            "files": 0,
            "records": 0,
            "licenses": Counter(),
            "missing_license": [],
            "missing_title": [],
            "invalid_json": [],
        }
        files = folder.rglob("*.json") if pack == "spells" else folder.glob("*.json")
        for path in sorted(files):
            entry["files"] += 1
            relative_name = path.relative_to(folder).as_posix()
            try:
                record = json.loads(path.read_text(encoding="utf-8-sig"))
            except (OSError, UnicodeError, json.JSONDecodeError):
                entry["invalid_json"].append(relative_name)
                continue
            if not isinstance(record, dict) or not isinstance(record.get("system"), dict):
                continue  # e.g. _folders.json, which the importer also skips
            entry["records"] += 1
            system = record["system"]
            publication = (
                (system.get("details") or {}).get("publication")
                if pack.startswith("pathfinder-")
                else system.get("publication")
            ) or {}
            license_name = (publication.get("license") or "").strip()
            title = (publication.get("title") or "").strip()
            if not license_name:
                entry["missing_license"].append(relative_name)
                license_name = "<missing>"
            if not title:
                entry["missing_title"].append(relative_name)
                title = "<missing>"
            entry["licenses"][license_name] += 1
            licenses[license_name] += 1
            publications[(license_name, title)] += 1
        entry["licenses"] = dict(sorted(entry["licenses"].items()))
        report["packs"][pack] = entry
    report["licenses"] = dict(sorted(licenses.items()))
    report["publications"] = [
        {"license": license_name, "title": title, "records": count}
        for (license_name, title), count in sorted(publications.items())
    ]
    return report


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    pack_root, output = map(Path, sys.argv[1:])
    if not pack_root.is_dir():
        print(f"Pack root does not exist: {pack_root}", file=sys.stderr)
        return 1
    report = inventory(pack_root)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {output}")
    print(f"Top-level publication licenses: {report['licenses']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
