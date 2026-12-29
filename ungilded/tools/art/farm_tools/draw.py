"""Draws Aldric's farm tool and fishing pictures, the rod tips, the hand points and the six hanging fish into assets.

python tools/art/farm_tools/draw.py            writes what changed, with its normal maps
python tools/art/farm_tools/draw.py --check    writes nothing and names what differs from the installed files
"""
import json
import subprocess
import sys
from multiprocessing import Pool
from pathlib import Path

sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

import clips

PROJECT = Path(__file__).resolve().parents[3]
HERO = PROJECT / "assets/sprites/heroes/player_farm"
FISH = PROJECT / "assets/fishing/hanging"
VIEWS = ("side", "front", "back")
SWINGS = dict(hoe="till", pickaxe="pickaxe", axe="axe", axe_low="axe_low")
# the five sides of the sprite file and the drawn view each one shows
SIDES = dict(front="front", front34="side", side="side", back34="side", back="back")


def job(what):
    """One clip from one view: its pictures, and for the rod its tip and his hand. Each runs in a process of its own,
    because the modules put their own smear and soil into swing.py."""
    clip, view = what
    if clip in SWINGS:
        if view == "front":
            import front_hits
            return front_hits.job8((clip + "_mid", view)), None, None
        import swings
        return swings.pictures6(what), None, None
    if clip in clips.MORE:
        import other_tools
        return other_tools.pictures7(what), None, None
    import fishing
    return fishing.job9(what)


def same(path, picture):
    return path.exists() and np.array_equal(np.asarray(Image.open(path).convert("RGBA")), np.asarray(picture))


def main():
    check = "--check" in sys.argv
    names = {**SWINGS, **{k: c[0] for k, c in {**clips.MORE, **clips.FISH}.items()}}
    jobs = [(clip, view) for clip in names for view in VIEWS]
    with Pool(6, maxtasksperchild=1) as pool:
        drawn = dict(zip(jobs, pool.map(job, jobs, chunksize=1)))

    import hanging_fish
    pictures, texts, tips, hands, mouths = {}, {}, {}, {}, {}
    for (clip, view), (shots, tip, hand) in drawn.items():
        for number, shot in enumerate(shots, 1):
            pictures[HERO / f"{names[clip]}_{view}_{number}.png"] = shot
        if tip:
            for side in (s for s, v in SIDES.items() if v == view):
                tips[f"{clip}_{side}"] = tip
                if clip == "fish_show":
                    hands[f"{clip}_{side}"] = hand
    for fish in hanging_fish.ROWS:
        pictures[FISH / f"{fish}.png"], mouths[fish] = hanging_fish.picture(fish)
    texts = {HERO / "rod_tips.json": tips, HERO / "hand_points.json": hands, FISH / "hang_points.json": mouths}

    changed = [p for p, picture in pictures.items() if not same(p, picture)]
    stale = [p for p, points in texts.items() if not p.exists() or json.loads(p.read_text()) != json.loads(json.dumps(points))]
    print(f"{len(pictures)} pictures, {len(texts)} point files, different: {len(changed) + len(stale)}")
    for path in changed + stale:
        print(path.relative_to(PROJECT).as_posix())
    if check:
        return 1 if changed or stale else 0
    for path in changed:
        path.parent.mkdir(parents=True, exist_ok=True)
        pictures[path].save(path)
    for path in stale:
        path.write_text(json.dumps(texts[path]))
    normals = [p.relative_to(PROJECT).as_posix() for p in changed if p.parent == HERO]
    if normals:
        subprocess.run([sys.executable, "tools/art/sprite_normals.py", *normals], cwd=PROJECT, check=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
