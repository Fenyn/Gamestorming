"""Cut the approved standing townsfolk into kit parts: kit/bodies/*.txt and kit/heads/*.txt.

Each pixel becomes two characters, a material letter and a shade number (0 is the lightest), so the
generator can dress the same drawing in other colours. Run it again only to add a source sprite:
it overwrites those files. Faces, beards and the newer hair and hats are drawn in drawn_parts.py.

    python tools/art/townsfolk/cut_kit.py
"""
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
NPCS = HERE.parents[2] / "assets/sprites/npcs"

# Materials: S skin, T top, L sleeves and shirt, A apron, K skirt, P trousers, C socks and wraps,
# B boots and shoes, G belts and bags, F scarf or cowl, X patches and trim, H hair, W headwear,
# E eyes and other near-black marks.
LIGHT = "dccba6 c2b094 9e8b72"

# name: source, front column, brow row, chest row that breathing drops, last row of the head,
#       neck rows (y, first column, last column), rules (colours or *, material, y0, y1, x0, x1).
# Columns and rows are the sprite's own. The first rule that fits a pixel wins; "-" removes it.
BODIES = {
    "stout_tunic": dict(src="townsfolk_1", fit="man", front=69, brow=42, cut=64, neck=[(y, 60, 65) for y in range(48, 54)], rules=[
        ("*", "-", 0, 48), ("dcd0ba b9a788 c4705a eab68c c98c68", "-", 49, 52), ("b9a788 a0906f 655c55", "L", 53, 65),
        ("b9a788 a0906f 655c55", "G", 66, 81), ("eab68c c98c68 c4705a", "S"), ("*", "P", 82, 90), ("*", "B", 91, 97), ("*", "T")]),
    "shawl_woman": dict(src="townsfolk_2", fit="woman", front=71, brow=42, cut=64, neck=[(y, 62, 65) for y in range(48, 54)], rules=[
        ("*", "-", 0, 51), ("c98c68 eab68c", "S"), ("5c6b84 475470 343d52", "F"), ("*", "B", 93, 97),
        ("*", "K", 60, 78, 0, 61), ("*", "K", 79, 92, 0, 64), ("*", "A")]),
    "slouch_vest": dict(src="townsfolk_3", fit="man", front=74, brow=36, cut=65, neck=[(y, 63, 68) for y in range(41, 48)], rules=[
        ("*", "-", 0, 42), ("40352f 2f2825 9a5f47 744433", "-", 43, 47), ("9a5f47 744433", "S"), ("5b3b28", "S", 62, 66),
        ("dccba6 b9a788 a0906f", "L"), ("7a6048", "T", 48, 60), ("7a6048 6b5f58", "X", 70, 89), ("*", "B", 90, 97),
        ("2f2825 2a2b33 3b3e48 4c505b 40352f", "P"), ("*", "T")]),
    "aproned_maid": dict(src="ward_carrier", fit="woman", front=71, brow=38, cut=64, neck=[(y, 61, 65) for y in range(44, 52)], rules=[
        ("*", "-", 0, 48), ("eab68c c98c68 9a5f47", "S"), ("dccba6 c2b094", "L", 49, 62), ("9e8b72", "L", 49, 60, 0, 61),
        ("*", "B", 93, 97), ("343d52 475470", "K"), ("7d6b58", "K", 90, 92), ("*", "T", 49, 63), ("*", "A")]),
    "coal_jacket": dict(src="ward_coalman", fit="man", front=72, brow=40, cut=64, neck=[(y, 62, 67) for y in range(45, 53)], rules=[
        ("*", "-", 0, 49), ("5b3b28", "-", 50, 51), ("7a6252 3a2a20", "-", 50, 52), ("5c4a40", "L", 62, 73), ("5c4a40", "S", 74, 87),
        ("*", "L", 50, 61, 0, 61), ("5b3b28 7d5638", "G", 66, 68, 65), ("*", "T", 50, 65), ("5b3b28 3a2a20", "T", 66, 68),
        ("*", "C", 88, 93), ("*", "B", 94, 97), ("*", "P")]),
    "leather_apron": dict(src="ward_cooper", fit="man", front=71, brow=39, cut=64, neck=[(y, 60, 65) for y in range(44, 51)], rules=[
        ("*", "-", 0, 46), ("4a4440 3a2a20 c98c68 eab68c 5b3b28", "-", 47, 48), ("eab68c c98c68", "S"), ("6b6e42 4f5433", "T"),
        (LIGHT, "L", 47, 61), ("5b3b28", "P", 75, 85, 0, 58), ("9c7148", "A", 86, 87), ("5b3b28 3a2a20", "G", 62, 74),
        ("*", "B", 92, 97), ("4a4440 7d6b58", "C", 86, 91), ("*", "A")]),
    "lean_vest": dict(src="ward_cooper_helper", fit="man", front=70, brow=37, cut=62, neck=[(y, 60, 64) for y in range(43, 51)], rules=[
        ("*", "-", 0, 47), ("eab68c c98c68", "S"), ("9a5f47", "S"), (LIGHT, "L", 48, 62), ("a0703f 8a5e36", "G", 57, 67),
        ("*", "B", 92, 97), ("9e8b72", "X", 80, 91), ("475470 5c6b84", "P"), ("*", "A", 68, 82, 60), ("*", "T")]),
    "work_apron": dict(src="ward_foundry_1", fit="man", front=71, brow=41, cut=62, neck=[(y, 61, 65) for y in range(47, 53)], rules=[
        ("*", "-", 0, 48), ("2a1d19", "-", 49, 49), ("c98c68 9a5f47", "S"), ("7f756b 655c55", "L", 49, 62), ("c9bba0 a3957f", "X"),
        ("4a4440", "P", 85, 89), ("*", "B", 89, 97), ("*", "A")]),
    "stout_apron": dict(src="ward_foundry_2", fit="woman", front=70, brow=43, cut=62, neck=[(y, 61, 67) for y in range(47, 53)], rules=[
        ("*", "-", 0, 48), ("c98c68", "-", 49, 50, 68), ("c98c68", "S"), ("9a5f47", "S", 49, 66), ("7e3a30 9e4d3d", "F"), ("7f756b 655c55 a3957f 4a4440", "L", 49, 66),
        ("c9bba0 a3957f 9a5f47", "X"), ("4a4440", "P", 88, 91), ("*", "B", 89, 97), ("*", "A")]),
    "matron": dict(src="ward_goodwife", fit="woman", front=70, brow=43, cut=66, neck=[(y, 61, 66) for y in range(48, 54)], rules=[
        ("*", "-", 0, 48), (LIGHT, "-", 49, 50), ("eab68c c98c68", "-", 49, 50, 69), ("eab68c c98c68", "S"), ("7e3a30", "T", 0, 69), ("9e4d3d", "T"),
        (LIGHT + " 7d6b58", "L", 51, 67), ("*", "B", 93, 97), ("9c7148 7d5638", "A"), ("*", "K")]),
    "bent_gown": dict(src="ward_laundress", fit="woman", front=74, brow=41, cut=60, neck=[(y, 62, 68) for y in range(46, 52)], rules=[
        ("*", "-", 0, 47), ("7d5638", "-", 48, 50), ("eab68c c98c68 d98f73 b56a52", "S"), ("9a5f47", "S", 0, 93),
        ("5f6a70 454c52", "T"), (LIGHT + " 9c7148", "L", 49, 61), ("9e8b72 9c7148", "A", 62, 67), ("*", "B", 93, 97),
        ("7d5638 5b3b28", "K", 0, 92, 0, 61), ("*", "X", 82, 92, 0, 59), ("*", "A")]),
    "baker": dict(src="ward_oven_woman", fit="woman", front=70, brow=42, cut=64, neck=[(y, 61, 66) for y in range(48, 54)], rules=[
        ("*", "-", 0, 48), ("eab68c c98c68 9a5f47", "S"), ("dccba6", "S", 66, 73, 0, 61), (LIGHT, "L", 49, 62), ("a07a3c 7f5e2e", "T"),
        ("7d5638", "T", 59, 61), ("7d5638", "G", 62, 65), ("*", "B", 94, 97), ("655c55 7f756b", "C"), ("dccba6 c2b094", "A"), ("*", "K")]),
    "cowled_porter": dict(src="ward_porter", fit="man", front=73, brow=36, cut=64, neck=[(y, 62, 68) for y in range(41, 48)], rules=[
        ("*", "-", 0, 45), ("c98c68 9a5f47", "S"), ("dccba6", "L", 50, 59), ("b9a788 a0906f 9e8b72", "L", 57, 60, 54, 64),
        ("7d5638", "G", 49, 52), ("a07a3c 7f5e2e", "T"), ("b9a788 a0906f 9e8b72 7d6b58", "F", 46, 63), ("7d5638 5b3b28", "G", 53, 72),
        ("3a2a20", "S", 61, 66), ("*", "C", 86, 93), ("*", "B", 93, 97), ("*", "P")]),
    "sash_seller": dict(src="ward_stallholder", fit="man", front=70, brow=41, cut=64, neck=[(y, 61, 65) for y in range(47, 54)], rules=[
        ("*", "-", 0, 48), ("5b3b28", "-", 49, 51), ("eab68c c98c68", "-", 49, 49, 68), ("eab68c c98c68", "S"), ("9e4d3d 7e3a30", "T", 0, 77),
        (LIGHT, "L", 49, 62), ("655c55 4a4440", "S", 63, 66), ("5b3b28 9c7148 7d5638", "G", 62, 79), (LIGHT + " 7d6b58 3a2a20", "G", 62, 77),
        ("*", "B", 90, 97), ("9e8b72", "X", 80, 88), ("*", "P")]),
    "bare_arm": dict(src="ward_tanner", fit="man", front=75, brow=40, cut=64, neck=[(y, 63, 70) for y in range(45, 53)], rules=[
        ("*", "-", 0, 46), ("5b3b28 4a3228 38261f", "-", 47, 50), ("c98c68 eab68c 9a5f47 7c4c34", "-", 47, 51, 69), ("dccba6 9e8b72", "-", 47, 50, 70),
        ("eab68c c98c68 9a5f47", "S"), ("7c4c34", "S", 60, 80, 0, 58), (LIGHT + " 7d6b58", "L", 47, 66), ("*", "K", 88, 90, 0, 59),
        ("7d6b58 9e8b72", "K", 88, 90), ("*", "B", 92, 97), ("*", "A")]),
    "old_stoop": dict(src="ward_washer", fit="woman", front=75, brow=42, cut=60, neck=[(y, 64, 69) for y in range(47, 54)], rules=[
        ("*", "-", 0, 48), ("eab68c c98c68 9a5f47", "-", 49, 52, 66), (LIGHT, "-", 49, 60), ("eab68c c98c68 d98f73", "S"), ("9a5f47", "S", 64, 93),
        ("9e8b72", "L", 61, 63), ("5f6a70 454c52", "K"), ("*", "B", 93, 97), ("dccba6", "X"), ("9e8b72 c2b094", "X", 78, 90, 0, 60),
        ("9e8b72 c2b094 655c55", "A"), ("*", "T")]),
    "child_cape": dict(src="ward_child", fit="child", front=70, brow=61, cut=75, neck=[(y, 62, 65) for y in range(66, 69)], rules=[
        ("*", "-", 0, 65), ("eab68c c98c68 9a5f47 5b3b28 3a2a20", "-", 66, 67), ("*", "-", 74, 97, 71, 74, "stick"), ("6b6e42 4f5433 8e8b54 383c27", "F", 66, 79),
        ("eab68c c98c68", "S"), ("c2b094", "G", 76, 82), ("*", "B", 95, 97), ("9e8b72 7d6b58 655c55 383c27", "C"), ("9c7148", "C", 94, 95, 62), ("*", "T")]),
    "child_smock": dict(src="ward_girl", fit="child", front=67, brow=61, cut=75, neck=[(y, 61, 64) for y in range(66, 70)], rules=[
        ("*", "-", 0, 67), ("5b3b28 3a2a20", "-", 68, 73, 0, 66), ("*", "-", 74, 97, 68, 74, "stick"), ("eab68c c98c68", "S"), ("6b6e42 4f5433 383c27", "K", 86, 91),
        ("6b6e42 4f5433 383c27", "L"), ("*", "B", 95, 97), ("*", "C", 91, 94), ("*", "T")]),
}

