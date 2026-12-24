"""The save point: Aveline's sign, a weathered stone palm holding up a small brass sun with a pale crystal in it.
save_hand.glb, save_sun.glb, save_heart.glb and their texture save_point.png.

    python tools/art/build_save_point.py                                        (texture)
    blender -b --factory-startup --python tools/art/build_save_point.py         (models)

Godot axes, metres. The hand's origin is the floor under its middle and its fingers stand toward -Z, so it is
open toward +Z. The sun and the heart are centred on their own origins, the sun's face toward +Z.
"""
import math
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "models" / "props"
SIZE = 128
STONE = ["#26282b", "#3a3d40", "#53575a", "#6c7071", "#878a85", "#a5a69c"]
GOLD = ["#3a3024", "#584732", "#7a6442", "#9c8459", "#bda97c"]
# name: x, y, w, h in texels
REGIONS = {"plinth": (0, 0, 64, 32), "skin": (0, 32, 64, 32), "top": (64, 0, 64, 64), "gold": (0, 64, 64, 64)}


def draw():
    from PIL import Image
    rng = random.Random(11)
    pal = [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in STONE + GOLD]
    img = Image.new("RGB", (SIZE, SIZE), pal[0])

    def fill(name, base, near, share):
        x0, y0, w, h = REGIONS[name]
        for y in range(h):
            for x in range(w):
                img.putpixel((x0 + x, y0 + y), pal[rng.choice(near) if rng.random() < share * 0.4 else base])
    fill("plinth", 2, (1, 3), 0.14)
    x0, y0, w, h = REGIONS["plinth"]
    for x in range(w):
        for y, c in ((0, 4), (1, 3), (h - 1, 0), (h - 2, 1)):
            img.putpixel((x0 + x, y0 + y), pal[c])
    fill("skin", 4, (3, 5), 0.10)
    fill("top", 3, (2, 4), 0.14)
    x0, y0, w, h = REGIONS["gold"]       # dark at the bottom, light at the top
    for y in range(h):
        for x in range(w):
            f = (h - 1 - y) / h * 5
            img.putpixel((x0 + x, y0 + y), pal[6 + min(4, int(f))])
    img.save(OUT / "save_point.png")
    assert {c for _, c in img.getcolors()} <= set(pal), "a colour off the list"


