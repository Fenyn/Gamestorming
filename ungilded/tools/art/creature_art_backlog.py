"""Regenerate the internal creature art list from Ungilded's loaded pack catalog."""

from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import json
import os
from pathlib import Path
import re
import subprocess


PROJECT = Path(__file__).resolve().parents[2]
OUTPUT = PROJECT / "design" / "creature-art-backlog"
DEFAULT_GODOT = (
    r"G:\Godot\Godot_v4.6.2-stable_mono_win64"
    r"\Godot_v4.6.2-stable_mono_win64_console.exe"
)
PACK_ABBREVIATIONS = {
    "pathfinder-monster-core": "MC",
    "pathfinder-bestiary": "B",
}
SIZE_NAMES = {
    "tiny": "Tiny",
    "sm": "Small",
    "med": "Medium",
    "lg": "Large",
    "huge": "Huge",
    "grg": "Gargantuan",
}
# These rows resolve to art drawn for another creature or to a general species base.
REUSED_ART = {
    "rat-swarm": "rat_v2 is a rat variant, not swarm art",
    "wererat": "rat_v3 is a rat variant, not wererat art",
    "goblin-commando": "shares the goblin warrior base",
    "goblin-war-chanter": "shares the goblin warrior base",
    "kobold-scout": "shares the kobold warrior base",
}


def normalize(name: str) -> str:
    """Match CreatureSlug.Normalize for unadjusted imported display names."""
    slug = re.sub(r"-+", "-", "".join(c if c.isalnum() else "-" for c in name.lower())).strip("-")
    if slug.startswith("elite-"):
        return slug[6:]
    if slug.startswith("weak-"):
        return slug[5:]
    return slug


def pack_scope() -> tuple[Path, list[str]]:
    project = (PROJECT / "project.godot").read_text(encoding="utf-8-sig")
    setting = re.search(r'^pf2e_pack_path="([^"]+)"', project, re.MULTILINE)
    if not setting:
        raise RuntimeError("project.godot has no ungilded/pf2e_pack_path value")
    pack_root = Path(setting.group(1))
    loader = (PROJECT / "scripts" / "data" / "PackLoader.cs").read_text(encoding="utf-8-sig")
    block = re.search(r"CreaturePacks\s*=\s*\{([^}]+)\}", loader, re.DOTALL)
    if not block:
        raise RuntimeError("Could not read PackLoader.CreaturePacks")
    packs = re.findall(r'"([^"]+)"', block.group(1))
    if not packs:
        raise RuntimeError("PackLoader.CreaturePacks is empty")
    missing = [pack for pack in packs if not (pack_root / pack).is_dir()]
    if missing:
        raise RuntimeError(f"Configured creature pack folders are missing: {missing}")
    return pack_root, packs


def sprite_map() -> dict[str, str]:
    source = (PROJECT / "scripts" / "data" / "EnemySpriteMap.cs").read_text(encoding="utf-8-sig")
    block = re.search(r"BySlug\s*=\s*new\(\)\s*\{(.*?)\n\s*\};", source, re.DOTALL)
    if not block:
        raise RuntimeError("Could not read EnemySpriteMap.BySlug")
    pairs = re.findall(r'\["([^"]+)"\]\s*=\s*Root\s*\+\s*"([^"]+)"', block.group(1))
    mapping = dict(pairs)
    if len(mapping) != len(pairs):
        raise RuntimeError("EnemySpriteMap has duplicate slug keys")
    return mapping


def loaded_query(godot: Path) -> dict:
    command = [
        str(godot), "--headless", "--path", str(PROJECT),
        "res://scenes/dev/content_load_spike.tscn",
    ]
    run = subprocess.run(command, capture_output=True, text=True, encoding="utf-8",
                         errors="replace", check=False)
    lines = run.stdout.splitlines() + run.stderr.splitlines()
    query_lines = [line.removeprefix("CONTENT-QUERY ") for line in lines
                   if line.startswith("CONTENT-QUERY ")]
    if run.returncode or "SPIKE RESULT: PASS" not in lines or len(query_lines) != 1:
        tail = "\n".join(lines[-20:])
        raise RuntimeError(f"content_load_spike failed (exit {run.returncode}):\n{tail}")
    return json.loads(query_lines[0])


def spellcasting_imported(items: list[dict]) -> bool:
    entries = {item.get("_id") for item in items
               if item.get("type") == "spellcastingEntry" and item.get("_id")}
    return any(item.get("type") == "spell"
               and ((item.get("system") or {}).get("location") or {}).get("value") in entries
               for item in items)


