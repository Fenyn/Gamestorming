"""Draw a bird's-eye map of every painted field screen, one panel per floor, from the text
pictures and the plan's offsets.

    python tools/world/draw_map.py            writes design/world/sewer_map.png
    python tools/world/draw_map.py out.png    writes elsewhere

Offsets and floors come from the plan table in design/world/sewer.md (the same rows the plan
spike reads). Tiles: wall, floor, channel, sludge, bridge, pillar, ramps; letters are exits,
digits are story spots (their beat ids are printed beside the screen), chests and props are
drawn as symbols, torches as orange dots, roamers as an R on the home tile inside an outline of
the wander box. Climb links are drawn as a label at both ends.
"""
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SCREENS = ROOT / "assets" / "world" / "screens"
PLAN = ROOT / "design" / "world" / "sewer.md"
OUT = ROOT / "design" / "world" / "sewer_map.png"

TILE = 14
GUTTER = 60
PANEL_GAP = 90
LABEL_W = 330

COLOURS = {
    "#": (58, 58, 68),
    ".": (142, 132, 118),
    "~": (52, 112, 110),
    "%": (108, 92, 48),
    "=": (160, 128, 74),
    "P": (84, 84, 100),
    "^": (170, 160, 112),
    "v": (170, 160, 112),
    "<": (170, 160, 112),
    ">": (170, 160, 112),
    " ": (18, 18, 20),
}
RAMP_ARROWS = {"^": "↑", "v": "↓", "<": "←", ">": "→"}
PROP_SYMBOLS = {"skeleton": "K", "sigil": "S", "sluice": "L", "grate": "G", "chest": "C"}
ROAMER_COLOURS = {"first": (150, 230, 120), "rats": (240, 200, 70), "deep": (240, 90, 200)}
DEFAULT_ROAM_RANGE = 3


