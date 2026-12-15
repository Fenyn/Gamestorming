"""Writes the white and orange copy of the Kenney Factory Kit colour atlas.

The atlas is 16 swatch columns by 4 rows. Each swatch cell holds a flat colour or a vertical
gradient. Every cell maps to one new colour by its mean, and the pixels inside keep their
brightness relative to that mean, so gradients survive.

Run: python tools/assets/recolor_factory_atlas.py
"""
import colorsys
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "..", "..", "assets", "models", "kenney", "factory-kit", "Textures")
SRC = os.path.join(TEX, "colormap.png")
DST = os.path.join(TEX, "colormap_white_orange.png")

CELL_W = 32
CELL_H = 128

ORANGE_HUE = 24.0 / 360.0


def lum(rgb):
    return (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255.0


def target_for(mean):
    """Return the new mean colour (0-255 floats) for a swatch with this mean colour."""
    r, g, b = [c / 255.0 for c in mean]
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    hd = h * 360.0
    if s < 0.12:
        return mean
    if 180.0 <= hd <= 300.0:
        if v >= 0.5:
            grey = 140.0 + (min(v, 0.72) - 0.5) / 0.22 * 88.0
            return (grey, grey, grey * 1.01)
        grey = lum(mean) * 255.0 * 0.85
        return (grey, grey, grey)
    # warm, green, teal and pink swatches all become the orange accent
    if s < 0.5 and (hd < 60.0 or hd > 330.0):
        return mean
    nv = max(v, 0.62)
    rr, gg, bb = colorsys.hsv_to_rgb(ORANGE_HUE, 0.85, min(nv, 1.0))
    return (rr * 255.0, gg * 255.0, bb * 255.0)


def main():
    img = Image.open(SRC).convert("RGBA")
    out = img.copy()
    px_in = img.load()
    px_out = out.load()
    for row in range(4):
        for col in range(16):
            x0 = col * CELL_W
            y0 = row * CELL_H
            cells = [px_in[x, y] for x in range(x0, x0 + CELL_W) for y in range(y0, y0 + CELL_H)]
            if all(c[:3] == (0, 0, 0) for c in cells):
                continue
            mean = tuple(sum(c[i] for c in cells) / len(cells) for i in range(3))
            tgt = target_for(mean)
            mean_l = max(lum(mean), 0.001)
            for x in range(x0, x0 + CELL_W):
                for y in range(y0, y0 + CELL_H):
                    p = px_in[x, y]
                    k = lum(p) / mean_l
                    px_out[x, y] = (
                        int(max(0, min(255, tgt[0] * k))),
                        int(max(0, min(255, tgt[1] * k))),
                        int(max(0, min(255, tgt[2] * k))),
                        p[3],
                    )
    out.save(DST)
    print("wrote", DST)


KAY_SRC = os.path.join(HERE, "..", "..", "assets", "models", "kaykit", "spacebits_texture.png")
KAY_DST = os.path.join(HERE, "..", "..", "assets", "models", "kaykit", "spacebits_texture_orange.png")


def recolor_kaykit():
    """The KayKit atlas is already white and orange. Its one red swatch (column 4, row 1 of an 8 by 8 grid
    of 128 px cells) becomes orange so the drill legs and lander tanks match the other machines."""
    img = Image.open(KAY_SRC).convert("RGBA")
    px = img.load()
    for x in range(512, 640):
        for y in range(256, 512):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            rr, gg, bb = colorsys.hsv_to_rgb(ORANGE_HUE, min(1.0, s * 0.95), min(1.0, v * 1.05))
            px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    img.save(KAY_DST)
    print("wrote", KAY_DST)


if __name__ == "__main__":
    main()
    recolor_kaykit()
