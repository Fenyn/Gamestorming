"""Compare the three reference-study spells at game scale and in a fixed board crop."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

parser = argparse.ArgumentParser()
parser.add_argument("captures", type=Path)
args = parser.parse_args()
spells = ["electric-arc", "void-warp", "ignition"]
times = [0.03, 0.08, 0.16, 0.26, 0.40, 0.60, 0.85, 1.10, 1.50, 1.95]
overview = Image.new("RGB", (1600, 990), "#181b23")
draw = ImageDraw.Draw(overview)
for row, spell in enumerate(spells):
    originals = [Image.open(args.captures / f"{spell}-{time:.2f}.png").convert("RGB") for time in times]
    crops = [frame.crop((580, 330, 1050, 740)) for frame in originals]
    for close, frames in [(True, crops), (False, originals)]:
        sheet = Image.new("RGB", (1600, 620), "#181b23")
        labels = ImageDraw.Draw(sheet)
        for index, frame in enumerate(frames):
            x, y = index % 5 * 320, index // 5 * 310
            labels.text((x + 6, y + 6), f"{spell} {times[index]:.2f}s", fill="white")
            sheet.paste(ImageOps.contain(frame, (320, 280)), (x, y + 24))
        sheet.save(args.captures / f"{spell}-{'close' if close else 'game'}.png")
    for col, index in enumerate([1, 2, 3, 4, 5]):
        x, y = col * 320, row * 330
        draw.text((x + 6, y + 6), f"{spell} {times[index]:.2f}s", fill="white")
        overview.paste(ImageOps.contain(crops[index], (320, 280)), (x, y + 24))
    # Temporal preview uses the capture intervals, not an invented uniform playback rate.
    atlas = Image.new("RGB", (470, 410 * len(crops)))
    for index, frame in enumerate(crops):
        atlas.paste(frame, (0, index * 410))
    palette = atlas.resize((235, 205 * len(crops))).quantize(colors=256)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in crops]
    durations = [round((times[i + 1] - times[i]) * 1000) for i in range(len(times) - 1)] + [600]
    indexed[0].save(args.captures / f"{spell}.gif", save_all=True, append_images=indexed[1:],
                    duration=durations, loop=0, disposal=2, optimize=False)
overview.save(args.captures / "overview.png")
