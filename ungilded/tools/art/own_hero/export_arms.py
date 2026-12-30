"""Pack the fight pictures of the player's own hero by stance, and the weapons as layers of their own (scripts/data/OwnHeroArms.cs).

Reads design/player-creator/parts/cells/<outfit>_arms.pkl (parts/arms5.py) and weapons.json, and writes to assets/sprites/heroes/own/:
  arms_<outfit or armor>.png    the pieces of the body, arms_at.png the places of the head
  hold_<motion>_<drawing>.png, off_<drawing>.png   what the hands hold, a cell for each picture
  arms.json            which cells make up which picture, and the times of the clips Aldric does not have
and to assets/fx/thrown/ and scenes/fx/own/ the weapons as they fly.
Run from the ungilded folder: python tools/art/own_hero/export_arms.py
"""
import json
import os
import pickle
import sys

import numpy as np

import export_parts as parts
import weapon_table

os.environ.setdefault("OUTFIT", "jerkin")
sys.argv = ["x"]
import shafts5 as W  # noqa: E402
import blows5  # noqa: E402
from PIL import Image  # noqa: E402

HOME = parts.OUT
COLUMNS = parts.COLUMNS
LOOKS = parts.OUTFITS + parts.ARMORS
ROOT = weapon_table.ROOT
TWO_HANDS = ("two", "heavy", "pole", "staff", "drive", "bow", "shoot", "aim", "aim_")
EMPTY = {"aim": ["crossbow"], "snap": ["handcrossbow"]}
TURNS = 8
NAMES = {"fwalk": "walk", "hurt": "hurt_3m", "down": "go_down"}


def frame(key):
    clip, n = key.rsplit("_", 1)
    return f"{NAMES.get(clip, clip)}_{n}"


def crop_square(cells):
    """The same square round the middle of every cell, so the thing turns on the spot."""
    middle, reach = W.v(W.OX, W.OY - 40), 0
    for c in cells:
        y, x = np.nonzero(c)
        reach = max(reach, int(np.ceil(max(abs(x - middle[0]).max(), abs(y - middle[1]).max()))) + 1)
    x, y = int(middle[0]), int(middle[1])
    return [np.pad(c, reach)[y:y + 2 * reach, x:x + 2 * reach] for c in cells]


def paint(cell):
    out = np.zeros((*cell.shape, 4), np.uint8)
    for n, c in enumerate(W.colours("tanned", "brown", "brown", "moss", "rust")):
        if c:
            out[cell == n] = (*(int(c[j:j + 2], 16) for j in (0, 2, 4)), 255)
    return Image.fromarray(out, "RGBA")


def flying(name, cells, speed):
    """A row of pictures and the scene that throws them (scripts/fx/SpriteThrow.cs)."""
    cells = crop_square(cells) if len(cells) > 1 else cells
    strip = Image.new("RGBA", (sum(c.shape[1] for c in cells), cells[0].shape[0]))
    for n, c in enumerate(cells):
        strip.paste(paint(c), (n * c.shape[1], 0))
    strip.save(ROOT / f"assets/fx/thrown/own_{name}.png")
    scene = (ROOT / "scenes/fx/thrown_arrow.tscn").read_text(encoding="utf-8").replace("thrown/arrow.png", f"thrown/own_{name}.png").replace("MetresPerSecond = 16.0", f"MetresPerSecond = {speed}")
    if len(cells) > 1:
        scene = scene.rstrip() + f"\nhframes = {len(cells)}\n"
    folder = ROOT / "scenes/fx/own"
    folder.mkdir(exist_ok=True)
    (folder / f"thrown_{name}.tscn").write_text(scene, encoding="utf-8", newline="\n")


def fly_all(drawings):
    for name in drawings:
        _, draw, reach = W.DRAW[name]
        cells = []
        for turn in range(1 if name in W.LEVEL else TURNS):
            f, a = W.Frame(), 360 * turn / TURNS
            draw(f, W.At(W.v(0, -40) - W.rot(W.v(reach / 2 - 2, 0), a), a))
            cells.append(W.cells(f))
        if len(cells) == 1:
            y, x = np.nonzero(cells[0])
            cells = [cells[0][y.min():y.max() + 1, x.min():x.max() + 1]]
        flying(name, cells, 11.0)
    f = W.Frame()
    f.layer("w")
    f.put(W.line(W.v(0, -40), W.v(8, -40)), "lth1")
    f.put(W.line(W.v(0, -41), W.v(1, -41)) | W.line(W.v(0, -39), W.v(1, -39)), "stl1")
    f.put(W.line(W.v(8, -40), W.v(9, -40)), "stl0")
    cell = W.cells(f)
    y, x = np.nonzero(cell)
    flying("bolt", [cell[y.min():y.max() + 1, x.min():x.max() + 1]], 18.0)


