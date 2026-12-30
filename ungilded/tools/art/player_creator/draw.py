"""Draw the player's own hero again: python tools/art/player_creator/draw.py OUT [--jobs 6] [--pack-only]
OUT/cells gets the drawings of each script, OUT/game the finished files in the folders of the game. The game's own files stay as they are."""
import argparse
import os
import shutil
import subprocess
import sys
import types
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent


def run(script, name, env):
    done = subprocess.run([sys.executable, "-B", str(HERE / script), name], env=env, capture_output=True, text=True)
    print(f"{script} {name}: {'ok' if done.returncode == 0 else done.stderr}", flush=True)
    return done.returncode == 0


def draw(out, jobs):
    from places import ARMORS, OUTFITS
    env = {**os.environ, "PLAYER_CREATOR_OUT": str(out), "FARM_JOBS": str(jobs)}
    env.pop("OUTFIT", None)
    # farm5.py starts its own processes
    good = [run("farm5.py", o, env) for o in OUTFITS]
    work = [("arms8.py", a) for a in ARMORS] + [("arms5.py", o) for o in OUTFITS] + [("body5.py", n) for n in OUTFITS + ARMORS] + [("fight5.py", o) for o in OUTFITS]
    with ThreadPoolExecutor(jobs) as pool:
        good += pool.map(lambda w: run(*w, env), work)
    if not all(good):
        sys.exit("a drawing failed")


def packer(name):
    """A module of tools/art/own_hero that finds the slots of armor in this folder."""
    path = HERE.parent / "own_hero" / f"{name}.py"
    module = types.ModuleType(name)
    module.__file__ = str(path)
    sys.modules[name] = module
    exec(compile(path.read_text(encoding="utf-8").replace("design/player-creator/parts", "tools/art/player_creator"), str(path), "exec"), module.__dict__)
    return module


def pack(out):
    from places import ROOT
    game = out / "game"
    for folder in ("assets/sprites/heroes/own", "assets/fx/thrown", "scenes/fx"):
        (game / folder).mkdir(parents=True, exist_ok=True)
    shutil.copyfile(ROOT / "scenes/fx/thrown_arrow.tscn", game / "scenes/fx/thrown_arrow.tscn")
    # weapon_table.py only wrote the first weapons.json, the game's file is edited by hand
    shutil.copyfile(ROOT / "assets/sprites/heroes/own/weapons.json", game / "assets/sprites/heroes/own/weapons.json")
    shutil.copyfile(HERE / "armor_slots.json", out / "armor_slots.json")
    parts = packer("export_parts")
    parts.PARTS, parts.OUT = out, game / "assets/sprites/heroes/own"
    armor, weapons = packer("armor_table"), packer("weapon_table")
    armor.ROOT = weapons.ROOT = game
    parts.main()
    armor.main()
    packer("export_arms").main()
    (game / "scenes/fx/thrown_arrow.tscn").unlink()


def main():
    ask = argparse.ArgumentParser(description=__doc__)
    ask.add_argument("out", type=Path)
    ask.add_argument("--jobs", type=int, default=6)
    ask.add_argument("--pack-only", action="store_true", help="use the drawings that are already in OUT/cells")
    a = ask.parse_args()
    out = a.out.resolve()
    os.environ["PLAYER_CREATOR_OUT"] = str(out)
    if not a.pack_only:
        draw(out, a.jobs)
    pack(out)


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    main()