def freeplay_reasons(doc: dict, name_slug: str) -> list[str]:
    system = doc.get("system", {})
    items = doc.get("items", [])
    attributes = system.get("attributes", {})
    size = system.get("traits", {}).get("size", {}).get("value")
    reasons = []
    if not any(item.get("type") == "melee" for item in items):
        reasons.append("no imported strike")
    if (attributes.get("hp", {}).get("max") or 0) <= 0:
        reasons.append("HP is zero")
    if (attributes.get("speed", {}).get("value") or 0) <= 0:
        reasons.append("land speed is zero")
    if size in {"huge", "grg"}:
        reasons.append("size exceeds Large")
    if name_slug != "mitflit" and spellcasting_imported(items):
        reasons.append("imported spellcasting")
    return reasons


def resource_problem(folder: str) -> str | None:
    art = PROJECT / "assets" / "sprites" / "enemies" / folder
    definition = art / "sprite.tres"
    if not definition.is_file():
        return "sprite.tres missing"
    sources = [definition]
    read = set()
    while sources:
        source = sources.pop()
        if source in read:
            continue
        read.add(source)
        text = source.read_text(encoding="utf-8-sig")
        for resource in re.findall(r'path="(res://assets/sprites/enemies/[^"]+)"', text):
            path = PROJECT / resource.removeprefix("res://")
            if not path.is_file():
                return f"{resource} missing"
            if path.suffix == ".tres":
                sources.append(path)
    return None


def design_path(name_slug: str, file_slug: str) -> str:
    for slug in (name_slug, file_slug):
        path = PROJECT / "design" / slug
        if path.is_dir():
            return path.relative_to(PROJECT).as_posix()
    if name_slug == "skeletal-champion":
        return "design/skeleton-guard"
    return ""


def catalog(pack_root: Path, packs: list[str], mapping: dict[str, str],
            query: dict) -> list[dict]:
    eligible = {(row["pack"], row["slug"]) for row in query["freeplay_creatures"]}
    rows = []
    pack_counts = Counter()
    for pack in packs:
        for file in sorted((pack_root / pack).glob("*.json")):
            doc = json.loads(file.read_text(encoding="utf-8-sig"))
            if doc.get("type") != "npc" or not doc.get("name"):
                raise RuntimeError(f"Unexpected creature data in {file}")
            system = doc.get("system", {})
            name = doc["name"]
            slug = normalize(name)
            level = system.get("details", {}).get("level", {}).get("value")
            if not isinstance(level, int):
                raise RuntimeError(f"No integer level in {file}")
            size_raw = system.get("traits", {}).get("size", {}).get("value")
            size = SIZE_NAMES.get(size_raw, "Medium")
            folder = mapping.get(slug, "")
            problem = resource_problem(folder) if folder else None
            status = ("placeholder" if not folder else
                      "mapped_resource_missing" if problem else
                      "reused" if slug in REUSED_ART else "dedicated")
            reasons = freeplay_reasons(doc, slug)
            actual_eligible = (pack, file.stem) in eligible
            if actual_eligible != (len(reasons) == 0):
                raise RuntimeError(
                    f"Freeplay reason mismatch for {pack}/{file.stem}: "
                    f"importer eligible={actual_eligible}, inferred reasons={reasons}"
                )
            rows.append({
                "name": name,
                "name_slug": slug,
                "level": level,
                "size": size,
                "pack": pack,
                "file_slug": file.stem,
                "art_status": status,
                "sprite_folder": folder,
                "resource_problem": problem or "",
                "reuse_note": REUSED_ART.get(slug, ""),
                "design_path": design_path(slug, file.stem),
                "freeplay_eligible": actual_eligible,
                "freeplay_exclusion_reasons": reasons,
            })
            pack_counts[pack] += 1
    loaded = query["loaded"]
    if len(rows) != loaded["creatures"]:
        raise RuntimeError(f"Raw files {len(rows)} != PackLoader imports {loaded['creatures']}")
    for pack, field in (
        ("pathfinder-monster-core", "creatures_monster_core"),
        ("pathfinder-bestiary", "creatures_bestiary"),
    ):
        if pack in packs and pack_counts[pack] != loaded[field]:
            raise RuntimeError(f"{pack}: raw files {pack_counts[pack]} != imported {loaded[field]}")
    if len(eligible) != len(query["freeplay_creatures"]):
        raise RuntimeError("Freeplay query has duplicate pack/file origins")
    rows.sort(key=lambda row: (row["level"], row["name_slug"], row["pack"], row["file_slug"]))
    return rows


