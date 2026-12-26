"""The save point: a shrine statue of Aveline, the Lady of Dawn, veiled, her open hands held out and a rising
sun carved behind her head. save_statue.glb and its texture save_statue.png.

    python tools/art/build_save_point.py                                        (texture)
    blender -b --factory-startup --python tools/art/build_save_point.py         (model)

Godot axes, metres. The origin is the floor under the plinth's middle and she faces +Z. The hands' hollow is
at HANDS; the scene puts the small light there.
"""
import math
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "models" / "props"
SIZE = 128
HANDS = (0.0, 1.06, 0.27)
STONE = ["#20252c", "#313941", "#414b55", "#525e69", "#66737d", "#7e8a92"]
# name: x, y, w, h in texels
REGIONS = {"robe": (0, 0, 64, 64), "veil": (64, 0, 64, 32), "face": (64, 32, 32, 32), "sun": (96, 32, 32, 32), "plinth": (0, 64, 64, 32), "top": (64, 64, 64, 64)}
FOLDS = 14


def draw():
    from PIL import Image
    rng = random.Random(5)
    pal = [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in STONE]
    img = Image.new("RGB", (SIZE, SIZE), pal[0])

    def put(name, tone, share=0.02):
        x0, y0, w, h = REGIONS[name]
        for y in range(h):
            for x in range(w):
                t = tone(x, y, w, h) + (rng.choice((-1, 1)) if rng.random() < share else 0)
                img.putpixel((x0 + x, y0 + y), pal[min(5, max(0, t))])

    def cloth(x, y, w, h):
        """Folds: a dark line in each valley of the robe's rings, a light one on each ridge; darker at the hem."""
        f = (x / w * FOLDS) % 1
        return (4 if 0.35 < f < 0.65 else 2 if f < 0.12 or f > 0.88 else 3) - (1 if y > h * 0.82 else 0)
    put("robe", cloth)
    put("veil", lambda x, y, w, h: 4 if y < h * 0.45 else 3 if x % 9 else 2)
    put("face", lambda x, y, w, h: 5, 0.0)
    put("sun", lambda x, y, w, h: 3 if y > 2 else 4)
    put("plinth", lambda x, y, w, h: 4 if y < 2 else 1 if y > h - 3 else 3)
    put("top", lambda x, y, w, h: 3)
    img.save(OUT / "save_statue.png")
    assert {c for _, c in img.getcolors()} <= set(pal), "a colour off the list"


