"""Crop the hand torch the combat sprites hold (scenes/combat/hand_lantern.tscn, HandLantern).

Source: Winlu's Fantasy Dungeon decoration sheet, the side-view wall torch (three flicker frames).
Each frame stacks crop bands of the sheet's own rows: the flame and the head, then the plain stick
above the wall bracket repeated, masked to the stick's columns, so the bracket and wall plate never
show and the hand holds a plain stick. The sheet's soft glow (alpha below 200) is cleared as in
import_sewer.py, because the torch's own light replaces it. No pixel is drawn. A fourth
frame is the first with its flame taken out: flame pixels inside the head turn to the torch's own dark
brown, and the rest are cleared.

    python tools/art/import_hand_torch.py

Output: assets/sprites/decor/hand_torch.png, the four frames side by side (18 x 29 each).
"""
import pathlib
import sys

from PIL import Image

PROJECT = pathlib.Path(__file__).resolve().parents[2]
SHEET = pathlib.Path("F:/UnityNVME/Art/Sprites/Winlu/Winlu Fantasy Dungeon/characters/!Decoration.png")
OUT = PROJECT / "assets/sprites/decor/hand_torch.png"

FRAME_CELLS = (432, 480, 528)  # sheet x of each frame's cell, row at y 192
FRAME_SHIFT = (0, 1, 0)  # the second frame sits one pixel right in its cell
LEFT, TOP, WIDTH, SOURCE_HEIGHT = 31, 22, 18, 32  # crop inside the cell
HEAD_END = 20  # source rows above this are the flame and head
STICK = (20, 23)  # source rows [start, end) of plain stick, above the bracket
STICK_REPEATS = 3
STICK_COLUMNS = (8, 13)  # crop columns [start, end) of the stick; the wall plate lies right of it
BANDS = ((0, HEAD_END),) + (STICK,) * STICK_REPEATS
HEIGHT = sum(end - start for start, end in BANDS)
ALPHA_FLOOR = 200
MOUTH = 12  # rows from here down are inside the head
RIM_BACK = (7, 14)  # columns [start, end) over the mouth, where the flame left scraps of the far rim
CHAR = (0x40, 0x32, 0x22, 255)  # the stick's darkest brown


def crop_frame(sheet, cell_x, shift):
    x0, y0 = cell_x + LEFT + shift, 192 + TOP
    source = sheet.crop((x0, y0, x0 + WIDTH, y0 + SOURCE_HEIGHT)).convert("RGBA")
    frame = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    row = 0
    for start, end in BANDS:
        frame.paste(source.crop((0, start, WIDTH, end)), (0, row))
        row += end - start
    px = frame.load()
    for y in range(HEIGHT):
        for x in range(WIDTH):
            off_stick = y >= HEAD_END and not STICK_COLUMNS[0] <= x < STICK_COLUMNS[1]
            if px[x, y][3] < ALPHA_FLOOR or off_stick:
                px[x, y] = (0, 0, 0, 0)
    return frame


def put_out(frame):
    out = frame.copy()
    px = out.load()
    for y in range(HEAD_END):
        for x in range(WIDTH):
            r, g, b, a = px[x, y]
            if y < MOUTH and RIM_BACK[0] <= x < RIM_BACK[1]:
                px[x, y] = (0, 0, 0, 0)
            elif a and r > 0xE0 and b < 0x90:
                px[x, y] = CHAR if y >= MOUTH else (0, 0, 0, 0)
    return out


def main():
    sheet = Image.open(SHEET).convert("RGBA")
    strip = Image.new("RGBA", (WIDTH * (len(FRAME_CELLS) + 1), HEIGHT), (0, 0, 0, 0))
    for i, (cell_x, shift) in enumerate(zip(FRAME_CELLS, FRAME_SHIFT)):
        frame = crop_frame(sheet, cell_x, shift)
        box = frame.split()[3].getbbox()
        if box is None:
            sys.exit(f"frame {i} is empty")
        if box[0] == 0 or box[1] == 0 or box[2] == WIDTH:
            sys.exit(f"frame {i} touches the crop edge: {box}")
        strip.paste(frame, (i * WIDTH, 0))
        if i == 0:
            strip.paste(put_out(frame), (len(FRAME_CELLS) * WIDTH, 0))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    strip.save(OUT)
    print(f"wrote {OUT} {strip.size}")


if __name__ == "__main__":
    main()