# Headwear and hair taken from the cast: rows from the top down to `last`, colours to leave out.
HEADS = {
    "kerchief": ("townsfolk_2", 71, 42, 51, {"c98c68": "-", "eab68c": "-", "bf8d4e": "H0", "9c7148": "H1", "7d5638": "H2"}, [(42, 68, 71), (43, 69, 71), (47, 0, 0)], "W", "woman"),
    "flat_cap": ("townsfolk_3", 74, 36, 43, {"9a5f47": "-", "6b5f58": "-", "744433": "-", "40352f": "-", "2a2b33": "W3", "2f2825": "H1"}, [(y, 68, 80) for y in range(36, 43)] + [(43, 0, 99)], "W", "man"),
    "red_kerchief": ("ward_carrier", 71, 38, 48, {"c98c68": "-", "eab68c": "-", "5b3b28": "H1", "7d5638": "H0", "3a2a20": "-", "7d6b58": "-"}, [(38, 67, 71)], "W", "woman"),
    "fringe": ("ward_cooper", 71, 39, 41, {"eab68c": "-", "c98c68": "-", "4a4440": "H2", "7d6b58": "H1", "9e8b72": "H0"}, [(39, 66, 80), (40, 66, 80)], "H", "man"),
    "capped_hair": ("ward_cooper_helper", 70, 37, 45, {"eab68c": "-", "c98c68": "-", "9a5f47": "-", "c39450": "H0", "b07e48": "H1"}, [(38, 66, 80), (39, 66, 80), (40, 66, 80), (41, 66, 80), (43, 63, 80)], "W", "man"),
    "headband": ("ward_foundry_1", 71, 41, 46, {"c98c68": "-", "9a5f47": "-", "4a3228": "-", "2a1d19": "H2", "5b3b28": "H1"}, [(42, 65, 80), (43, 65, 80), (44, 65, 80)], "W", "man"),
    "bun_low": ("ward_foundry_2", 70, 43, 48, {"c98c68": "-", "9a5f47": "-", "5b3b28": "H0", "4a3228": "H1", "38261f": "H2"}, [(43, 67, 80), (44, 62, 80), (45, 62, 80), (46, 62, 80), (47, 64, 80), (48, 61, 80)], "H", "woman"),
    "wrapped_coif": ("ward_goodwife", 70, 43, 48, {"eab68c": "-", "c98c68": "-", "5b3b28": "H1", "7d5638": "H0", "3a2a20": "-"}, [], "W", "woman"),
    "updo": ("ward_laundress", 74, 41, 45, {"eab68c": "-", "c98c68": "-", "c39450": "H0", "a0703f": "H1", "7d5638": "H2", "9a5f47": "H2", "5b3b28": "H3"}, [(41, 70, 80), (42, 65, 80), (43, 64, 80), (44, 64, 80), (45, 64, 80)], "H", "woman"),
    "round_coif": ("ward_oven_woman", 70, 42, 47, {"eab68c": "-", "c98c68": "-", "9a5f47": "-", "7d5638": "-", "3a2a20": "-", "9c7148": "-"}, [], "W", "woman"),
    "hood": ("ward_porter", 73, 36, 47, {"c98c68": "-", "9a5f47": "-", "7d5638": "-", "3a2a20": "-", "5b3b28": "-", "4a3e37": "-"}, [], "W", "man"),
    "feather_hat": ("ward_stallholder", 70, 41, 46, {"c98c68": "-", "eab68c": "-", "3a2a20": "W3", "5b3b28": "H1", "9c7148": "Y1", "c39450": "Y0", "7e3a30": "Y3", "7d5638": "Y2"}, [(42, 65, 75), (43, 59, 75), (44, 59, 75), (45, 58, 75), (46, 58, 75)], "W", "man"),
    "tied_back": ("ward_tanner", 75, 40, 45, {"c98c68": "-", "eab68c": "-", "9a5f47": "-", "9e8b72": "-", "dccba6": "-", "5b3b28": "H1", "4a3228": "H2", "38261f": "H3"}, [(40, 71, 80), (41, 71, 80), (42, 65, 80), (43, 66, 80), (44, 59, 80), (45, 59, 80)], "H", "any"),
    "long_coif": ("ward_washer", 75, 42, 54, {"eab68c": "-", "c98c68": "-", "655c55": "-", "3a2a20": "-", "5f6a70": "-", "7d5638": "-", "9a5f47": "-", "5b3b28": "-"}, [], "W", "woman"),
    "pointed_hood": ("ward_raker", 74, 44, 58, {"c98c68": "-", "eab68c": "-", "655c55": "-", "b56a52": "-", "dccba6": "-", "c2b094": "-", "9e8b72": "-"}, [(y, 68, 80) for y in range(50, 59)], "W", "man"),
    "child_hood": ("ward_child", 70, 61, 66, {"eab68c": "-", "c98c68": "-", "9a5f47": "-", "3a2a20": "-", "5f6a70": "-", "5b3b28": "-", "c39450": "H0"}, [(66, 63, 80)], "W", "child"),
    "child_coif": ("ward_girl", 67, 61, 69, {"eab68c": "-", "c98c68": "-", "3a2a20": "-", "383c27": "-", "5b3b28": "H1", "7d5638": "H0", "7f756b": "-", "6b6e42": "-", "4f5433": "-"}, [(61, 66, 80), (60, 67, 80), (68, 60, 80), (69, 58, 80), (67, 60, 80)], "W", "child"),
}