def main():
    if not (HOME / "weapons.json").exists():
        weapon_table.main()
    table = json.loads((HOME / "weapons.json").read_text(encoding="utf-8"))
    sets = {o: pickle.load(open(parts.PARTS / f"cells/{o}_arms.pkl", "rb")) for o in LOOKS}
    first = sets[parts.OUTFITS[0]]
    blank = np.zeros((W.H, W.W), np.uint8)
    pieces, piece_at = [{o: blank for o in LOOKS}], {blank.tobytes() * len(sets): 0}
    heads, head_at = [], {}

    def piece(key, n):
        cells = {o: sets[o][key][0][n] for o in LOOKS}
        whole = b"".join(c.tobytes() for c in cells.values())
        if whole not in piece_at:
            piece_at[whole] = len(pieces)
            pieces.append(cells)
        return piece_at[whole]

    def head(cell):
        if cell.tobytes() not in head_at:
            head_at[cell.tobytes()] = len(heads)
            heads.append(cell)
        return head_at[cell.tobytes()]

    pictures = {}
    for (group, key), (_, grip) in first.items():
        hand = (-10, -24) if group in TWO_HANDS and not grip.get("floor") else grip["hf"]
        pictures.setdefault(group, {})[frame(key)] = [
            *(piece((group, key), n) for n in range(4)), *(head(grip["at"][n]) for n in range(3)), int(grip["behind"]),
            int(hand[0] + W.OX), int(hand[1] + W.OY)]
    for outfit in LOOKS:
        parts.pack([p[outfit] for p in pieces], COLUMNS, HOME / f"arms_{outfit}.png")
    parts.pack(heads, COLUMNS, HOME / "arms_at.png")

    stances = {m: "aim_" if s == "aim" else s for m, s in W.STANCE.items()}
    shown = list(dict.fromkeys(k for _, k in first))

    def cells(motion, side="_open"):
        """The picture of each key for a motion, or None where it has none."""
        one = side if stances[motion] == "one" else ""
        found = [next(((g, k) for g in (motion + one, stances[motion] + one) if (g, k) in first), None) for k in shown]
        return found + [("one_shield", k) if stances[motion] == "one" else None for k in casts]

    # With a shield the weapon hand casts, so these pictures have weapon cells of their own.
    casts = [k for k in shown if k.startswith("cast_")]
    order = [frame(k) for k in shown] + [f"shield/{k}" for k in casts]

    held = {(w[n], w[1]) for w in [*table["weapons"].values(), *table["groups"].values(), table["bare"]] for n in (0, 2) if len(w) > n}
    held |= {(motion, f"{d}-empty") for motion, names in EMPTY.items() for d in names}
    for motion, drawing in sorted(held):
        # The game shows the arrow in flight itself.
        parts.pack([blank if at is None else W.main_layer(drawing, at[1], {q: v for q, v in first[at][1].items() if q != "shot"}, motion) for at in cells(motion)], COLUMNS, HOME / f"hold_{motion}_{drawing}.png")
    for drawing in sorted({"shield", table["offOther"], *table["off"].values()} - {""}):
        side = "_shield" if drawing == "shield" else "_open"
        for motion in ("swing", "thrust", "snap"):
            parts.pack([blank if at is None else W.off_layer(drawing, at[1], first[at][1]) for at in cells(motion, side)], COLUMNS, HOME / f"off_{motion}_{drawing}.png")
    # A weapon's page must fit: the hand moves the same with a shield or an open hand.
    for motion in ("swing", "thrust", "snap"):
        for a, b in zip(cells(motion, "_open"), cells(motion, "_shield")):
            assert a is None or b is None or a[1].startswith("cast_") or np.allclose(first[a][1]["hn"], first[b][1]["hn"]), (motion, a)
    data = {"order": order, "stances": stances, "pictures": pictures, "behind": [n - 1 for n in range(1, 11) if W.ATT["swing"][n - 1].get("farback")],
            "empty": sorted(d for names in EMPTY.values() for d in names), "clips": {c: {"times": list(times), "contact": contact} for c, (times, contact) in blows5.CLIPS.items()}}

    def pixel(at):
        return [int(at[0] + W.OX), int(at[1] + W.OY)]

    def shot(group, hand, ahead):
        grip = first[group, "attack_6"][1]
        return pixel(np.array(grip[hand]) + W.rot(W.v(*ahead), grip["a"] if group != "shoot" else 0))

    data["release"] = {"shoot": shot("shoot", "hf", (12, -1)), "aim": shot("aim", "hf", (8, 0)), "snap": shot("snap_open", "hn", (14, 0))}
    data["thrown"] = {g: pixel(first[g, "throw_6"][1]["hn"]) for g in ("one_open", "one_shield", "guard")}
    fly_all(sorted({d for m, d in held if stances[m] == "one" and m != "snap"} - {"fist", "whip"}))

    # Where the light of a spell gathers and where the spell leaves, for each stance, and how long each picture stays up (hundredths of a second).
    data["cast"] = {"times": list(W.CAST_CS), "release": 5,
                    "hands": {g: [pixel(first[g, f"cast_{n}"][1]["cast"] + shift) for n, shift in ((4, (1, -3)), (6, (3, -1)))] for g in ("one_open", "one_shield", "two", "pole", "bow", "guard", "aim_")}}
    art = json.loads((HOME / "art.json").read_text(encoding="utf-8"))
    fresh = [frame(k) for k in shown if frame(k) not in art["frames"]]
    if fresh:
        for k in fresh:
            art["frames"][k] = len(art["pictures"])
            art["pictures"].append([0, art["views"].index("side"), 0, 104])
        (HOME / "art.json").write_text(json.dumps(art), encoding="utf-8", newline="\n")
    (HOME / "arms.json").write_text(json.dumps(data), encoding="utf-8", newline="\n")
    print(len(pieces), "pieces,", len(heads), "head cells,", len(held), "weapon pages", data["release"], data["behind"])


if __name__ == "__main__":
    main()
