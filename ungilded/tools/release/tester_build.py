"""Builds the zip for a tester: python tools/release/tester_build.py export|zip|all

export  Writes a release export of the "Windows Tester" preset to OUT, with the pf2e rules data the game
        reads beside the exe (pack_data.py), a README.txt and the licence texts. The export log goes to OUT_ROOT/export.log.
        It first writes the preset's exclude filter from STORY_SPRITES and FREEPLAY_FOLDERS in
        addons/tester_export, so Godot never opens the Freeplay art. The plugin skips the same files as a check.
zip     Packs OUT into OUT_ROOT/Ungilded_v<version>.zip and lists what is in it. An older zip of the same version goes to OUT_ROOT/older.
all     Does both.

The version is application/config/version in project.godot. The title screen, the reports and the exe show it too.
The export stops when tools/ci/check_versions.py finds versions that do not match. The export plugin puts the commits into the build,
and the reports show them.

The feedback address comes from a file outside the repo (addons/tester_export) and is never printed."""
import collections, datetime, pathlib, re, shutil, subprocess, sys, zipfile

import pack_data

PROJECT = pathlib.Path(__file__).resolve().parents[2]
GODOT = r"G:\Godot\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe"
OUT_ROOT = pathlib.Path(r"G:\ug_tester_build")
OUT = OUT_ROOT / "Ungilded"
PRESET = "Windows Tester"
PRESETS = PROJECT / "export_presets.cfg"
PLUGIN = PROJECT / "addons/tester_export/tester_export_plugin.gd"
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


def export():
    if subprocess.run([sys.executable, str(PROJECT / "tools/ci/check_versions.py"), "--versions"]).returncode:
        sys.exit("The versions do not match. No build was made.")
    write_filter()
    OUT.mkdir(parents=True, exist_ok=True)
    with open(OUT_ROOT / "export.log", "w", encoding="utf8") as log:
        code = subprocess.run([GODOT, "--headless", "--path", str(PROJECT), "--export-release", PRESET, str(OUT / "Ungilded.exe")],
                              stdout=log, stderr=subprocess.STDOUT, creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS).returncode
    print("export exit code", code)
    pack_data.build(OUT / "pf2e")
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
