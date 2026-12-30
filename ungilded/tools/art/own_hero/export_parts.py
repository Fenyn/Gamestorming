"""Pack the parts of the player's own hero for the game (scripts/data/OwnHeroArt.cs).

Reads design/player-creator/parts and writes assets/sprites/heroes/own/:
  body_<outfit>.png   every picture without its head, two cells each: under the head, over the head
  head_at.png         three cells for each picture: head column, head column under headwear, head row
  body_<armor>.png    the same for each look of armor. The fight pictures in it are empty, they come from arms_<armor>.png
  farm_<outfit>.png, farm_at.png   the same for the farm tool and fishing clips, in taller cells
  heads_<hair>.png    every head with that hair
  art.json            which picture shows in which frame, the order of the heads, and the colors
Pixels are slot numbers, 0 is clear.

Run from the ungilded folder: python tools/art/own_hero/export_parts.py
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
PARTS = ROOT / "design/player-creator/parts"
OUT = ROOT / "assets/sprites/heroes/own"
sys.path.insert(0, str(PARTS))
import colours5 as colors  # noqa: E402
import heads5 as heads  # noqa: E402
import join5  # noqa: E402

OUTFITS = ["jerkin", "tunic", "coat", "apron", "robe", "gambeson"]
ARMORS = ["padded", "leather", "hide", "mail", "scale", "breastplate", "half_plate", "full_plate"]
VIEWS = list(heads.V)
BREATH = [0, 0, 0, 0, 1, 1, 1, 1, 1, 0]
EASE = [0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0]
FRONT_PAGES = ("down_7", "down_8", "downed_1", "awake_1")
COLUMNS, HEAD_COLUMNS = 16, 40
IMPORT = '[remap]\n\nimporter="image"\ntype="Image"\n'


def pack(cells, columns, path):
    h, w = cells[0].shape
    sheet = np.zeros((-(-len(cells) // columns) * h, columns * w), np.uint8)
    for n, cell in enumerate(cells):
        y, x = n // columns * h, n % columns * w
        sheet[y:y + h, x:x + w] = cell
    Image.fromarray(sheet, "L").save(path, optimize=True)
    side = path.with_name(path.name + ".import")
    if not side.exists():
        side.write_text(IMPORT, encoding="utf-8", newline="\n")


def pictures():
    """Every joined picture as (kind, cell, view, eyes shut), and the frame names of the roster's clips that show it."""
    names, shown = {}, {}

    def add(frame, kind, cell, view, shut=False):
        shown[frame] = names.setdefault((kind, cell, view, bool(shut)), len(names))

    for view in VIEWS:
        for n, up in enumerate(BREATH, 1):
            add(f"stand_{view}_{n}", "field", f"stand_{view}_{up}", view, n == 10)
        for clip in ("walk", "run"):
            for n in range(1, 13):
                add(f"{clip}_{view}_{n}", "field", f"{clip}_{view}_{n}", view)
    for n, up in enumerate(EASE, 1):
        add(f"ease_{n}", "field", f"stand_side_{up}", "side")
        add(f"ease_walk_{n}", "field", f"walk_side_{n}", "side")
    fight = join5.cell(OUTFITS[0], "fight")
    for key in [k[:-5] for k in fight if k.endswith("|shut")]:
        clip, n = key.rsplit("_", 1)
        frame = {"fwalk": "walk", "hurt": "hurt_3m", "down": "go_down"}.get(clip, clip) + f"_{n}"
        add(frame, "fight", key, "front34" if key in FRONT_PAGES else "side", fight[f"{key}|shut"])
    return list(names), shown


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    order, shown = pictures()
    cells = list(dict.fromkeys((kind, cell) for kind, cell, _, _ in order))
    for outfit in OUTFITS:
        pack([join5.cell(outfit, k)[f"{c}|{part}"] for k, c in cells for part in ("under", "over")], COLUMNS, OUT / f"body_{outfit}.png")
    empty = np.zeros((104, 128), np.uint8)
    for armor in ARMORS:
        pack([join5.cell(armor, k)[f"{c}|{part}"] if k == "field" else empty for k, c in cells for part in ("under", "over")], COLUMNS, OUT / f"body_{armor}.png")
    pack([join5.cell(OUTFITS[0], k)[f"{c}|at"][n] for k, c in cells for n in range(3)], COLUMNS, OUT / "head_at.png")
    farm = {o: join5.cell(o, "farm") for o in OUTFITS}
    names = [k[:-6] for k in farm[OUTFITS[0]] if k.endswith("|under")]
    for outfit in OUTFITS:
        pack([farm[outfit][f"{k}|{part}"] for k in names for part in ("under", "over")], COLUMNS, OUT / f"farm_{outfit}.png")
    pack([farm[OUTFITS[0]][f"{k}|at"][n] for k in names for n in range(3)], COLUMNS, OUT / "farm_at.png")
    farm = farm[OUTFITS[0]]
    faces, beards, hats = list(heads.FACES), [""] + list(heads.BEARDS), [""] + list(heads.HATS)
    for hair in heads.HAIR:
        pack([join5.head(view, hair, face, beard or None, hat or None, shut) for view in VIEWS for face in faces for beard in beards
              for hat in hats for shut in (False, True)], HEAD_COLUMNS, OUT / f"heads_{hair}.png")

    def ramps(options, at):
        """What each option puts in the slots it owns."""
        base = dict(skin="fair", hair="brown", eyes="blue", main="moss", second="moss")
        return {o: [c for c in colors.table(**{**base, at[0]: o})[at[1]:at[2]]] for o in options}

    # The stance a small picture of the hero is cut from, over every outfit and hat.
    seen = np.zeros((104, 128), bool)
    for outfit in OUTFITS:
        for hat in hats:
            look = (("long", "plain", "full", hat or None), ("fair", "brown", "blue", "moss", "moss"))
            seen |= np.array(join5.join(outfit, "rest_1", *look, vw="side", kind="fight"))[..., 3] > 0
    ys, xs = np.nonzero(seen)
    data = {
        "size": [128, 104], "head": [heads.GW, heads.GH], "columns": COLUMNS, "headColumns": HEAD_COLUMNS, "hangs": join5.FRONT,
        "views": VIEWS, "faces": faces, "beards": beards, "hats": hats,
        "figure": [int(xs.min()), int(ys.min()), int(np.ptp(xs)) + 1, int(np.ptp(ys)) + 1],
        "pictures": [[cells.index((k, c)), VIEWS.index(v), int(s), 104] for k, c, v, s in order], "frames": shown,
        "farmHeight": int(farm[f"{names[0]}|under"].shape[0]),
        "farmPictures": [[n, VIEWS.index(str(farm[f"{k}|view"])), 0, int(farm[f"{k}|rows"])] for n, k in enumerate(names)],
        "farmFrames": {k: n for n, k in enumerate(names)},
        "fixed": {**{str(at): colors.FIXED[k].split() for k, at in colors.AT.items()},
                  **{str(slot): [color] for slot, color in json.loads((PARTS / "armor_slots.json").read_text())["hex"].items()}},
        "skin": {o: {"1": r[:4], "10": r[9:10]} for o, r in ramps(colors.SKIN, ("skin", 1, 11)).items()},
        "hair": {o: {"5": r} for o, r in ramps(colors.HAIRC, ("hair", 5, 10)).items()},
        "eyes": {o: {"11": r} for o, r in ramps(colors.EYES, ("eyes", 11, 12)).items()},
        "main": {o: {"13": r} for o, r in ramps(colors.CLOTH, ("main", 13, 17)).items()},
        "second": {o: {"17": r} for o, r in ramps(colors.CLOTH, ("second", 17, 21)).items()},
    }
    (OUT / "art.json").write_text(json.dumps(data), encoding="utf-8", newline="\n")
    print(len(order), "pictures,", len(cells), "cells,", len(shown), "frames, figure", data["figure"])


if __name__ == "__main__":
    main()
