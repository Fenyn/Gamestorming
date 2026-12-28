"""The homestead's own copy of the ward's timber atlas: the same stones, boards and shingles in clean warm colours, with straight
windows and doors drawn in. No soot and no moss. Every pixel comes from the ramps below.
  python tools/art/homestead/draw_house_atlas.py"""
import json
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
WARD = HERE.parent / "lower_ward/timber"
STONE = "4a4038 665a4e 81735f 9a8a73 b1a089 c6b69c d8caaf"
PLASTER = "cdb58c d9c49c e2d0ab e8d8b6 ede0c1 f1e6ca"
WOOD = "2f1c14 452a1c 5c3a25 744b2f 8c5e3a a47347 ba8a59"
DARK_WOOD = "281812 3a231a 4e3022 633f2b 784f36 8d6143"
ROOF = "54291f 6b3527 82432f 98523a ab6446 bd7a56 cd936d"
IRON = "1f2126 33363d 4a4e57 666b74"
RAMPS = [("stone", STONE), ("brick", STONE), ("boards", WOOD), ("clap", WOOD), ("dark_boards", DARK_WOOD), ("beam_dark", DARK_WOOD), ("beam_blue", DARK_WOOD),
         ("beam", WOOD), ("plaster", PLASTER), ("shingle", ROOF), ("slate", ROOF), ("clay", ROOF), ("iron", IRON), ("copper", ROOF), ("rim", IRON), ("edge", WOOD)]
GLASS_DAY, GLASS_SHINE, LEAD = "3b5568", "7f9fab", "33251d"
GLASS_LIT, GLASS_HOT, GLASS_DIM = "ffc25e", "ffe29a", "f09a3c"


def rgb(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def grade(image, box, ramp, calm=0.35):
    """calm: how much of the contrast goes."""
    ramp = [rgb(c) for c in ramp.split()]
    part = image.crop(box)
    pixels = list(part.get_flattened_data())
    light = sorted(0.3 * r + 0.55 * g + 0.15 * b for r, g, b, a in pixels if a > 127)
    if not light:
        return
    low, high = light[len(light) // 50], light[-1 - len(light) // 50]
    out = []
    for r, g, b, a in pixels:
        share = (0.3 * r + 0.55 * g + 0.15 * b - low) / max(1, high - low)
        share = 0.55 + (share - 0.55) * (1 - calm)
        out.append(ramp[min(len(ramp) - 1, max(0, int(share * len(ramp))))] if a > 127 else (0, 0, 0, 0))
    part.putdata(out)
    image.paste(part, box)


def rect(image, x, y, w, h, code):
    image.paste(rgb(code), (x, y, x + w, y + h))


def pane(image, x, y, w, h, lit):
    """A window of small square panes in a wood frame, 4 pixels thick."""
    wood = WOOD.split()
    rect(image, x, y, w, h, wood[1])
    rect(image, x + 1, y + 1, w - 2, h - 2, wood[4])
    rect(image, x + 1, y + 1, w - 2, 1, wood[6])
    rect(image, x + 1, y + h - 3, w - 2, 2, wood[3])
    x, y, w, h = x + 4, y + 4, w - 8, h - 8
    for j in range(h):
        for i in range(w):
            lead = i % 10 == 9 and i < w - 2 or j % 11 == 10 and j < h - 2 or i in (w // 2 - 1, w // 2)
            if lit:
                away = abs(i - w / 2) / w + abs(j - h * 0.6) / h
                code = GLASS_HOT if away < 0.28 else GLASS_LIT if away < 0.62 else GLASS_DIM
            else:
                code = GLASS_SHINE if (i + j) % 23 in (3, 4, 5, 8) and j < h * 0.7 else GLASS_DAY
            image.putpixel((x + i, y + j), rgb(LEAD if lead else code))


def shutter(image, x, y, w, h):
    green = "2f4a3a 3d6049 4d775b 60906f".split()
    rect(image, x, y, w, h, green[0])
    for i in range(3):
        a = x + 1 + i * (w - 2) // 3
        rect(image, a, y + 1, (w - 2) // 3 - 1, h - 2, green[2])
        rect(image, a, y + 1, 1, h - 2, green[3])
    for t in (h // 5, h * 4 // 5 - 3):
        rect(image, x + 1, y + t, w - 2, 4, green[1])
        rect(image, x + 1, y + t, w - 2, 1, green[3])


def door(image, x, y, w, h):
    wood, iron = WOOD.split(), IRON.split()
    rect(image, x, y, w, h, wood[0])
    boards = 5
    for i in range(boards):
        a, b = x + 2 + i * (w - 4) // boards, x + 2 + (i + 1) * (w - 4) // boards - 1
        rect(image, a, y + 2, b - a, h - 2, wood[3 + i % 2])
        rect(image, a, y + 2, 1, h - 2, wood[5])
        for j in range(y + 9 + i * 7, y + h - 6, 19):
            rect(image, a + 3, j, 1, 6, wood[2])
    for t in (12, h - 22):
        rect(image, x + 2, y + t, w - 14, 5, iron[1])
        rect(image, x + 2, y + t, w - 14, 1, iron[3])
        for i in range(x + 6, x + w - 14, 9):
            rect(image, i, y + t + 2, 2, 2, iron[3])
    rect(image, x + w - 12, y + h // 2, 5, 7, iron[0])
    rect(image, x + w - 11, y + h // 2 + 1, 3, 3, iron[3])


def main():
    image = Image.open(WARD / "atlas.png").convert("RGBA")
    regions = json.loads((WARD / "regions.json").read_text())
    done = set()
    for name, (x, y, w, h) in regions.items():
        if name.startswith("soot"):
            image.paste((0, 0, 0, 0), (x, y, x + w, y + h))
        ramp = next((r for start, r in RAMPS if name.startswith(start)), None)
        if ramp and w <= 128 and (x, y) not in done and not name.endswith(("_ab", "_bc")):
            done.add((x, y))
            grade(image, (x, y, x + w, y + h), ramp, 0.6 if ramp in (PLASTER, WOOD, DARK_WOOD) else 0.45)
    image.paste((0, 0, 0, 0), (0, 320, 192, 428))
    pane(image, 0, 320, 48, 60, False)
    pane(image, 50, 320, 48, 60, True)
    shutter(image, 100, 320, 24, 60)
    door(image, 126, 320, 62, 104)
    for i, code in enumerate("8f2323 b0302a c8443a b0302a".split()):
        rect(image, 100 + i * 5, 384, 5, 16, code)
    for x, codes in ((100, "e6d6b0 dcc9a0 e6d6b0"), (112, "8f3a30 9c4438 8f3a30")):
        for i, code in enumerate(codes.split()): rect(image, x + i * 4, 402, 4, 20, code)
    regions |= {"cloth_pale": [100, 402, 12, 20], "cloth_red": [112, 402, 12, 20]}
    regions |= {"apple": [100, 384, 20, 16], "window": [0, 320, 48, 60], "window_lit": [54, 324, 40, 52], "shutter": [100, 320, 24, 60], "house_door": [126, 320, 62, 104]}
    image.save(HERE / "house_atlas.png")
    (HERE / "house_regions.json").write_text(json.dumps(regions), encoding="utf-8", newline="\n")


main()