def markdown(rows: list[dict], packs: list[str]) -> str:
    names: dict[str, list[dict]] = defaultdict(list)
    for row in rows:
        names[row["name_slug"]].append(row)
    groups = sorted(names.values(), key=lambda group:
                    (min(row["level"] for row in group), group[0]["name_slug"]))
    missing = [group for group in groups
               if group[0]["art_status"] in {"placeholder", "mapped_resource_missing"}]
    reused = [group for group in groups if group[0]["art_status"] == "reused"]
    dedicated = [group for group in groups if group[0]["art_status"] == "dedicated"]
    eligible_missing = [group for group in missing if any(row["freeplay_eligible"] for row in group)]
    lowest_eligible_level = min((min(row["level"] for row in group) for group in eligible_missing),
                                default=None)
    lowest_eligible_names = [group[0]["name"] for group in eligible_missing
                             if min(row["level"] for row in group) == lowest_eligible_level]
    by_level: dict[int, list[list[dict]]] = defaultdict(list)
    for group in missing:
        by_level[min(row["level"] for row in group)].append(group)

    out = [
        "# Creature art backlog",
        "",
        "Internal working list. Regenerate with "
        "`python tools/art/creature_art_backlog.py --godot <Godot .NET console executable>` "
        "from the Ungilded directory.",
        "",
        f"Scope: {len(rows)} imported records in {len(packs)} creature packs, "
        f"{len(groups)} names after display-name normalization. "
        f"{len(missing)} names use a missing-art placeholder or have a broken mapped resource; "
        f"{len(reused)} names use another creature's art; {len(dedicated)} names have a dedicated sprite.",
        "",
        f"{len(eligible_missing)} missing-art names are eligible for the current freeplay pool. "
        + (f"Lowest eligible level {lowest_eligible_level}: {', '.join(lowest_eligible_names)}."
           if lowest_eligible_names else "No missing-art names currently qualify for freeplay."),
        "",
        "The main list includes every imported name without a working sprite mapping. "
        f"{sum(len(group) > 1 for group in groups)} names occur in both packs; "
        "each appears once here with both source files. "
        "`catalog.json` keeps one row per imported pack file. "
        "Freeplay eligibility follows the current strike, HP, land-speed, size, and spellcasting filter. "
        "The art list includes creatures excluded from freeplay.",
        "",
        "MC = pathfinder-monster-core; B = pathfinder-bestiary. "
        "A source marked with a different level has that level in its own pack.",
        "",
        "## Missing sprite mappings",
        "",
    ]
    for level in sorted(by_level):
        out += [f"### Level {level}", "", "| Creature | Source file | Size | Freeplay |",
                "| --- | --- | --- | --- |"]
        for group in by_level[level]:
            first = group[0]
            sources = ", ".join(
                f"{PACK_ABBREVIATIONS.get(row['pack'], row['pack'])}/{row['file_slug']}"
                + (f" (level {row['level']})" if row["level"] != level else "")
                for row in group
            )
            sizes = ", ".join(sorted({row["size"] for row in group}))
            freeplay = "yes" if any(row["freeplay_eligible"] for row in group) else (
                "; ".join(sorted({reason for row in group
                                  for reason in row["freeplay_exclusion_reasons"]}))
            )
            if first["art_status"] == "mapped_resource_missing":
                freeplay += f"; resource: {first['resource_problem']}"
            out.append(f"| {first['name']} | {sources} | {sizes} | {freeplay} |")
        out.append("")

    out += ["## Shared sprite followups", "",
            "These names render with a mapped sprite, but it was drawn for another creature or role.",
            "",
            "| Level | Creature | Source file | Current sprite | Note |",
            "| ---: | --- | --- | --- | --- |"]
    for group in reused:
        first = group[0]
        sources = ", ".join(f"{PACK_ABBREVIATIONS.get(row['pack'], row['pack'])}/{row['file_slug']}"
                            for row in group)
        out.append(f"| {min(row['level'] for row in group)} | {first['name']} | {sources} "
                   f"| {first['sprite_folder']} | {first['reuse_note']} |")
    out += ["", "The prologue-only sewer rat aliases and Sewer Tyrant are outside these two imported packs. "
            "At this audit, all approved creature design folders had runtime mappings.",
            ""]
    return "\n".join(out)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path,
                        default=Path(os.environ.get("UNGILDED_GODOT", DEFAULT_GODOT)))
    args = parser.parse_args()
    pack_root, packs = pack_scope()
    mapping = sprite_map()
    query = loaded_query(args.godot)
    rows = catalog(pack_root, packs, mapping, query)
    counts = Counter(row["art_status"] for row in rows)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    payload = {
        "scope": {
            "pack_root": pack_root.as_posix(),
            "packs": packs,
            "imported_records": len(rows),
            "unique_names": len({row["name_slug"] for row in rows}),
            "status_record_counts": dict(sorted(counts.items())),
            "freeplay_eligible_records": sum(row["freeplay_eligible"] for row in rows),
        },
        "creatures": rows,
    }
    (OUTPUT / "catalog.json").write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n",
                                         encoding="utf-8", newline="\n")
    (OUTPUT / "README.md").write_text(markdown(rows, packs), encoding="utf-8", newline="\n")
    print(f"{len(rows)} imported records, {payload['scope']['unique_names']} names; "
          f"status records: {dict(sorted(counts.items()))}")
    print(f"Wrote {OUTPUT / 'catalog.json'} and {OUTPUT / 'README.md'}")


if __name__ == "__main__":
    main()