def build():
    import bpy
    from mathutils import Vector
    sys.path.insert(0, str(Path(__file__).parent))
    import build_props as B
    B.AW = B.AH = SIZE
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    m = B.MeshBuilder("SaveStatue")

    def uv(name, u, v):
        x, y, w, h = REGIONS[name]
        return (x + min(max(u, 0.01), 0.99) * w, y + min(max(v, 0.01), 0.99) * h)

    def loft(rings, name, caps=(None, None)):
        """Skin a list of rings of points, first ring at the region's bottom."""
        n = len(rings[0])
        mids = [sum((Vector(p) for p in r), Vector()) / n for r in rings]
        for k, (a, b) in enumerate(zip(rings, rings[1:])):
            v0, v1 = (1.0 - t / (len(rings) - 1) for t in (k, k + 1))
            for i in range(n):
                j = (i + 1) % n
                face = [a[i], a[j], b[j], b[i]]
                mid = sum((Vector(p) for p in face), Vector()) / 4
                u0, u1 = i / n, (i + 1) / n
                m.face(face, [uv(name, u0, v0), uv(name, u1, v0), uv(name, u1, v1), uv(name, u0, v1)], mid - (mids[k] + mids[k + 1]) / 2)
        for ring, cap, out in ((rings[0], caps[0], mids[0] - mids[1]), (rings[-1], caps[1], mids[-1] - mids[-2])):
            if cap:
                c = sum((Vector(p) for p in ring), Vector()) / n
                m.face(ring, [uv(cap, 0.5 + (p[0] - c.x), 0.5 + (p[2] - c.z)) for p in ring], out)

    def level(y, rx, rz, n=8, cz=0.0, fold=0.0, turn=0.5):
        """A level ring; with `fold` every other point sits that share further in."""
        return [((1 - fold * (i % 2)) * rx * math.cos(2 * math.pi * (i + turn) / n), y,
                 cz + (1 - fold * (i % 2)) * rz * math.sin(2 * math.pi * (i + turn) / n)) for i in range(n)]

    def tube(points, sizes, name, caps=(None, None)):
        """Six-sided limb through the points; sizes are (across, upright) half widths."""
        rings = []
        for k, p in enumerate(points):
            a, b = Vector(points[max(k - 1, 0)]), Vector(points[min(k + 1, len(points) - 1)])
            along = (b - a).normalized()
            side = along.cross(Vector((0, 1, 0)))
            side = side.normalized() if side.length > 0.2 else Vector((1, 0, 0))
            up = side.cross(along).normalized()
            w, h = sizes[k]
            rings.append([tuple(Vector(p) + side * (w * math.cos(t)) + up * (h * math.sin(t))) for t in (2 * math.pi * i / 6 for i in range(6))])
        loft(rings, name, caps)

    # Plinth: two worn steps.
    square = lambda y, r: level(y, r * 1.414, r * 1.414, 4)
    loft([square(0.0, 0.30), square(0.09, 0.30), square(0.11, 0.28)], "plinth", (None, "top"))
    loft([square(0.11, 0.235), square(0.30, 0.225), square(0.32, 0.21)], "plinth", (None, "top"))
    # The robe falls in one column and spreads at the hem.
    n = FOLDS * 2
    loft([level(0.32, 0.225, 0.195, n, 0, 0.16), level(0.38, 0.205, 0.175, n, 0, 0.16), level(0.68, 0.165, 0.140, n, 0, 0.13),
          level(0.94, 0.130, 0.105, n, 0, 0.08), level(1.10, 0.160, 0.115, n, 0, 0.03), level(1.23, 0.165, 0.105, n, 0, 0.0),
          level(1.29, 0.080, 0.075, n, 0, 0.0)], "robe")
    # The veil: over the head, over the shoulders and down the back.
    loft([level(1.17, 0.205, 0.145, 10, -0.02), level(1.27, 0.165, 0.125, 10, -0.02), level(1.35, 0.118, 0.118, 10, -0.02), level(1.46, 0.118, 0.125, 10, -0.02),
          level(1.55, 0.090, 0.100, 10, -0.025), level(1.595, 0.040, 0.050, 10, -0.03)], "veil", (None, "veil"))
    loft([level(0.46, 0.180, 0.055, 8, -0.150), level(0.85, 0.165, 0.050, 8, -0.105), level(1.22, 0.170, 0.060, 8, -0.070)], "veil", ("veil", None))
    # The face, bowed a little, in the veil's opening.
    loft([level(1.325, 0.030, 0.030, 8, 0.070), level(1.36, 0.062, 0.060, 8, 0.062), level(1.43, 0.074, 0.070, 8, 0.050), level(1.485, 0.066, 0.050, 8, 0.050)], "face", ("face", "face"))
    # Arms in wide sleeves, held out together with the palms up.
    hx, hy, hz = HANDS
    for s in (-1, 1):
        tube([(s * 0.140, 1.20, 0.0), (s * 0.205, 1.02, 0.045), (s * 0.150, 1.005, 0.13), (s * 0.085, 1.025, hz - 0.055)],
             [(0.055, 0.055), (0.062, 0.070), (0.055, 0.075), (0.050, 0.088)], "veil", (None, "top"))
        # A palm: a shallow slab, its outer edge and fingertips turned up.
        x0, x1 = s * 0.006, s * 0.070
        low, tip, back = hy - 0.030, hz + 0.075, hz - 0.060
        top = [(x0, low, back), (x1, low + 0.022, back), (x1, low + 0.034, hz + 0.03), (s * 0.045, low + 0.040, tip), (x0, low + 0.026, tip)]
        under = [(x, y - 0.026, z) for x, y, z in top]
        loft([under, top], "face", ("face", "face"))
    # The rising sun: a disc behind her head with rays over its upper half.
    cy, cz, ro, seg = 1.44, -0.155, 0.215, 20

    def at(t, r, z):
        return (r * math.cos(t), cy + r * math.sin(t), z)
    disc = lambda z: [at(2 * math.pi * i / seg, ro, z) for i in range(seg)]
    loft([disc(cz), disc(cz + 0.035)], "sun")
    for z, out in ((cz, -1), (cz + 0.035, 1)):
        for i in range(seg):
            a, b = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
            r0, r1, dz = ro * 0.80, ro, 0.0
            m.face([at(a, r0, z), at(b, r0, z), at(b, r1, z), at(a, r1, z)], [uv("sun", 0.1, 0.03), uv("sun", 0.3, 0.03), uv("sun", 0.3, 0.0), uv("sun", 0.1, 0.0)], (0, 0, out))
            inner = z - out * 0.010
            m.face([at(a, r0, z), at(b, r0, z), at(b, r0, inner), at(a, r0, inner)], [uv("plinth", 0.1, 0.97)] * 4, (-math.cos(a), -math.sin(a), 0))
            m.face([at(a, r0, inner), at(b, r0, inner), (0, cy, inner)], [uv("sun", 0.2, 0.8), uv("sun", 0.4, 0.8), uv("sun", 0.3, 0.3)], (0, 0, out))
    for k in range(9):
        t = math.radians(-10 + 25 * k)
        long = 0.115 if k % 2 == 0 else 0.062
        half = 0.150 if k % 2 == 0 else 0.110          # radians at the disc's edge
        z0, z1 = cz + 0.004, cz + 0.031
        pts = [(t - half, ro * 0.985), (t + half, ro * 0.985), (t, ro + long)]
        front, rear = [at(a, r, z1) for a, r in pts], [at(a, r, z0) for a, r in pts]
        loft([rear, front], "sun", ("sun", "sun"))
    stone = bpy.data.materials.new("save_statue")
    statue = m.build(stone)
    B.export(statue, OUT / "save_statue.glb")
    print("[build] tris", B.tri_count(statue))


if __name__ == "__main__":
    if "bpy" in sys.modules or "blender" in Path(sys.executable).name.lower() or "-b" in sys.argv:
        build()
    else:
        draw()
