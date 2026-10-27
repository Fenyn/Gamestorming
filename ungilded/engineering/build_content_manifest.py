"""Build engineering/content-manifest.json.

Usage: python -I build_content_manifest.py <content-query.json> <pack-root> <scripts-dir> <output.json>

<content-query.json> is the CONTENT-QUERY line that scenes/dev/content_load_spike.tscn prints
(without the CONTENT-QUERY prefix). It lists records that freeplay selects by query. This script
adds records that scripts name by string literal. A literal counts when it equals the slug of a loaded equipment record or the
file name of a feat or class feature. Dev scripts (scripts/dev) are not scanned.
"""
import json
import os
import re
import sys

PROLOGUE_DIRS = ("content/", "tutorial/", "story/")
FREEPLAY_DIRS = ("freeplay/",)
LITERAL = re.compile(r'"([a-z0-9][a-z0-9\-\']*)"')


def stems(path, recurse):
    found = {}
    for folder, _, files in os.walk(path):
        for name in files:
            if name.endswith(".json") and name != "_folders.json":
                found.setdefault(name[:-5], os.path.join(folder, name))
        if not recurse:
            break
    return found


def modes_of(sources):
    modes = set()
    for source in sources:
        if source.startswith(PROLOGUE_DIRS):
            modes.add("prologue")
        elif source.startswith(FREEPLAY_DIRS):
            modes.add("freeplay")
        elif source.startswith("query:Freeplay"):
            modes.add("freeplay")
        else:
            modes.add("shared")
    return sorted(modes)


def scan_literals(scripts_dir, equipment, feats):
    hits = {"equipment": {}, "feats": {}}
    for folder, dirs, files in os.walk(scripts_dir):
        rel_folder = os.path.relpath(folder, scripts_dir).replace(os.sep, "/")
        if rel_folder == "dev" or rel_folder.startswith("dev/"):
            continue
        for name in files:
            if not name.endswith(".cs"):
                continue
            relative = (rel_folder + "/" + name).lstrip("./")
            with open(os.path.join(folder, name), encoding="utf-8") as handle:
                text = handle.read()
            for match in LITERAL.finditer(text):
                literal = match.group(1)
                if literal in equipment:
                    hits["equipment"].setdefault(literal, set()).add(relative)
                if literal in feats:
                    hits["feats"].setdefault(literal, set()).add(relative)
    return hits


def entries(table):
    return [
        {"id": key, "modes": modes_of(sorted(sources)), "sources": sorted(sources)}
        for key, sources in sorted(table.items())
    ]


def main(query_path, pack_root, scripts_dir, output):
    with open(query_path, encoding="utf-8") as handle:
        query = json.load(handle)
    equipment_files = set(query["equipment_ids"])
    feat_files = stems(os.path.join(pack_root, "feats"), True)
    feat_files.update({k: v for k, v in stems(os.path.join(pack_root, "class-features"), True).items() if k not in feat_files})
    hits = scan_literals(scripts_dir, equipment_files, feat_files)

    equipment = {key: set(value) for key, value in hits["equipment"].items()}
    for slug in query["freeplay_weapons"]:
        equipment.setdefault(slug, set()).add("query:FreeplayEquipment.Blueprints")
    for slug in query["freeplay_armors"]:
        equipment.setdefault(slug, set()).add("query:FreeplayEquipment.ArmorBlueprints")
    conditions = {name: {"query:ConditionDatabase.Conditions"} for name in query["conditions"]}

    creatures = [
        {"pack": c["pack"], "slug": c["slug"], "name": c["name"], "modes": ["freeplay"]}
        for c in sorted(query["freeplay_creatures"], key=lambda c: (c["pack"], c["slug"]))
    ]

    loaded = query["loaded"]
    manifest = {
        "version": 1,
        "required": {
            "equipment": entries(equipment),
            "creatures": creatures,
            "conditions": entries(conditions),
        },
        "display": {"feats": entries(hits["feats"])},
        "counts": {
            "conditions": {"loaded": loaded["conditions"], "referenced": len(conditions)},
            "equipment": {"loaded": loaded["equipment"], "referenced": len(equipment)},
            "creatures": {"loaded": loaded["creatures"], "referenced": len(creatures)},
            "feats": {"indexed": loaded["feats_indexed"], "referenced": len(hits["feats"])},
        },
    }
    with open(output, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(manifest, handle, indent=1)
        handle.write("\n")
    print(json.dumps(manifest["counts"]))


if __name__ == "__main__":
    main(*sys.argv[1:5])
