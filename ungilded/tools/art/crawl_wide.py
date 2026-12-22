"""Widen the crawl's landmark layers so the whole picture shows between the narration's bars.

The art is 320x180. Between the bars it shows at 4x, which is 1280 px of a 1920 px screen. Each
layer listed here gets PAD more columns on each side, made from its own columns, and is saved as
<name>_wide.png beside the source. The middle 320 columns are the source, unchanged.

Run: python tools/art/crawl_wide.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

CRAWL = Path(__file__).resolve().parents[2] / "assets" / "story" / "crawl"
PAD = 192


def bounce(columns: np.ndarray) -> np.ndarray:
    """PAD columns outward from the edge, reading `columns` forward, then back, and so on."""
    run = np.concatenate([columns, columns[:, ::-1]], axis=1)
    repeats = -(-PAD // run.shape[1])
    return np.tile(run, (1, repeats, 1))[:, :PAD]


def mirror(art, side, width):
    """The `width` columns nearest the edge, reflected outward."""
    return bounce(art[:, :width] if side == "left" else art[:, ::-1][:, :width])


def wrap(art, side, width):
    """The art again, as if it tiled. `width` is not used."""
    return art[:, ::-1][:, :PAD] if side == "left" else art[:, :PAD]


# layer: (left fill, columns), (right fill, columns). Widths stop short of anything that must not
# show twice: the suns and the moon, the gates, the keep.
LAYERS = {
    "mbg8/layer1.png": ((mirror, PAD), (mirror, 85)),
    "mbg8/layer2.png": ((mirror, PAD), (wrap, 0)),
    "mbg2/layer6.png": ((mirror, 90), (mirror, 90)),
    "mbg1/layer4.png": ((mirror, 90), (mirror, 90)),
    "slum/stars.png": ((mirror, 100), (mirror, 90)),
    "slum/capital.png": ((mirror, 120), (mirror, 60)),
    "slum/fore.png": ((mirror, 58), (mirror, 1)),
}


def main() -> None:
    for name, ((left, left_width), (right, right_width)) in LAYERS.items():
        source = CRAWL / name
        art = np.array(Image.open(source).convert("RGBA"))
        wide = np.concatenate([left(art, "left", left_width)[:, ::-1], art, right(art, "right", right_width)], axis=1)
        target = source.with_name(source.stem + "_wide.png")
        Image.fromarray(wide).save(target)
        print(target.relative_to(CRAWL), wide.shape[1], "x", wide.shape[0])


if __name__ == "__main__":
    main()
