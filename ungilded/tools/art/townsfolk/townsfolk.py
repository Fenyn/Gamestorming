"""Roll random townsfolk from the kit, then keep the good ones as game sprites with a standing idle.

    python tools/art/townsfolk/townsfolk.py roll --seed 7 --count 30
    python tools/art/townsfolk/townsfolk.py roll --seed 7 --only women --district market
    python tools/art/townsfolk/townsfolk.py roll --seed 7 --type smith --vibe grim --want hair=grey
    python tools/art/townsfolk/townsfolk.py parts
    python tools/art/townsfolk/townsfolk.py keep 7:4=fishwife smith_grim_7:2=old_smith

`roll` draws a numbered sheet and writes its recipes beside it, in design/townsfolk. `keep` turns
numbers from a rolled sheet into assets/sprites/npcs/folk_<name>, with frames, normal pages and
sprite.tres. The same seed and options always give the same sheet. See README.md in this folder.
"""
import argparse
import json
import random
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import characters as W
import colours as C
import drawn_parts as D

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
NPCS = ROOT / "assets/sprites/npcs"
SHEETS = ROOT / "design/townsfolk"
KEPT = HERE / "kept"
SIZE = (128, 104)
# The cast's own idle: three breaths up, four down with one blink, one up (tenths of a second).
IDLE = [("up", 2.6), ("up", 2.6), ("up", 2.4), ("down", 2.6), ("down", 2.4), ("blink", 1.2), ("down", 2.4), ("up", 2.2)]
DRAWN_CODES = {"s": "S0", "d": "S1", "D": "S2", "e": "E0", "1": "H0", "2": "H1", "3": "H2", "4": "H3",
               "5": "W0", "6": "W1", "7": "W2", "8": "W3"}
BARE_TOPS = {"fringe", "receding", "bald"}
STOUT = {"stout_tunic", "stout_apron", "matron", "baker", "bare_arm"}


def load_part(path: Path) -> dict:
    head, grid = path.read_text(encoding="utf-8").split("\n\n", 1)
    part = dict(line.split(": ", 1) for line in head.splitlines())
    x0, y0 = map(int, part["at"].split())
    part["cells"] = {(x0 + i // 2, y0 + j): row[i:i + 2] for j, row in enumerate(grid.splitlines())
                     for i in range(0, len(row), 2) if row[i] != "."}
    return part


def drawn(fit: str, at: tuple, grid: tuple) -> dict:
    return {"fit": fit, "source": "", "cells": {(at[0] + i, at[1] + j): DRAWN_CODES[c]
            for j, row in enumerate(grid) for i, c in enumerate(row) if c != "."}}


def load_kit() -> dict:
    bodies = {p.stem: load_part(p) for p in sorted((HERE / "kit/bodies").glob("*.txt"))}
    heads = {p.stem: load_part(p) for p in sorted((HERE / "kit/heads").glob("*.txt"))}
    heads |= {n: drawn(*v) for n, v in {**D.HAIR, **D.CHILD_HAIR}.items()}
    heads["bald"] = {"fit": "man", "source": "", "cells": {}}
    faces = {n: drawn(fit, D.FACE_AT, g) for n, (fit, g) in D.FACES.items()}
    faces |= {n: drawn(fit, D.CHILD_AT, g) for n, (fit, g) in D.CHILD_FACES.items()}
    return {"bodies": bodies, "heads": heads, "faces": faces, "beards": {n: drawn(*v) for n, v in D.BEARDS.items()}}


def rgb(code: str) -> tuple:
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4))


def far_apart(a: str, b: str, least: int = 46) -> bool:
    """Whether two cloths can lie side by side: their main colours have to read as two things."""
    one, two = (rgb(C.CLOTH[n].split()[1]) for n in (a, b))
    return sum((p - q) ** 2 for p, q in zip(one, two)) ** 0.5 >= least


def weighted(rng: random.Random, odds: dict) -> str:
    return rng.choices(list(odds), list(odds.values()))[0]


