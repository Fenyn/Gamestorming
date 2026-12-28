"""Builds the zip for a tester: python tools/release/tester_build.py export|zip|all

export  Writes a release export of the "Windows Tester" preset to OUT, with the pf2e rules data the game
        reads beside the exe (ORC licence entries only), a README.txt and the licence texts. The export log goes to OUT_ROOT/export.log.
        It first writes the preset's exclude filter from STORY_SPRITES and FREEPLAY_FOLDERS in
        addons/tester_export, so Godot never opens the Freeplay art. The plugin skips the same files as a check.
zip     Packs OUT into OUT_ROOT/Ungilded_v<version>.zip and lists what is in it. An older zip of the same version goes to OUT_ROOT/older.
all     Does both.

The version is application/config/version in project.godot. The title screen, the reports and the exe show it too.

The feedback address comes from a file outside the repo (addons/tester_export) and is never printed."""
import collections, datetime, json, pathlib, re, shutil, subprocess, sys, zipfile

PROJECT = pathlib.Path(__file__).resolve().parents[2]
GODOT = r"G:\Godot\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe"
PACKS = pathlib.Path(r"F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e")
# What PackLoader and FeatLookup read.
PACK_FOLDERS = ["conditions", "equipment", "feats", "class-features", "pathfinder-monster-core", "pathfinder-bestiary"]
CREATURE_FOLDERS = ["pathfinder-monster-core", "pathfinder-bestiary"]
OUT_ROOT = pathlib.Path(r"G:\ug_tester_build")
OUT = OUT_ROOT / "Ungilded"
PRESET = "Windows Tester"
PRESETS = PROJECT / "export_presets.cfg"
PLUGIN = PROJECT / "addons/tester_export/tester_export_plugin.gd"
EQUIPMENT_IMPORTER = PACKS.parents[3] / "Pf2e.Core/Import/EquipmentImporter.cs"
DOTNET = pathlib.Path(r"C:\Program Files\dotnet")
# The Pathfinder rules notice (legal/ORC_REVIEW.md). It goes beside the exe once the file exists.
PATHFINDER_NOTICE = PROJECT / "legal/PATHFINDER_NOTICE.txt"
# Other notices that must travel with the build.
NOTICES = [
    ("Pixeloid Sans font, by GGBotNet", PROJECT / "assets/fonts/pixeloid/License.txt"),
    ("Effect shaders, by Excifroge", PROJECT / "assets/shaders/vfx/LICENSE.txt"),
    ("FluidR3 GM, the instruments in battle_start and boss_start", PROJECT / "assets/audio/FluidR3_LICENSE.txt"),
    ("Godot Engine 4.6.2", pathlib.Path(__file__).with_name("godot_licenses.txt")),
    (".NET runtime", DOTNET / "LICENSE.txt"),
    (".NET runtime, third-party parts", DOTNET / "ThirdPartyNotices.txt"),
]
CREDITS = "The emote bubbles and some village art are by LimeZu, limezu.itch.io.\n"
README = """Ungilded, test build

1. Unzip the whole folder. The game needs the files beside Ungilded.exe.
2. Open Ungilded.exe. Windows may say it does not know the program. Choose "More info", then "Run anyway".

Press F1 at any time in the game to send feedback. It sends your note, a picture of the game, your place in it,
the game log and basic PC details (Windows version, processor, graphics card, window size).

Saves are in %APPDATA%\\Godot\\app_userdata\\Ungilded.
"""


def freeplay_patterns():
    """Exclude patterns for every folder the plugin would skip, read from the plugin's own lists."""
    source = PLUGIN.read_text(encoding="utf8")
    sprites = re.search(r"^const STORY_SPRITES[^=]*= \{(.*?)^\}", source, re.M | re.S)
    folders = re.search(r"^const FREEPLAY_FOLDERS[^=]*= \[(.*?)^\]", source, re.M | re.S)
    if not sprites or not folders:
        sys.exit(f"STORY_SPRITES or FREEPLAY_FOLDERS not found in {PLUGIN}")
    patterns = [f"{folder}*" for folder in re.findall(r'"res://([^"]+/)"', folders[1])]
    roots = re.findall(r'"res://([^"]+/)":\s*\[(.*?)\]', sprites[1], re.S)
    if not patterns or not roots:
        sys.exit(f"STORY_SPRITES or FREEPLAY_FOLDERS is empty in {PLUGIN}")
    for root, names in roots:
        kept = set(re.findall(r'"([^"]+)"', names))
        present = {d.name for d in (PROJECT / root).iterdir() if d.is_dir()}
        if missing := kept - present:
            sys.exit(f"The tester_export plugin keeps folders that are not in {root}: {', '.join(sorted(missing))}")
        patterns += [f"{root}{name}/*" for name in sorted(present - kept)]
    if bad := [p for p in patterns if re.search(r'[,"?\\]', p)]:
        sys.exit(f"These folder names cannot go in an export filter: {bad}")
    return patterns