def build():
    import bpy
    from mathutils import Vector
    sys.path.insert(0, str(Path(__file__).parent))
    import build_props as B
    B.AW = B.AH = SIZE
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)

    def uv(name, u, v):
        x, y, w, h = REGIONS[name]
        return (x + min(max(u, 0), 1) * w, y + min(max(v, 0), 1) * h)

    def loft(m, rings, name, caps=(None, None), v=(0.0, 1.0)):
        """Skin a list of rings of points, first ring at the region's bottom."""
        n = len(rings[0])
        mids = [sum((Vector(p) for p in r), Vector()) / n for r in rings]
        for k, (a, b) in enumerate(zip(rings, rings[1:])):
            v0, v1 = (v[1] + (v[0] - v[1]) * t / (len(rings) - 1) for t in (k, k + 1))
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

    def level(y, rx, rz, n=8, cx=0.0, cz=0.0, turn=0.5):
        return [(cx + rx * math.cos(2 * math.pi * (i + turn) / n), y, cz + rz * math.sin(2 * math.pi * (i + turn) / n)) for i in range(n)]

    # --- the hand ---
    m = B.MeshBuilder("SaveHand")
    loft(m, [level(0.0, 0.34, 0.34), level(0.09, 0.34, 0.34), level(0.12, 0.30, 0.30)], "plinth", (None, "top"))
    loft(m, [level(0.12, 0.17, 0.15), level(0.30, 0.095, 0.08), level(0.42, 0.10, 0.08), level(0.52, 0.20, 0.17), level(0.58, 0.235, 0.20)],
         "skin", (None, "top"))

    def finger(root, lean, lengths, curls, wide, taper=0.8):
        """Square segments from the palm's edge: `lean` is the way it leans out, `curls` the pitch of each segment."""
        side = Vector((-lean[1], 0, lean[0])).normalized()
        out = Vector((lean[0], 0, lean[1])).normalized()
        at, rings, w = Vector(root), [], wide
        for k in range(len(lengths) + 1):
            pitch = math.radians(curls[min(k, len(lengths) - 1)])
            along = out * math.cos(pitch) + Vector((0, math.sin(pitch), 0))
            across = along.cross(side)
            rings.append([tuple(at + side * (sx * w) + across * (sy * w * 0.85)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            if k < len(lengths):
                at = at + along * lengths[k]
                w *= taper if k else 0.95
        loft(m, rings, "skin", (None, "skin"))
    for x, z, lx, long in ((-0.165, -0.10, -0.55, 0.88), (-0.06, -0.155, -0.18, 1.0), (0.055, -0.155, 0.18, 0.97), (0.16, -0.10, 0.55, 0.78)):
        finger((x, 0.545, z), (lx, -1.0), [0.15 * long, 0.13 * long, 0.10 * long], [28, 62, 88], 0.052)
    finger((0.18, 0.53, 0.06), (1.0, 0.25), [0.13, 0.11], [30, 70], 0.056)
    stone = bpy.data.materials.new("save_stone")
    hand = m.build(stone)
    B.export(hand, OUT / "save_hand.glb")

    # --- the sun ---
    m = B.MeshBuilder("SaveSun")

    def ray(angle, r0, r1, half, thick):
        """A flat spike with a ridge on both faces."""
        d, s = Vector((math.cos(angle), math.sin(angle), 0)), Vector((-math.sin(angle), math.cos(angle), 0))
        base, tip, waist = d * r0, d * r1, d * (r0 + (r1 - r0) * 0.12)
        for sz in (1, -1):
            ridge = waist + Vector((0, 0, sz * thick))
            for ss in (1, -1):
                edge = waist + s * (ss * half)
                shade = 0.12 if ss * sz > 0 else 0.45
                for tri in ((base, edge, ridge), (edge, tip, ridge)):
                    m.face([tuple(p) for p in tri], [uv("gold", 0.3, shade + 0.12), uv("gold", 0.5, shade + 0.06), uv("gold", 0.4, shade - 0.05)], Vector((0, 0, sz)) + s * ss * 0.2)
    for i in range(8):
        ray(2 * math.pi * i / 8, 0.25, 0.37, 0.040, 0.022)
    n = 16
    for i in range(n):
        a, b = 2 * math.pi * (i + 0.5) / n, 2 * math.pi * (i + 1.5) / n
        def at(t, r, z): return (r * math.cos(t), r * math.sin(t), z)
        ro, ri, z = 0.265, 0.225, 0.02
        mid = Vector(at((a + b) / 2, 1, 0))
        q = lambda c: [uv("gold", 0.2, c), uv("gold", 0.6, c), uv("gold", 0.6, c - 0.08), uv("gold", 0.2, c - 0.08)]
        for sz in (1, -1):
            m.face([at(a, ro, sz * z), at(b, ro, sz * z), at(b, ri, sz * z), at(a, ri, sz * z)], q(0.25), (0, 0, sz))
        m.face([at(a, ro, z), at(b, ro, z), at(b, ro, -z), at(a, ro, -z)], q(0.5), mid)
        m.face([at(a, ri, z), at(b, ri, z), at(b, ri, -z), at(a, ri, -z)], q(0.65), -mid)
    gold = bpy.data.materials.new("save_gold")
    sun = m.build(gold)
    B.export(sun, OUT / "save_sun.glb")

    # --- its heart: a cut crystal, longer than it is wide ---
    m = B.MeshBuilder("SaveHeart")
    rings = [level(-0.07, 0.055, 0.055, 6), level(-0.015, 0.095, 0.095, 6), level(0.035, 0.095, 0.095, 6), level(0.08, 0.055, 0.055, 6)]
    for a, b in zip(rings, rings[1:]):
        for i in range(6):
            j = (i + 1) % 6
            f = [a[i], a[j], b[j], b[i]]
            m.face(f, [(0, 0)] * 4, sum((Vector(p) for p in f), Vector()))
    for ring, tip in ((rings[0], (0, -0.135, 0)), (rings[-1], (0, 0.145, 0))):
        for i in range(6):
            m.face([ring[i], ring[(i + 1) % 6], tip], [(0, 0)] * 3, Vector(tip) + Vector(ring[i]))
    heart = m.build(bpy.data.materials.new("save_heart"))
    B.export(heart, OUT / "save_heart.glb")
    print("[build] tris: hand", B.tri_count(hand), "sun", B.tri_count(sun), "heart", B.tri_count(heart))


if __name__ == "__main__":
    if "bpy" in sys.modules or "blender" in Path(sys.executable).name.lower() or "-b" in sys.argv:
        build()
    else:
        draw()
