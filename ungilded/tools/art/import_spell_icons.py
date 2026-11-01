"""Import reviewed Raven artwork for each executable Ungilded spell."""

import argparse
import json
import shutil
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
DATA = Path(__file__).resolve().parent
DEFAULT_SOURCE = Path(r"F:\UnityNVME\Art\Sprites\Raven Megapack\Icons Premium\Separated Files\64x64")
FALLBACK = 2977


def read_assignments():
    inventory = json.loads((DATA / "spell_icon_inventory.json").read_text(encoding="utf-8"))
    assignments = {}
    for filename in ("spell_icons_a_m.json", "spell_icons_n_z.json"):
        batch = json.loads((DATA / filename).read_text(encoding="utf-8"))
        duplicate = assignments.keys() & batch.keys()
        if duplicate:
            raise ValueError(f"Duplicate spell assignments: {sorted(duplicate)}")
        assignments.update(batch)
    expected = {entry["id"] for entry in inventory["spells"]}
    for spell, choice in assignments.items():
        if choice["icon"] == FALLBACK or not choice["reason"].strip():
            raise ValueError(f"Spell needs a reviewed icon and reason: {spell}")
    if expected != assignments.keys():
        raise ValueError(f"Missing: {sorted(expected - assignments.keys())}; extra: {sorted(assignments.keys() - expected)}")
    aliases = {}
    for entry in inventory["spells"]:
        canonical = entry["id"]
        for alias in [canonical, *entry["aliases"]]:
            number = assignments[canonical]["icon"]
            if alias in aliases and aliases[alias] != number:
                raise ValueError(f"Conflicting icon for {alias}")
            aliases[alias] = number
    return assignments, aliases


def import_icons(source: Path, check: bool = False):
    assignments, aliases = read_assignments()
    numbers = sorted({FALLBACK, *aliases.values()})
    for number in numbers:
        if not (source / f"c{number}.png").is_file():
            raise FileNotFoundError(source / f"c{number}.png")
    output = PROJECT / "assets/icons/spells"
    lines = [
        f'[gd_resource type="Resource" script_class="SpellIconCatalog" load_steps={len(numbers) + 2} format=3]',
        '', '[ext_resource type="Script" path="res://scripts/ui/SpellIconCatalog.cs" id="1"]',
    ]
    lines.extend(f'[ext_resource type="Texture2D" path="res://assets/icons/spells/raven_{n}.png" id="c{n}"]' for n in numbers)
    lines.extend(['', '[resource]', 'script = ExtResource("1")', 'Icons = Dictionary[String, Texture2D]({'])
    lines.append(',\n'.join(f'"{alias}": ExtResource("c{number}")' for alias, number in sorted(aliases.items())))
    lines.extend(['})', f'Fallback = ExtResource("c{FALLBACK}")', ''])
    resource = '\n'.join(lines)
    destination = PROJECT / "assets/ui/spell_icons.tres"
    if check:
        if destination.read_text(encoding="utf-8") != resource:
            raise ValueError("spell_icons.tres differs from reviewed assignments; rerun importer")
        for number in numbers:
            if (output / f"raven_{number}.png").read_bytes() != (source / f"c{number}.png").read_bytes():
                raise ValueError(f"Imported artwork differs: c{number}")
    else:
        output.mkdir(parents=True, exist_ok=True)
        for number in numbers:
            shutil.copyfile(source / f"c{number}.png", output / f"raven_{number}.png")
        destination.write_text(resource, encoding="utf-8", newline="\n")
        notes = [
            '# Spell icon sources', '',
            'Artwork is copied unchanged from the local Raven Megapack, Icons Premium / Separated Files / 64x64.', '',
            'Rebuild with `python tools/art/import_spell_icons.py`. Use `--source` to select the pack directory and `--check` to verify the imported files.', '',
            'The assignments and visual reasons are in `tools/art/spell_icons_a_m.json` and `spell_icons_n_z.json`. `spell_icon_inventory.json` records executable spell IDs and aliases. The runtime `spell_icon_spike` checks these against the current spell catalogs.', '',
            'Heightened casts and alternate action costs share their spell icon. Related effects can share artwork. Unknown IDs use the magic-seal fallback.', '',
            'Each `raven_N.png` is the pack file `cN.png`. The table records each spell and source.', '',
            '| Spell ID | Source |', '| --- | --- |',
        ]
        notes.extend(f'| `{spell}` | `c{assignment["icon"]}.png` |' for spell, assignment in sorted(assignments.items()))
        (output / 'README.md').write_text('\n'.join(notes) + '\n', encoding='utf-8', newline='\n')
    print(f'{"Verified" if check else "Imported"} {len(assignments)} spell assignments, {len(aliases)} IDs, {len(numbers)} textures')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=DEFAULT_SOURCE)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    import_icons(args.source, args.check)
