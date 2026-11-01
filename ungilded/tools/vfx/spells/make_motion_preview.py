"""Make 30 fps review previews from fixed-60-fps rendered captures, sampled every two frames."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

parser = argparse.ArgumentParser()
parser.add_argument("captures", type=Path)
args = parser.parse_args()
side = "side" in args.captures.parts
crop = (790, 320, 1320, 760) if side else (575, 300, 1105, 740)
for spell in ["electric-arc", "void-warp", "ignition"]:
    files = sorted((args.captures / f"{spell}-motion").glob("*.png"))
    if not files:
        continue
    frames = [Image.open(file).convert("RGB").crop(crop) for file in files]
    atlas = Image.new("RGB", (265, 220 * len(frames)))
    for index, frame in enumerate(frames):
        atlas.paste(frame.resize((265, 220)), (0, index * 220))
    palette = atlas.quantize(colors=256)
    frames = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    frames[0].save(args.captures / f"{spell}-30fps.gif", save_all=True, append_images=frames[1:],
                   duration=[30, 30, 40] * (len(frames) // 3) + [30] * (len(frames) % 3),
                   loop=0, optimize=False, disposal=2)
    # Eight phases in the first half second, shown without downscaling the gameplay pixels.
    sheet = Image.new("RGB", (1590, 1404), "#181b23")
    draw = ImageDraw.Draw(sheet)
    for tile, tick in enumerate([0, 2, 4, 6, 10, 14, 18, 24, 32]):
        frame = Image.open(files[min(tick // 2, len(files) - 1)]).convert("RGB").crop(crop)
        x, y = tile % 3 * 530, tile // 3 * 468
        draw.text((x + 5, y + 5), f"{spell} {(tick + 1)/60:.3f}s", fill="white")
        sheet.paste(frame, (x, y + 28))
    sheet.save(args.captures / f"{spell}-motion-sheet.png")
