"""Writes the rules data a build ships: python tools/release/pack_data.py <out folder>

Only entries under the ORC licence go in, only the ones the game can reach, only the fields its importers read, and
with our own names (Pf2e.Core/Import/OwnNames.cs) in place of the publisher's. File names stay, because they are ids."""
import json, pathlib, re, shutil, sys

PROJECT = pathlib.Path(__file__).resolve().parents[2]
CORE = pathlib.Path(r"F:\dev\Pf2e.Core")
PACKS = CORE / "Data/pf2e-source/packs/pf2e"
RULES = CORE / "Pf2e.Core"
# Entries of books that are newer than the source, in the same folders. They replace the source's own.
NEWER = PROJECT / "rules_data/impossible-magic"
CREATURE_FOLDERS = ["pathfinder-monster-core", "pathfinder-bestiary"]
FEAT_FOLDERS = ["feats", "class-features"]
# A rank 7 summon calls a creature of level 9. The party stops at level 10, which is rank 5.
SUMMON_LEVEL = 9
MANIFEST = json.loads((PROJECT / "engineering/content-manifest.json").read_text(encoding="utf8"))["required"]
# Sentences that name the publisher's world. scripts/data/OpenContent.cs makes the same changes at load.
OWN_TEXT = (
    (", such as Erastil's favored weapon,", ","),
    ("Darklands spider venom", "underground spider venom"),
    (" for this ability by Paizo.", " for this ability."),
)


def read(path):
    return path.read_text(encoding="utf-8-sig")


def table(name):
    """A table of OwnNames.cs as (pack, own) pairs."""
    source = read(RULES / "Import/OwnNames.cs")
    block = re.search(rf"\[\] {name} =\s*\{{(.*?)^        \}};", source, re.M | re.S)
    if not block:
        sys.exit(f"OwnNames.cs has no table {name}")
    return re.findall(r'\("([^"]+)", "([^"]+)"\)', block[1])


def title(text):
    return re.sub(r"[A-Za-z]+", lambda m: m[0].capitalize(), text)


CREATURES = dict(table("Creatures"))
ITEMS = dict(table("Items"))
WORDS = {form(pack): form(own) for pack, own in table("Words") for form in (str, title)}
OWN = {own: pack for pack, own in WORDS.items()}


def matching(words):
    return re.compile(r"(?:\b|(?<=\bnon))(?:" + "|".join(map(re.escape, sorted(words, key=len, reverse=True))) + ")")


PACK_WORDS, OWN_FORMS = matching(WORDS), matching(OWN)


def shown(text):
    return PACK_WORDS.sub(lambda m: WORDS[m[0]], text)


def restored(text):
    return OWN_FORMS.sub(lambda m: OWN[m[0]], text)


def licence(entry):
    system = entry.get("system", {})
    return ((system.get("details") or {}).get("publication") or system.get("publication") or {}).get("license")


def importer_types():
    source = read(RULES / "Import/EquipmentImporter.cs")
    kinds = re.search(r'if \(((?:dto\.Type != "\w+"(?: && )?)+)\)', source)
    if not kinds:
        sys.exit("The equipment type rule was not found in EquipmentImporter.cs")
    return set(re.findall(r'"(\w+)"', kinds[1]))