def roll(rng: random.Random, kit: dict, district: str, only: str, want: dict, must_show: list) -> dict | None:
    """One recipe, or None when this roll can't give what was asked for."""
    keep = lambda name, options: [o for o in options if o in want[name]] if name in want else options
    kinds = {"women": ["woman"], "men": ["man"], "children": ["child"]}.get(only, ["woman", "man"] * 4 + ["child"])
    kinds = keep("kind", kinds)
    if not kinds:
        return None
    kind = rng.choice(kinds)
    bodies = keep("body", [n for n, b in kit["bodies"].items() if b["fit"] == kind])
    if not bodies:
        return None
    body = rng.choice(bodies)
    old = kind != "child" and (body == "old_stoop" or rng.random() < (0.5 if "old" in want.get("age", []) else 0.2))

    faces = {"child": ["child"], "woman": ["any"], "man": ["any", "man"]}[kind]
    if kind != "child":
        faces = ["old"] if old else faces + ["young"] + (["stout"] * 2 if body in STOUT else [])
    faces = keep("face", [n for f in faces for n, p in kit["faces"].items() if p["fit"] == f])

    head_fits = {"child": ["child"], "woman": ["woman", "any"], "man": ["man", "any"] + ["old"] * old}[kind]
    if old and kind == "woman":
        head_fits = ["woman"]
    source = kit["bodies"][body]["source"]
    heads = keep("head", [n for n, p in kit["heads"].items() if p["fit"] in head_fits and p["source"] != source])
    if not faces or not heads:
        return None
    face, head = rng.choice(faces), rng.choice(heads)

    beard = "none"
    if kind == "man" and face != "snub" and rng.random() < 0.6:
        beard = rng.choice([n for n, p in kit["beards"].items() if n != "none" and (old or p["fit"] == "man")])

    skin = weighted(rng, {k: C.SKIN_ODDS[k] for k in keep("skin", list(C.SKIN_ODDS))})
    hair = rng.choice(["grey", "white"]) if old else weighted(rng, C.HAIR_ODDS)
    if kind == "child" or not old and face == "snub":
        hair = weighted(rng, {k: v for k, v in C.HAIR_ODDS.items() if k not in ("grey", "white")})
    if skin in ("brown", "dark") and hair in ("fair", "auburn", "light_brown"):
        hair = "black"

    cloth = {m: names.split() for m, names in C.GROUPS[district].items()}
    cloth |= {letter: want[name] for name, letter in W.WEAR.items() if name in want}
    asked = {letter for name, letter in W.WEAR.items() if name in want}
    wear = {m: rng.choice(cloth[m]) for m in C.GROUPS[district]}
    used = {code[0] for code in kit["bodies"][body]["cells"].values()}
    for a, b in ("TL", "TA", "AK", "AL", "FT", "FL", "TK", "TP", "WF"):
        tries = 0
        while a in used | {"W"} and b in used and not far_apart(wear[a], wear[b]):
            wear[b] = rng.choice(cloth[b])
            wear[a] = rng.choice(cloth[a])
            tries += 1
            if tries > 60:  # the colours asked for all lie close: a match made on purpose
                if {a, b} <= asked:
                    break
                return None
    wear |= {"C": rng.choice(["linen", "oat", "wool_grey", "drab"]), "X": rng.choice(["oat", "wool_grey", "linen", "brown"]),
             "B": rng.choice(["brown", "brown", "dark_brown", "leather", "soot"]), "G": rng.choice(["dark_brown", "brown", "leather"])}
    if not far_apart(wear["G"], wear["T"], 30):
        wear["G"] = "soot" if wear["T"] != "soot" else "leather"
    wear |= {letter: rng.choice(want[name]) for name, letter in W.WEAR.items() if letter in "CXBG" and name in want}
    recipe = {"district": district, "kind": kind, "body": body, "face": face, "head": head, "beard": beard,
            "skin": skin, "hair": hair, "wear": wear, "height": 0 if kind == "child" else rng.choice([-2, -1, 0, 0, 1])}
    return recipe if W.matches(recipe, old, want, must_show, kit) else None


def ramp(recipe: dict, material: str) -> list:
    if material == "S":
        return C.SKIN[recipe["skin"]].split()
    if material == "H":
        return C.HAIR[recipe["hair"]].split()
    if material == "Y":
        return C.FEATHER.split()
    if material == "E":
        return [C.EYE]
    return C.CLOTH[recipe["wear"][material]].split()