def luma(code: str) -> float:
    r, g, b = (int(code[i:i + 2], 16) for i in (0, 2, 4))
    return 0.3 * r + 0.59 * g + 0.11 * b


def read(source: str) -> dict:
    image = Image.open(NPCS / source / "stand_1.png").convert("RGBA")
    return {(x, y): "%02x%02x%02x" % image.getpixel((x, y))[:3]
            for y in range(image.height) for x in range(image.width) if image.getpixel((x, y))[3]}


def shades(cells: dict) -> dict:
    """{(x, y): (material, colour)} with each colour replaced by its place in that material, light to dark."""
    order = {}
    for material, colour in cells.values():
        order.setdefault(material, set()).add(colour)
    rank = {m: {c: i for i, c in enumerate(sorted(cs, key=luma, reverse=True))} for m, cs in order.items()}
    return {p: f"{m}{min(rank[m][c], 9)}" for p, (m, c) in cells.items()}


def save(path: Path, cells: dict, notes: dict) -> None:
    xs, ys = [p[0] for p in cells], [p[1] for p in cells]
    x0, y0 = min(xs), min(ys)
    lines = [f"{k}: {v}" for k, v in {**notes, "at": f"{x0} {y0}"}.items()] + [""]
    for y in range(y0, max(ys) + 1):
        lines.append("".join(cells.get((x, y), "..") for x in range(x0, max(xs) + 1)))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def cut_body(name: str, spec: dict) -> None:
    cells = {}
    for (x, y), colour in read(spec["src"]).items():
        for rule in spec["rules"]:
            colours, material, y0, y1, x0, x1 = (*rule[:2], *(*rule[2:6], *(0, 999, 0, 999)[len(rule[2:6]):]))
            if (colours == "*" or colour in colours.split()) and y0 <= y <= y1 and x0 <= x <= x1:
                if material != "-":
                    cells[x, y] = (material, colour)
                break
    neck = " ".join(f"{y},{a},{b}" for y, a, b in spec["neck"])
    save(HERE / "kit/bodies" / f"{name}.txt", shades(cells), {
        "source": spec["src"], "fit": spec["fit"], "front": spec["front"], "brow": spec["brow"], "breath": spec["cut"], "neck": neck})


def cut_head(name: str, spec: tuple) -> None:
    source, front, brow, last, special, holes, kind, fit = spec
    cells, fixed = {}, {}
    for (x, y), colour in read(source).items():
        if y > last or any(y == hy and a <= x <= b for hy, a, b in holes):
            continue
        use = special.get(colour)
        if use == "-":
            continue
        place = (x - front, y - brow)
        if use:
            fixed[place] = use
        else:
            cells[place] = (kind, colour)
    save(HERE / "kit/heads" / f"{name}.txt", {**shades(cells), **fixed}, {"source": source, "fit": fit})


if __name__ == "__main__":
    for body, body_spec in BODIES.items():
        cut_body(body, body_spec)
    for head, head_spec in HEADS.items():
        cut_head(head, head_spec)
    print(f"{len(BODIES)} bodies, {len(HEADS)} heads")