def write(path, entry):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(entry, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def equipment(out):
    """The basic weapons and armors Freeplay offers, and what the content manifest asks for."""
    kinds, wanted, count = importer_types(), {e["id"] for e in MANIFEST["equipment"]}, 0
    for path in sorted((PACKS / "equipment").glob("*.json")):
        entry = json.loads(read(path))
        system = entry.get("system", {})
        if entry.get("type") not in kinds or licence(entry) != "ORC":
            continue
        traits = system["traits"]
        basic = traits.get("rarity") == "common" and "magical" not in traits["value"] \
            and not any((system.get("runes") or {}).values()) and not (system.get("material") or {}).get("type") \
            and (entry["type"] != "weapon" or not system["level"]["value"])
        if not basic and path.stem not in wanted:
            continue
        entry["name"] = ITEMS.get(entry["name"], entry["name"])
        entry["img"] = ""
        traits["value"] = [shown(trait) for trait in traits["value"]]
        system["description"] = {"value": ""}
        write(out / "equipment" / path.name, entry)
        count += 1
    print(f"equipment: {count} files")


def creature_slugs():
    """Creatures with art, the content manifest's, and the ones a summon spell can call."""
    art = set(re.findall(r'\["([a-z0-9-]+)"\] = Root', read(PROJECT / "scripts/data/EnemySpriteMap.cs")))
    rows = re.findall(r'"([a-z0-9-]+)", "pathfinder-[^"]+", "[^"]+", (-?\d+), true', read(RULES / "Spellcasting/Summoning/SummonCreatureTable.g.cs"))
    if len(art) < 200 or len(rows) < 200:
        sys.exit(f"Too few creatures read from the sources: {len(art)} with art, {len(rows)} to summon")
    return art | {c["slug"] for c in MANIFEST["creatures"]} | {slug for slug, level in rows if int(level) <= SUMMON_LEVEL}


def creature(path):
    """The shipped text of a creature file, or None when its own entry is not under the ORC licence."""
    entry = json.loads(read(path))
    if licence(entry) != "ORC":
        return None
    details = entry["system"]["details"]
    for note in ("publicNotes", "privateNotes", "blurb"):
        details[note] = ""
    entry["img"] = ""
    entry.pop("prototypeToken", None)
    items = []
    for item in entry.get("items", []):
        if licence(item) == "OGL":
            same = PACKS / "equipment" / (item["name"].lower().replace(" ", "-").replace("'", "") + ".json")
            if not same.exists() or licence(swap := json.loads(read(same))) != "ORC":
                continue
            item = swap | {"_id": item["_id"]}
        item["img"] = ""
        item.pop("_stats", None)
        item["name"] = ITEMS.get(item["name"], item["name"])
        if item["type"] in ("weapon", "armor", "shield", "equipment", "consumable", "backpack", "spell", "lore", "treasure", "kit"):
            item["system"]["description"] = {"value": ""}
        items.append(item)
    entry["items"] = items
    name = entry.pop("name")
    text = json.dumps(entry, ensure_ascii=False, separators=(",", ":"))
    for old, own in OWN_TEXT:
        text = text.replace(old, own)
    if restored(own := shown(text)) != text:
        sys.exit(f"{path.name}: an own name in OwnNames.cs is a word of the pack's own text")
    head = json.dumps({"ownNames": True, "name": CREATURES.get(name, name)}, ensure_ascii=False, separators=(",", ":"))
    return head[:-1] + "," + own[1:]


def creatures(out):
    slugs, count = creature_slugs(), 0
    for folder in CREATURE_FOLDERS:
        for path in sorted((PACKS / folder).glob("*.json")):
            if path.stem in slugs and (text := creature(path)):
                (out / folder).mkdir(parents=True, exist_ok=True)
                (out / folder / path.name).write_text(text, encoding="utf-8")
                count += 1
    print(f"creatures: {count} files")


def feats(out):
    """The feats and class features that the code names, with the fields of their cards."""
    literals = set()
    for root in (PROJECT / "scripts", RULES):
        for path in root.rglob("*.cs"):
            if not {"bin", "obj", "dev", "Closed"} & set(path.relative_to(root).parts):
                literals.update(re.findall(r'"([a-z0-9][a-z0-9_-]*)"', read(path)))
    named, count = {text.replace("_", "-") for text in literals}, 0
    for folder in FEAT_FOLDERS:
        for path in [*sorted((PACKS / folder).rglob("*.json")), *sorted((NEWER / folder).rglob("*.json"))]:
            if path.stem not in named and NEWER not in path.parents or licence(entry := json.loads(read(path))) != "ORC":
                continue
            system = entry["system"]
            kept = {key: system[key] for key in ("actionType", "actions", "level", "traits", "frequency", "publication") if key in system}
            kept["traits"] = kept["traits"] | {"value": [shown(trait) for trait in kept["traits"]["value"]]}
            write(out / folder / path.name, {"system": kept})
            count += 1
    print(f"feats and class features: {count} files")


def conditions(out):
    count = 0
    for path in sorted((PACKS / "conditions").glob("*.json")):
        if licence(entry := json.loads(read(path))) == "ORC":
            write(out / "conditions" / path.name, entry)
            count += 1
    print(f"conditions: {count} files")


def build(out):
    shutil.rmtree(out, ignore_errors=True)
    for step in (conditions, equipment, creatures, feats):
        step(out)


if __name__ == "__main__":
    build(pathlib.Path(sys.argv[1]))
