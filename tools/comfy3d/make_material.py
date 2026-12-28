"""Make one tileable material (albedo, normal, ORM) tinted to a colour taken from the painting.

    python make_material.py oak     --source polyhaven:oak_veneer_02 --color "#c98a4b" --out mats
    python make_material.py oak     --source wood:painted  --color "#dba56a" --out mats
    python make_material.py brass   --source metal:cast    --color "#d9a63a" --rough 0.28 --out mats
    python make_material.py iron    --source metal:hammered --color "#4a4a50" --rough 0.55 --out mats

Writes <name>_albedo.png, <name>_normal.png (OpenGL, as Godot wants) and <name>_orm.png
(R occlusion, G roughness, B metallic), and adds the source to <out>/SOURCES.md.

Poly Haven textures are CC0. --contrast and --smooth pull a photo toward a painted look:
contrast scales the light and dark of the grain round the target colour, smooth removes photo noise.
Wood grain runs along U in every wood source used here; turn the UVs, not the texture.
Metals are generated here, because a clean metal is one colour with a roughness pattern.
"""

import argparse
import io
import json
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

UA = {"User-Agent": "asset-script/1.0"}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=90) as r:
        return r.read()


def polyhaven(asset, res):
    files = json.loads(get(f"https://api.polyhaven.com/files/{asset}"))

    def load(*names):
        for n in names:
            if n in files and res in files[n]:
                fmt = files[n][res]
                return Image.open(io.BytesIO(get(fmt.get("jpg", fmt.get("png"))["url"]))).convert("RGB")
        sys.exit(f"{asset} has none of {names} at {res}")

    arm = np.asarray(load("arm"), np.float32) / 255
    return load("Diffuse", "diffuse", "coll1"), load("nor_gl"), arm[..., 0], arm[..., 1]


def noise(size, cells, seed):
    """Smooth noise that repeats at the edges: random values on a coarse grid, resized with wrap."""
    g = np.random.default_rng(seed).random((cells, cells)).astype(np.float32)
    pad = 3
    big = Image.fromarray(np.pad(g, pad, mode="wrap")).resize(
        (int(size * (cells + 2 * pad) / cells),) * 2, Image.Resampling.BICUBIC)
    o = int(size * pad / cells)
    return np.asarray(big)[o:o + size, o:o + size]


def metal(kind, size):
    """Height and roughness variation for a clean metal."""
    fine, broad = noise(size, 128, 1), noise(size, 6, 2)
    if kind == "hammered":
        # Dents: distance to the nearest of a wrapped set of points.
        pts = np.random.default_rng(3).random((90, 2)) * size
        y, x = np.mgrid[0:size, 0:size].astype(np.float32)
        d = np.full((size, size), 1e9, np.float32)
        for px, py in pts:
            dx, dy = np.abs(x - px), np.abs(y - py)
            d = np.minimum(d, np.minimum(dx, size - dx) ** 2 + np.minimum(dy, size - dy) ** 2)
        height = np.sqrt(d) / (size / np.sqrt(90)) * 0.9 + fine * 0.03
    elif kind == "brushed":
        height = np.repeat(noise(size, 256, 4)[:, :1], size, 1) * 0.10 + fine * 0.02
    elif kind == "cast":
        height = noise(size, 24, 5) * 0.05 + fine * 0.02
    else:
        sys.exit(f"unknown metal {kind}: hammered, brushed or cast")
    return height, broad * 0.7 + fine * 0.3


def aniso(size, cu, cv, seed):
    """Wrapped noise with cu cells across and cv cells down, so it can stretch along the grain."""
    g = np.random.default_rng(seed).random((cv, cu)).astype(np.float32)
    pad = 3
    big = Image.fromarray(np.pad(g, pad, mode="wrap")).resize(
        (round(size * (cu + 2 * pad) / cu), round(size * (cv + 2 * pad) / cv)), Image.Resampling.BICUBIC)
    ox, oy = round(size * pad / cu), round(size * pad / cv)
    return np.asarray(big)[oy:oy + size, ox:ox + size]


def painted_wood(size):
    """Drawn-looking grain along U: a few dark lines that bend together, over soft bands.
    Returns shade (0 is the target colour, negative is darker) and height."""
    v = np.mgrid[0:size, 0:size][0].astype(np.float32) / size
    bend = aniso(size, 2, 3, 7) * 1.7 + aniso(size, 4, 9, 8) * 0.35
    rings = (v * 14 + bend) % 1.0
    ink = np.clip(1 - np.abs(rings - 0.5) / (0.035 + 0.05 * aniso(size, 7, 30, 9)), 0, 1)
    ink *= np.clip(aniso(size, 4, 14, 10) * 2.4 - 0.7, 0, 1)
    fibre = aniso(size, 10, 170, 11) - 0.5
    band = np.cos(rings * 2 * np.pi) * 0.5
    shade = band * 0.10 + fibre * 0.10 - ink * 0.42 + (aniso(size, 2, 3, 12) - 0.5) * 0.10
    return shade, -ink * 0.10 + fibre * 0.03


