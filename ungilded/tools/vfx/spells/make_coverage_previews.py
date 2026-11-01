"""Make fixed-board native-pixel sheets and 30 fps previews of rendered coverage casts."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

parser = argparse.ArgumentParser()
parser.add_argument('captures', type=Path)
args = parser.parse_args()
for directory in sorted(args.captures.glob('*-motion')):
    spell = directory.name.removesuffix('-motion')
    files = sorted(directory.glob('*.png'))
    crop = (650, 260, 1250, 760) if 'side' in args.captures.parts else (550, 270, 1150, 770)
    frames = [Image.open(file).convert('RGB').crop(crop) for file in files]
    atlas = Image.new('RGB', (300, 250 * len(frames)))
    for index, frame in enumerate(frames):
        atlas.paste(frame.resize((300, 250)), (0, index * 250))
    palette = atlas.quantize(colors=256)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    indexed[0].save(args.captures / f'{spell}-30fps.gif', save_all=True, append_images=indexed[1:],
                    duration=[30, 30, 40] * (len(indexed) // 3) + [30] * (len(indexed) % 3),
                    loop=0, optimize=False, disposal=2)
    sheet = Image.new('RGB', (1800, 1584), '#181b23')
    labels = ImageDraw.Draw(sheet)
    for tile, tick in enumerate([0, 4, 10, 16, 24, 36, 50, 66, 90]):
        frame = frames[min(tick // 2, len(frames) - 1)]
        px, py = tile % 3 * 600, tile // 3 * 528
        labels.text((px + 5, py + 5), f'{spell} {(tick + 1)/60:.3f}s', fill='white')
        sheet.paste(frame, (px, py + 28))
    sheet.save(args.captures / f'{spell}-motion-sheet.png')
    whole = Image.new('RGB', (1600, 1896), '#181b23')
    labels = ImageDraw.Draw(whole)
    for tile, tick in enumerate([4, 10, 16, 24, 36, 50, 66, 90]):
        frame = Image.open(files[min(tick // 2, len(files) - 1)]).convert('RGB')
        px, py = tile % 2 * 800, tile // 2 * 474
        labels.text((px + 5, py + 5), f'{spell} {(tick + 1)/60:.3f}s', fill='white')
        whole.paste(ImageOps.contain(frame, (800, 450)), (px, py + 24))
    whole.save(args.captures / f'{spell}-game-sheet.png')
