"""Writes assets/materials/belt_chevron.png, the belt surface texture.

64 by 64 tile, two orange chevrons on dark grey. The v axis runs along the belt in the direction of travel,
so the chevrons point toward increasing v. A scroll shader can shift v later.

Run: python tools/assets/make_belt_texture.py
"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
DST = os.path.join(HERE, "..", "..", "assets", "materials", "belt_chevron.png")

BG = (46, 50, 58, 255)
EDGE = (62, 67, 77, 255)
ORANGE = (255, 138, 38, 255)


def main():
    img = Image.new("RGBA", (64, 64), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 2, 63], fill=EDGE)
    d.rectangle([61, 0, 63, 63], fill=EDGE)
    for y in (6, 38):
        d.polygon([(8, y), (32, y + 14), (56, y), (56, y + 9), (32, y + 23), (8, y + 9)], fill=ORANGE)
    os.makedirs(os.path.dirname(DST), exist_ok=True)
    img.save(DST)
    print("wrote", DST)


if __name__ == "__main__":
    main()
