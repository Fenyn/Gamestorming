"""One rebuild round: build in Blender, install in a scratch copy of the game, screenshot in the
game's own light, and put the shots on a sheet beside the painting. About 45 seconds.

    python prop_round.py <work>/prop.json

prop.json, with paths relative to its own folder:
    {"name": "bellows", "build": "build_bellows.py", "mats": "mats", "painting": "concept/pick.png",
     "project": "G:/Godot/Gamestorming/vessel", "scene": "res://scenes/main.tscn", "at": "6,0,5",
     "fov": 28, "views": "hero:42:24:1.95:0.35,close:50:20:1.0:0.5",
     "set": ["brass.metal=0.4"], "raw_sheet": "raw/raw_sheet.png",
     "current": "res://scenes/machines/bellows.tscn"}

The build script must write to <work>/build. A view is name:yaw:pitch:distance:height. Leave out
"scene" for a plain lit floor. "current" is the version already in the game, shot from the first view. The game project itself is only read; the copy is <work>/scratch.
"""

import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image, ImageOps

HERE = Path(__file__).resolve().parent
BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.0\blender.exe"
GODOT = r"G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe"
LOCKS = [Path(f"G:/ug_heavy_{i}.lock") for i in range(1, 5)]
LOW = subprocess.BELOW_NORMAL_PRIORITY_CLASS


def take_slot():
    """Four heavy jobs at most run on this PC at once, shared between all threads."""
    while True:
        for lock in LOCKS:
            text = lock.read_text().strip() if lock.exists() else ""
            if text in ("", "free") or time.time() - lock.stat().st_mtime > 900:
                lock.write_text("prop_round")
                return lock
        print("all four heavy slots are taken, waiting", flush=True)
        time.sleep(20)


def run(cmd, keep, limit=170):
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=limit, creationflags=LOW)
    lines = (p.stdout + "\n" + p.stderr).splitlines()
    for x in lines:
        if any(k in x for k in keep):
            print(" ", x.strip())
    return p.returncode, lines


def main():
    cfg_path = Path(sys.argv[1]).resolve()
    work, c = cfg_path.parent, json.loads(cfg_path.read_text(encoding="utf8"))
    name, shots, scratch = c["name"], work / "shots", work / "scratch"
    glb = work / "build" / f"{name}.glb"
    if not (Path(c["project"]) / "project.godot").exists():
        sys.exit(f"{c['project']} is not a Godot project")
    slot = take_slot()
    try:
        glb.unlink(missing_ok=True)
        run([BLENDER, "-b", "--factory-startup", "--python", str(work / c["build"])], ("AUDIT", "FAIL", "Error", "line ", "missing"))
        if not glb.exists():
            sys.exit("the build made no GLB; the lines above say why")
        if not scratch.exists():
            shutil.copytree(c["project"], scratch, ignore=shutil.ignore_patterns(".godot", ".bug-inbox"))
        r = subprocess.run([sys.executable, str(HERE / "install_prop.py"), str(glb), "--mats", str(work / c["mats"]),
                            "--project", str(scratch)] + [x for s in c.get("set", []) for x in ("--set", s)])
        if r.returncode:
            sys.exit(1)
        run([GODOT, "--headless", "--path", str(scratch), "--import"], ("ERROR",))
        shutil.rmtree(shots, ignore_errors=True)
        shots.mkdir()
        base = [GODOT, "--path", str(scratch), "--position", "-4000,-4000", "-s", str(HERE / "godot" / "prop_shot.gd"), "--",
                f"--out={shots.as_posix()}", f"--at={c.get('at', '0,0,0')}"]
        base += [f"--{k}={c[k]}" for k in ("scene", "fov", "turn", "hide") if k in c]
        views = c.get("views", "hero:35:25:1.6:0.35,close:50:20:0.75:0.45,back:215:25:1.6:0.35")
        if c.get("current"):
            first = "a_current:" + views.split(",")[0].partition(":")[2]
            run(base + [f"--prop={c['current']}", f"--views={first}"], ("cannot",))
        run(base + [f"--prop=res://assets/props/{name}/{name}.glb", f"--views={views}"], ("PROP", "WARNING", "ERROR", "cannot"))
    finally:
        slot.write_text("free")

    tiles = [work / c["painting"]] + sorted(shots.glob("*.png"), key=lambda p: p.stat().st_mtime)
    if len(tiles) == 1:
        sys.exit("Godot saved no screenshots")
    size, cols = 620, min(3, len(tiles))
    rows = -(-len(tiles) // cols)
    raw = Image.open(work / c["raw_sheet"]).convert("RGB") if c.get("raw_sheet") else None
    extra = round(raw.height * cols * size / raw.width) if raw else 0
    sheet = Image.new("RGB", (cols * size, rows * size + extra), "white")
    for i, t in enumerate(tiles):
        sheet.paste(ImageOps.fit(Image.open(t).convert("RGB"), (size, size)), (i % cols * size, i // cols * size))
    if raw:
        sheet.paste(raw.resize((cols * size, extra)), (0, rows * size))
    sheet.save(work / "sheet.png")
    print("sheet", work / "sheet.png")


if __name__ == "__main__":
    main()