def write_filter():
    """Put the Freeplay patterns after the tester preset's own ones. Other presets stay as they are."""
    text = PRESETS.read_bytes().decode("utf8")
    parts = re.split(r"(?m)^(?=\[preset\.\d+\]\s*$)", text)
    mine = [i for i, part in enumerate(parts) if re.search(rf'^name="{PRESET}"', part, re.M)]
    if len(mine) != 1:
        sys.exit(f'{PRESETS} has {len(mine)} presets named "{PRESET}"')
    line = re.search(r'^exclude_filter="([^"]*)"', parts[mine[0]], re.M)
    if not line:
        sys.exit(f'No exclude_filter in the "{PRESET}" preset')
    generated = freeplay_patterns()
    prefixes = tuple(sorted({p.rsplit("/", 2)[0] + "/" for p in generated if p.startswith("assets/sprites/")}))
    own = [p for p in (q.strip() for q in line[1].split(",")) if p and p not in generated and not p.startswith(prefixes)]
    parts[mine[0]] = parts[mine[0]].replace(line[0], f'exclude_filter="{", ".join(own + generated)}"')
    if (new := "".join(parts)) != text:
        PRESETS.write_bytes(new.encode("utf8"))
    print(f"exclude filter: {len(own)} own patterns, {len(generated)} for Freeplay art")


def unused_equipment():
    """Names of the equipment files that Core's importer reads and drops. The kept types come from its source."""
    kinds = re.search(r'if \(((?:dto\.Type != "\w+"(?: && )?)+)\)', EQUIPMENT_IMPORTER.read_text(encoding="utf-8-sig"))
    if not kinds:
        sys.exit(f"The equipment type rule was not found in {EQUIPMENT_IMPORTER}")
    kept = set(re.findall(r'"(\w+)"', kinds[1]))
    # A file without a type goes along, so the game reports it as it does here.
    unused = {p.name for p in (PACKS / "equipment").glob("*.json")
              if (kind := json.loads(p.read_text(encoding="utf-8-sig")).get("type")) and kind not in kept}
    print(f"equipment: {len(unused)} files left out, types kept: {', '.join(sorted(kept))}")
    return unused


def licence(entry):
    system = entry.get("system", {})
    return ((system.get("details") or {}).get("publication") or system.get("publication") or {}).get("license")


def closed_entries():
    """Files whose own entry is not under the ORC licence, by folder. scripts/data/OpenContent.cs skips the same ones at load."""
    closed = {}
    for folder in PACK_FOLDERS:
        closed[folder] = {p for p in (PACKS / folder).rglob("*.json")
                          if '"OGL"' in (text := p.read_text(encoding="utf-8-sig")) and licence(json.loads(text)) != "ORC"}
        print(f"{folder}: {len(closed[folder])} files not under the ORC licence left out")
    return closed


# Text that names the publisher's world. scripts/data/OpenContent.cs makes the creature changes at load.
OWN_WORDS = (
    (", such as Erastil's favored weapon,", ","),
    ("Darklands spider venom", "underground spider venom"),
    ("Developed by Alkenstar scouts who", "Developed by scouts who"),
)


def own_words(path):
    text = new = path.read_text(encoding="utf-8")
    for old, own in OWN_WORDS:
        new = new.replace(old, own)
    if new != text:
        path.write_text(new, encoding="utf-8")