def load_font(size):
    for name in ("segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def parse_picture(path):
    text = path.read_text(encoding="utf-8")
    head, _, body = text.partition("\n\n")
    headers = {}
    exits, spots, torches, props, roamers = [], [], [], [], []
    for line in head.splitlines():
        key, _, value = line.partition(":")
        value = value.strip()
        if key == "exit":
            m = re.match(r"(\w) -> ([\w:]+)( stairs)?", value)
            exits.append((m.group(1), m.group(2), bool(m.group(3))))
        elif key == "spot":
            parts = value.split()
            size = parts[3] if len(parts) > 3 else "1x1"
            spots.append((parts[0], parts[1], parts[2], size))
        elif key == "torch":
            x, y, face, h = value.split()
            torches.append((int(x), int(y), face))
        elif key == "prop":
            parts = value.split()
            props.append((int(parts[0]), int(parts[1]), parts[2]))
        elif key == "roam":
            parts = value.split()
            reach = int(parts[3]) if len(parts) > 3 else DEFAULT_ROAM_RANGE
            roamers.append((int(parts[0]), int(parts[1]), parts[2], reach))
        else:
            headers[key.strip()] = value
    rows = body.split("\n\n")[0].splitlines()
    rows = [r for r in rows if r]
    return headers, rows, exits, spots, torches, props, roamers


def parse_plan():
    placements = {}
    for line in PLAN.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\|\s*(S\d)\s[^|]*\|\s*(\d+)x(\d+)\s*\|\s*\((−|-)?(\d+),\s*(\d+)\)\s*\|\s*(−|-)?(\d+)\s*\|", line)
        if not m:
            continue
        sx = -int(m.group(5)) if m.group(4) else int(m.group(5))
        sy = int(m.group(6))
        floor = -int(m.group(8)) if m.group(7) else int(m.group(8))
        placements[m.group(1).lower()] = ((sx, sy), floor)
    return placements


def screen_for_plan_id(plan_id):
    for path in SCREENS.glob(f"{plan_id}_*.txt"):
        return path
    return None


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else OUT
    plan = parse_plan()
    screens = []
    for plan_id, (offset, floor) in plan.items():
        path = screen_for_plan_id(plan_id)
        if path is None:
            continue
        headers, rows, exits, spots, torches, props, roamers = parse_picture(path)
        screens.append(dict(id=path.stem, plan=plan_id.upper(), offset=offset, floor=floor, rows=rows,
                            exits=exits, spots=spots, torches=torches, props=props, roamers=roamers,
                            yaw=headers.get("yaw", "45")))
    floors = sorted({s["floor"] for s in screens}, reverse=True)
    min_x = min(s["offset"][0] for s in screens)
    max_x = max(s["offset"][0] + len(s["rows"][0]) for s in screens)
    min_y = min(s["offset"][1] for s in screens)
    max_y = max(s["offset"][1] + len(s["rows"]) for s in screens)
    panel_w = (max_x - min_x) * TILE
    panel_h = (max_y - min_y) * TILE
    width = GUTTER * 2 + panel_w + LABEL_W
    height = GUTTER + len(floors) * (panel_h + PANEL_GAP) + GUTTER
    image = Image.new("RGB", (width, height), (14, 14, 16))
    draw = ImageDraw.Draw(image)
    font = load_font(12)
    big = load_font(18)
    small = load_font(10)

    def world_to_px(floor_index, x, y):
        px = GUTTER + (x - min_x) * TILE
        py = GUTTER + floor_index * (panel_h + PANEL_GAP) + (y - min_y) * TILE + 30
        return px, py

    for fi, floor in enumerate(floors):
        top = GUTTER + fi * (panel_h + PANEL_GAP)
        draw.text((GUTTER, top), f"Floor {floor:+d}" if floor else "Floor 0", fill=(230, 220, 200), font=big)
        draw.rectangle([GUTTER - 4, top + 26, GUTTER + panel_w + 4, top + 30 + panel_h + 4], outline=(60, 60, 70))
        notes_y = top + 30
        for s in [s for s in screens if s["floor"] == floor]:
            ox, oy = s["offset"]
            for y, row in enumerate(s["rows"]):
                for x, ch in enumerate(row):
                    px, py = world_to_px(fi, ox + x, oy + y)
                    key = ch if ch in COLOURS else "."
                    draw.rectangle([px, py, px + TILE - 1, py + TILE - 1], fill=COLOURS[key])
                    if ch in RAMP_ARROWS:
                        draw.text((px + 2, py - 1), RAMP_ARROWS[ch], fill=(40, 30, 20), font=small)
                    elif ch.isalpha() and ch != "P":
                        draw.text((px + 3, py), ch, fill=(255, 240, 160), font=font)
                    elif ch.isdigit():
                        draw.text((px + 3, py), ch, fill=(255, 120, 120), font=font)
            for x, y, face in s["torches"]:
                px, py = world_to_px(fi, ox + x, oy + y)
                draw.ellipse([px + 4, py + 4, px + TILE - 4, py + TILE - 4], fill=(255, 150, 40))
            for x, y, kind in s["props"]:
                px, py = world_to_px(fi, ox + x, oy + y)
                draw.text((px + 1, py - 2), PROP_SYMBOLS.get(kind, "?"), fill=(230, 230, 230), font=font)
            for digit, kind, beat, size in s["spots"]:
                if kind == "chest":
                    for y, row in enumerate(s["rows"]):
                        x = row.find(digit)
                        if x >= 0:
                            px, py = world_to_px(fi, ox + x, oy + y)
                            draw.text((px + 1, py - 2), PROP_SYMBOLS["chest"], fill=(255, 210, 90), font=font)
            for x, y, table, reach in s["roamers"]:
                colour = ROAMER_COLOURS.get(table, (230, 230, 230))
                left, top_px = world_to_px(fi, ox + x - reach, oy + y - reach)
                right, bottom = world_to_px(fi, ox + x + reach + 1, oy + y + reach + 1)
                draw.rectangle([left, top_px, right - 1, bottom - 1], outline=colour)
                px, py = world_to_px(fi, ox + x, oy + y)
                draw.text((px + 3, py), "R", fill=colour, font=font)
            px, py = world_to_px(fi, ox, oy)
            draw.text((px, py - 14), f"{s['plan']} {s['id']}  yaw {s['yaw']}", fill=(200, 200, 210), font=small)
            lines = []
            for letter, target, stairs in s["exits"]:
                kind = "stairs" if stairs else ("way out" if target == "title" else "")
                lines.append(f"{letter} -> {target} {kind}".rstrip())
            for digit, kind, beat, size in s["spots"]:
                if kind != "chest":
                    lines.append(f"{digit} {kind} {beat} {size if size != '1x1' else ''}".rstrip())
            for x, y, table, reach in s["roamers"]:
                lines.append(f"R {table} at ({x}, {y}), range {reach}")
            label_x = GUTTER + panel_w + 20
            draw.text((label_x, notes_y), f"{s['plan']} {s['id']}", fill=(230, 220, 200), font=font)
            notes_y += 15
            for line in lines:
                draw.text((label_x + 8, notes_y), line, fill=(170, 170, 180), font=small)
                notes_y += 12
            notes_y += 6
    legend_y = height - GUTTER + 6
    legend = [("#", "wall"), (".", "floor"), ("~", "channel"), ("%", "sludge"), ("=", "plank"), ("P", "pillar"), ("^", "ramp")]
    lx = GUTTER
    for key, name in legend:
        draw.rectangle([lx, legend_y, lx + TILE, legend_y + TILE], fill=COLOURS[key])
        draw.text((lx + TILE + 4, legend_y), name, fill=(200, 200, 210), font=small)
        lx += 90
    draw.ellipse([lx + 3, legend_y + 3, lx + TILE - 3, legend_y + TILE - 3], fill=(255, 150, 40))
    draw.text((lx + TILE + 4, legend_y), "torch", fill=(200, 200, 210), font=small)
    lx += 90
    draw.text((lx, legend_y - 2), "C chest  K skeleton  S sigil  L sluice lever  G grate   yellow letters: exits, red digits: story spots",
              fill=(200, 200, 210), font=small)
    lx = GUTTER
    draw.text((lx, legend_y + 18), "R roamer home, outline its wander box:", fill=(200, 200, 210), font=small)
    lx += 210
    for table, colour in ROAMER_COLOURS.items():
        draw.text((lx, legend_y + 18), table, fill=colour, font=small)
        lx += 50
    out.parent.mkdir(parents=True, exist_ok=True)
    image.save(out)
    print(f"wrote {out} ({width}x{height})")


if __name__ == "__main__":
    main()