def paint(cells: dict, recipe: dict, layer: dict) -> None:
    """Colour one part. A part with more shades than the ramp has its shades squeezed to fit."""
    most = {}
    for code in cells.values():
        most[code[0]] = max(most.get(code[0], 0), int(code[1]))
    for place, code in cells.items():
        tones = ramp(recipe, code[0])
        shade, last = int(code[1]), len(tones) - 1
        layer[place] = tones[shade if most[code[0]] <= last else round(shade * last / most[code[0]])]


def assemble(recipe: dict, kit: dict, blink: bool = False) -> dict:
    """{(x, y): hex} of the person standing, breath up."""
    body = kit["bodies"][recipe["body"]]
    front, brow = int(body["front"]), int(body["brow"])
    skin = ramp(recipe, "S")
    out = {}
    necks = [tuple(map(int, n.split(","))) for n in body["neck"].split()]
    for i, (y, a, b) in enumerate(necks):
        for x in range(a, b + 1):
            out[x, y] = skin[1] if x <= a + 1 or i < 2 else skin[0]
    paint(body["cells"], recipe, out)

    face = dict(kit["faces"][recipe["face"]]["cells"])
    head = kit["heads"][recipe["head"]]["cells"]
    if recipe["head"] not in BARE_TOPS:
        tops, lefts = {}, {}
        for x, y in head:
            tops[x] = min(y, tops.get(x, 99))
            lefts[y] = min(x, lefts.get(y, 99))
        face = {(x, y): c for (x, y), c in face.items()
                if y >= 2 or (y >= tops.get(x, -99) and x >= lefts.get(y, -99) and (x in tops or y > -4))}
    if blink:
        for (x, y), code in list(face.items()):
            if code == "E0":
                face[x, y] = "S1"
    beard = kit["beards"][recipe["beard"]]["cells"]
    for part in (face, beard, head):
        painted = {}
        paint(part, recipe, painted)
        out |= {(x + front, y + brow): c for (x, y), c in painted.items()}
    return stretch(close_pinholes(out, brow + 20), recipe["height"])


def close_pinholes(cells: dict, last: int) -> dict:
    """Fill single see-through pixels where head and body meet; they flash against a bright wall."""
    for x, y in {(x + 1, y) for x, y in cells if y <= last and (x + 1, y) not in cells}:
        sides = [cells.get(p) for p in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))]
        if sum(s is not None for s in sides) >= 3 and sides[1]:
            cells[x, y] = sides[0]
    return cells


def stretch(cells: dict, rows: int) -> dict:
    """Taller or shorter by whole rows, taken from the plain stretch of cloth below the hands."""
    seam = 84
    for _ in range(abs(rows)):
        if rows < 0:
            cells = {(x, y + (y < seam)): c for (x, y), c in cells.items() if y != seam}
        else:
            cells = {(x, y - (y < seam)): c for (x, y), c in cells.items()} | {(x, y): c for (x, y), c in cells.items() if y == seam}
            cells |= {(x, seam - 1): c for (x, y), c in cells.items() if y == seam}
    return cells


def picture(cells: dict) -> Image.Image:
    image = Image.new("RGBA", SIZE)
    for (x, y), code in cells.items():
        image.putpixel((x, y), (*rgb(code), 255))
    return image


def poses(recipe: dict, kit: dict) -> dict:
    breath = int(kit["bodies"][recipe["body"]]["breath"]) - recipe["height"]
    down = lambda cells: {(x, y + (y < breath)): c for (x, y), c in cells.items() if y != breath}
    up, shut = assemble(recipe, kit), assemble(recipe, kit, blink=True)
    return {"up": picture(up), "down": picture(down(up)), "blink": picture(down(shut))}


def check(image: Image.Image) -> list:
    """Colours that aren't on the locked lists."""
    allowed = {C.EYE, *C.FEATHER.split()}
    for table in (C.SKIN, C.HAIR, C.CLOTH):
        allowed |= {c for tones in table.values() for c in tones.split()}
    return sorted({"%02x%02x%02x" % c[:3] for _, c in image.getcolors(9999) if c[3]} - allowed)