def height_to_normal(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * strength
    n = np.dstack([-dx, -dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype(np.uint8))


def seam(img):
    """Step across each edge over the 99th percentile step between neighbouring lines inside.
    Above about 1.2 the edge stands out from anything in the texture, so it does not tile."""
    a = np.asarray(img, np.float32)
    worst = 0.0
    for x in (a, a.swapaxes(0, 1)):
        inside = np.abs(np.diff(x, axis=0)).mean(axis=(1, 2))
        worst = max(worst, float(np.abs(x[0] - x[-1]).mean() / max(np.percentile(inside, 99), 0.05)))
    return worst


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("name")
    ap.add_argument("--source", required=True, help="polyhaven:<asset id>, metal:<hammered|brushed|cast> or wood:painted")
    ap.add_argument("--color", required=True, help="hex colour picked from a lit, unshadowed part of the painting")
    ap.add_argument("--contrast", type=float, default=0.7)
    ap.add_argument("--smooth", type=int, default=3, help="median filter size, 1 for off")
    ap.add_argument("--rough", type=float, help="mean roughness; default keeps the source's own")
    ap.add_argument("--normal", type=float, default=1.0, help="normal map strength")
    ap.add_argument("--res", default="1k")
    ap.add_argument("--out", type=Path, required=True)
    a = ap.parse_args()
    a.out.mkdir(parents=True, exist_ok=True)

    target = np.array([int(a.color.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
    kind, _, ident = a.source.partition(":")
    if kind == "polyhaven":
        diff, normal, ao, rough = polyhaven(ident, a.res)
        if a.smooth > 1:
            # Pad by wrapping first, or the filter breaks the tiling at the border.
            p = 8
            wrapped = Image.fromarray(np.pad(np.asarray(diff), ((p, p), (p, p), (0, 0)), mode="wrap"))
            diff = wrapped.filter(ImageFilter.MedianFilter(a.smooth | 1)).crop((p, p, p + diff.width, p + diff.height))
        lum = np.asarray(diff, np.float32) @ np.array([0.3, 0.59, 0.11], np.float32)
        albedo = target[None, None] * (1 + (lum / lum.mean() - 1) * a.contrast)[..., None]
        n = (np.asarray(normal, np.float32) / 255 * 2 - 1) * np.array([a.normal, a.normal, 1], np.float32)
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        normal = Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype(np.uint8))
        if a.rough is not None:
            rough = rough + (a.rough - rough.mean())
        metallic, credit = 0.0, f"Poly Haven `{ident}`, CC0, https://polyhaven.com/a/{ident}"
    elif kind == "metal":
        size = {"1k": 1024, "2k": 2048}[a.res]
        h, var = metal(ident, size)
        normal = height_to_normal(h, a.normal * size / 256)
        rough = (a.rough or 0.4) + (var - var.mean()) * 0.22
        albedo = target[None, None] * (1 + (var - var.mean()) * 0.18 * a.contrast)[..., None]
        ao, metallic, credit = np.ones_like(h), 1.0, f"generated by make_material.py ({ident})"
    elif kind == "wood":
        size = {"1k": 1024, "2k": 2048}[a.res]
        shade, h = painted_wood(size)
        # Shadows in the painting turn redder, so darken blue and green faster than red.
        albedo = target[None, None] * (1 + shade[..., None] * np.array([0.8, 1.1, 1.35], np.float32) * a.contrast)
        normal = height_to_normal(h, a.normal * size / 256)
        rough = (a.rough or 0.55) - shade * 0.25
        ao, metallic, credit = np.ones_like(h), 0.0, "generated by make_material.py (painted wood)"
    else:
        sys.exit("--source must start with polyhaven:, metal: or wood:")

    albedo = Image.fromarray(albedo.clip(0, 255).astype(np.uint8))
    orm = np.dstack([ao, rough.clip(0.05, 1), np.full_like(ao, metallic)])
    albedo.save(a.out / f"{a.name}_albedo.png")
    normal.save(a.out / f"{a.name}_normal.png")
    Image.fromarray((orm * 255).clip(0, 255).astype(np.uint8)).save(a.out / f"{a.name}_orm.png")

    src = a.out / "SOURCES.md"
    lines = src.read_text(encoding="utf8").splitlines() if src.exists() else ["# Material sources", ""]
    lines = [x for x in lines if not x.startswith(f"- {a.name}:")] + [f"- {a.name}: {credit}"]
    src.write_text("\n".join(lines) + "\n", encoding="utf8")
    s = seam(albedo)
    print(f"{a.name}: {albedo.width} px, mean roughness {rough.mean():.2f}, seam ratio {s:.2f}"
          + ("  SEAM: does not tile" if s > 1.2 else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