def clean_creature(path):
    """Take the pack's description and every item of another licence out of a copied creature file."""
    creature = json.loads(path.read_text(encoding="utf-8-sig"))
    details = creature.get("system", {}).get("details")
    if details is None:
        return
    details["publicNotes"] = ""
    items = []
    for item in creature.get("items", []):
        if licence(item) == "OGL":
            same = PACKS / "equipment" / (item["name"].lower().replace(" ", "-").replace("'", "") + ".json")
            if not same.exists() or licence(swap := json.loads(same.read_text(encoding="utf-8-sig"))) != "ORC":
                continue
            item = swap | {"_id": item["_id"]}
        items.append(item)
    creature["items"] = items
    path.write_text(json.dumps(creature, ensure_ascii=False), encoding="utf-8")


def export():
    unused = unused_equipment()
    closed = closed_entries()
    write_filter()
    OUT.mkdir(parents=True, exist_ok=True)
    with open(OUT_ROOT / "export.log", "w", encoding="utf8") as log:
        code = subprocess.run([GODOT, "--headless", "--path", str(PROJECT), "--export-release", PRESET, str(OUT / "Ungilded.exe")],
                              stdout=log, stderr=subprocess.STDOUT, creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS).returncode
    print("export exit code", code)
    # An earlier export may hold files that no longer ship. The copy below writes the folder again.
    shutil.rmtree(OUT / "pf2e", ignore_errors=True)
    for folder in PACK_FOLDERS:
        shutil.copytree(PACKS / folder, OUT / "pf2e" / folder,
                        ignore=lambda d, names: [n for n in names if not (n.endswith(".json") or (pathlib.Path(d) / n).is_dir())
                                                 or pathlib.Path(d) / n in closed[folder] or (folder == "equipment" and n in unused)])
    for folder in CREATURE_FOLDERS:
        for path in (OUT / "pf2e" / folder).glob("*.json"):
            clean_creature(path)
    for folder in (*CREATURE_FOLDERS, "equipment"):
        for path in (OUT / "pf2e" / folder).glob("*.json"):
            own_words(path)
    (OUT / "README.txt").write_text(README, encoding="utf8", newline="\r\n")
    shutil.copy2(PROJECT / "assets/audio/FluidR3_LICENSE.txt", OUT)
    (OUT / PATHFINDER_NOTICE.name).unlink(missing_ok=True)
    if PATHFINDER_NOTICE.exists():
        shutil.copy2(PATHFINDER_NOTICE, OUT)
    print("Pathfinder notice:", "copied" if PATHFINDER_NOTICE.exists() else f"none at {PATHFINDER_NOTICE}")
    rule = "=" * 80
    parts = [CREDITS] + [f"{rule}\n{name}\n{rule}\n\n{path.read_text(encoding='utf-8-sig', errors='replace')}" for name, path in NOTICES]
    (OUT / "LICENSES.txt").write_text("\n\n".join(parts), encoding="utf8", newline="\r\n")
    return code


def pack():
    version = re.search(r'^config/version="(.+)"', (PROJECT / "project.godot").read_text(encoding="utf8"), re.M)[1]
    target = OUT_ROOT / f"Ungilded_v{version}.zip"
    if target.exists():
        (OUT_ROOT / "older").mkdir(exist_ok=True)
        made = datetime.datetime.fromtimestamp(target.stat().st_mtime)
        target.replace(OUT_ROOT / "older" / f"{target.stem}_{made:%Y-%m-%d_%H%M}.zip")
    files = [p for p in sorted(OUT.rglob("*")) if p.is_file()]
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for p in files:
            z.write(p, p.relative_to(OUT_ROOT).as_posix())
    groups = collections.Counter()
    sizes = collections.Counter()
    for p in files:
        rel = p.relative_to(OUT)
        key = str(rel) if len(rel.parts) == 1 else f"{'/'.join(rel.parts[:2])}/*{p.suffix}"
        groups[key] += 1
        sizes[key] += p.stat().st_size
    for key in groups:
        print(f"{groups[key]:6} files {sizes[key] / 1e6:8.1f} MB  {key}")
    print(target, f"{target.stat().st_size / 1e6:.0f} MB")


if __name__ == "__main__":
    step = sys.argv[1]
    if step in ("export", "all") and (code := export()):
        sys.exit(code)
    if step in ("zip", "all"):
        pack()