def key(recipe: dict) -> tuple:
    return recipe["body"], recipe["head"]


def roll_sheet(seed: int, count: int, district: str, only: str, kit: dict, want: dict, must_show: list) -> list:
    """Recipes for one sheet. A body and head pair comes up once, and never if someone kept has it.
    A narrow request may run out of pairs; then a pair comes up again with other colours."""
    rng, people, seen = random.Random(f"{seed}/{district}/{only}"), [], set()
    kept = {key(json.loads(p.read_text(encoding="utf-8"))) for p in KEPT.glob("*.json")}
    seen |= kept
    tries, most = 0, count * 200 if not want else max(count * 200, 6000)
    while len(people) < count and tries < most:
        tries += 1
        recipe = roll(rng, kit, district, only, want, must_show)
        if recipe is None:
            continue
        if want and tries > most // 2 and key(recipe) not in kept and recipe not in people:
            people.append(recipe)
            continue
        near = people[-3:]
        if key(recipe) in seen or any(recipe["body"] == p["body"] or recipe["head"] == p["head"] for p in near):
            if tries < count * 100 or key(recipe) in seen:
                continue
        seen.add(key(recipe))
        people.append(recipe)
    return people


def draw_sheet(people: list, kit: dict, path: Path, columns: int = 10, scale: int = 4, names: list = ()) -> None:
    width, height = 38 * scale, 76 * scale
    rows = -(-len(people) // columns)
    sheet = Image.new("RGB", (width * columns, height * rows), (60, 68, 80))
    pen = ImageDraw.Draw(sheet)
    for i, recipe in enumerate(people):
        image = picture(assemble(recipe, kit)).crop((46, 26, 84, 99))
        image = image.resize((image.width * scale, image.height * scale), Image.NEAREST)
        x, y = i % columns * width, i // columns * height
        sheet.paste(image, (x, y + 3 * scale), image)
        pen.text((x + 6, y + 4), names[i] if names else str(i + 1), fill=(230, 225, 210))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def draw_parts(kit: dict, path: Path) -> None:
    """Every body on a plain head, then every head on a plain body, with the names --want takes."""
    wear = dict(T="rust", L="linen", A="oat", K="blue", P="drab", F="moss", W="mustard", C="linen", X="oat", B="brown", G="leather")
    plain = {"man": ("lean_vest", "cropped"), "woman": ("aproned_maid", "bun_low"), "child": ("child_smock", "child_crop")}

    def model(kind: str, **parts) -> dict:
        body, head = plain[kind]
        return {"kind": kind, "body": body, "head": head, "face": "child_round" if kind == "child" else "soft", "beard": "none",
                "skin": "fair", "hair": "brown", "wear": wear, "height": 0} | parts

    kind_of = lambda part: part["fit"] if part["fit"] in plain else "man"
    shown = [(n, model(b["fit"], body=n)) for n, b in kit["bodies"].items()]
    shown += [(n, model(kind_of(p), head=n)) for n, p in kit["heads"].items()]
    shown += [(n, model("child" if p["fit"] == "child" else "man", face=n)) for n, p in kit["faces"].items()]
    shown += [(n, model("man", beard=n)) for n in kit["beards"] if n != "none"]
    draw_sheet([m for _, m in shown], kit, path, columns=12, scale=3, names=[n for n, _ in shown])


def sheet_path(tag: str) -> Path:
    return SHEETS / f"roll_{tag}.json"


def write_sprite(name: str, recipe: dict, kit: dict) -> Path:
    folder = NPCS / f"folk_{name}"
    if folder.exists():
        sys.exit(f"{folder} exists already; pick another name")
    made = poses(recipe, kit)
    for pose, image in made.items():
        if check(image):
            sys.exit(f"{name}: colours off the list in {pose}: {check(image)}")
    folder.mkdir(parents=True)
    res = f"res://assets/sprites/npcs/{folder.name}"
    for i, (pose, _) in enumerate(IDLE, 1):
        made[pose].save(folder / f"stand_{i}.png")
    textures = "\n".join(f'[ext_resource type="Texture2D" path="{res}/stand_{i}.png" id="stand_{i}"]' for i in range(1, len(IDLE) + 1))
    frames = ", ".join(f'{{"duration": {d:.2f}, "texture": ExtResource("stand_{i}")}}' for i, (_, d) in enumerate(IDLE, 1))
    (folder / "frames.tres").write_text(
        f'[gd_resource type="SpriteFrames" format=3]\n\n{textures}\n\n[resource]\nanimations = [{{\n"frames": [{frames}],\n'
        '"loop": true,\n"name": &"stand",\n"speed": 10.0\n}]\n', encoding="utf-8", newline="\n")
    (folder / "sprite.tres").write_text(
        '[gd_resource type="Resource" script_class="EnemySpriteDefinition" format=3]\n\n'
        '[ext_resource type="Script" path="res://scripts/data/EnemySpriteDefinition.cs" id="1_script"]\n'
        f'[ext_resource type="SpriteFrames" path="{res}/frames.tres" id="2_frames"]\n\n'
        '[resource]\nscript = ExtResource("1_script")\nFrames = ExtResource("2_frames")\nIdleAnimation = &"stand"\n'
        'MoveAnimation = &"stand"\nEaseIdleAnimation = &"stand"\nEaseMoveAnimation = &"stand"\nEaseMoveSpeed = 0.65\n'
        'PixelSize = 0.02\nFootMarginPixels = 6.0\nGroundAnchorX = 64.0\nFacesRight = true\n', encoding="utf-8", newline="\n")
    subprocess.run([sys.executable, str(ROOT / "tools/art/sprite_normals.py"), folder.relative_to(ROOT).as_posix()], cwd=ROOT, check=True)
    KEPT.mkdir(exist_ok=True)
    (KEPT / f"{name}.json").write_text(json.dumps(recipe, indent=2) + "\n", encoding="utf-8", newline="\n")
    return folder


def main() -> None:
    parser = argparse.ArgumentParser(description="Roll and keep random townsfolk.")
    commands = parser.add_subparsers(dest="command", required=True)
    rolling = commands.add_parser("roll")
    rolling.add_argument("--seed", type=int, required=True)
    rolling.add_argument("--count", type=int, default=30)
    rolling.add_argument("--district", choices=C.GROUPS, default="lower_ward")
    rolling.add_argument("--only", choices=["all", "women", "men", "children"], default="all")
    rolling.add_argument("--type", choices=W.TYPES, default="", help="a ready-made character type")
    rolling.add_argument("--vibe", choices=W.VIBES, default="", help="a mood, by cloth colour")
    rolling.add_argument("--want", nargs="+", default=[], metavar="KEY=VALUE[,VALUE]", help="see README.md, or pass a wrong value to list the right ones")
    commands.add_parser("parts")
    keeping = commands.add_parser("keep")
    keeping.add_argument("picks", nargs="+", help="sheet:number=name")
    args = parser.parse_args()
    kit = load_kit()

    if args.command == "parts":
        draw_parts(kit, SHEETS / "parts.png")
        print(SHEETS / "parts.png")
        return
    if args.command == "roll":
        want, must_show = W.read(args.type, args.vibe, args.want, kit)
        people = roll_sheet(args.seed, args.count, args.district, args.only, kit, want, must_show)
        if not people:
            sys.exit("Nobody fits all of that. Drop one choice, or check in parts.png that the body has that garment.")
        for i, recipe in enumerate(people, 1):
            wrong = check(picture(assemble(recipe, kit)))
            if wrong:
                sys.exit(f"number {i} uses colours off the list: {wrong}")
        path = sheet_path("_".join(filter(None, (args.type, args.vibe, str(args.seed)))))
        draw_sheet(people, kit, path.with_suffix(".png"))
        path.write_text(json.dumps(people, indent=1), encoding="utf-8")
        print(f"{len(people)} people: {path.with_suffix('.png')}")
        return
    for pick in args.picks:
        place, name = pick.split("=")
        tag, number = place.split(":")
        recipe = json.loads(sheet_path(tag).read_text(encoding="utf-8"))[int(number) - 1]
        print(write_sprite(name, recipe, kit))


if __name__ == "__main__":
    main()
