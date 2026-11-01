"""Temporal sheets and looping previews from the fixed-camera layered spell capture."""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

parser = argparse.ArgumentParser()
parser.add_argument("captures", type=Path)
args = parser.parse_args()
spells = ["ignition", "electric-arc", "haunting-hymn", "breathe-fire", "concordant-choir", "grim-tendrils"]
times = [0.03, 0.08, 0.16, 0.26, 0.40, 0.60, 0.85, 1.10, 1.50, 1.95]
crop = (430, 170, 1230, 770)
overview = Image.new("RGB", (1500, 810), (24, 26, 34))
overview_draw = ImageDraw.Draw(overview)
for row, spell in enumerate(spells):
    originals = [Image.open(args.captures / f"{spell}-{time:.2f}.png").convert("RGB") for time in times]
    frames = [frame.crop(crop) for frame in originals]
    for close in [False, True]:
        height = 240 if close else 180
        sheet = Image.new("RGB", (1600, 2 * (height + 24)), (24, 26, 34))
        draw = ImageDraw.Draw(sheet)
        for index, frame in enumerate(frames if close else originals):
            x, y = index % 5 * 320, index // 5 * (height + 24)
            draw.text((x + 8, y + 5), f"{spell}  {times[index]:.2f}s", fill="white")
            sheet.paste(ImageOps.contain(frame, (320, height)), (x, y + 24))
        sheet.save(args.captures / f"{spell}-{'close' if close else 'game'}-sheet.png")
    peak = frames[2 if spell == "electric-arc" else 4]
    x, y = row % 3 * 500, row // 3 * 405
    overview_draw.text((x + 8, y + 7), spell, fill="white")
    overview.paste(ImageOps.contain(peak, (500, 375)), (x, y + 30))
    # Use one palette for the complete animation so a static background does not flicker.
    atlas = Image.new("RGB", (800, 600 * len(frames)))
    for index, frame in enumerate(frames):
        atlas.paste(frame, (0, index * 600))
    palette = atlas.resize((400, 300 * len(frames))).quantize(colors=256)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    durations = [round((times[index + 1] - times[index]) * 1000) for index in range(len(times) - 1)] + [800]
    indexed[0].save(args.captures / f"{spell}.gif", save_all=True, append_images=indexed[1:],
                    duration=durations, loop=0, disposal=2, optimize=False)
overview.save(args.captures / "overview.png")
