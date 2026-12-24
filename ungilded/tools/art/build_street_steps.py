"""The stairwell up to the street, dug into the stone beside a floor tile: street_steps.glb and its texture.

    python tools/art/build_street_steps.py                                        (texture)
    blender -b --factory-startup --python tools/art/build_street_steps.py         (model)

Godot axes, metres: origin on the wall face at the floor, +Z out of the wall. A passage one tile wide runs
two tiles in, turns, and the flight climbs along +X through a doorway. The rock round it is the terrain's
own, dug down and left standing by TerrainCutaway.Openings.cs: this model is the floor, steps and door frame.
"""
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "models" / "props"
PPM, SIZE = 64, 192
PALETTE = ["#1a1410", "#2b2e2d", "#3a3d3c", "#4a4e4c", "#5d615d", "#777a73"]
# name: x, y, w, h in texels
REGIONS = {"wall": (0, 0, 64, 128), "tread": (64, 0, 64, 32), "riser": (64, 32, 64, 32), "coping": (64, 64, 64, 24),
           "nose": (64, 88, 64, 8), "dark": (64, 96, 64, 32), "flag": (0, 128, 64, 64)}


def draw():
    from PIL import Image
    rng = random.Random(7)
    img = Image.new("RGB", (SIZE, SIZE), PALETTE[0])
    pal = [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in PALETTE]

    def fill(x0, y0, w, h, c, speck=(), share=0.0):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                img.putpixel((x, y), pal[rng.choice(speck) if speck and rng.random() < share else c])

    def stones(name, base, joint, course, lit, cuts):
        x0, y0, w, h = REGIONS[name]
        for r in range(h // course):
            y, edges = y0 + r * course, cuts[r % len(cuts)]
            fill(x0, y, w, course, base, (base - 1, base + 1), 0.12)
            fill(x0, y, w, 1, lit)
            fill(x0, y + course - 1, w, 1, joint)
            for e in edges:
                fill(x0 + e, y, 1, course, joint)
    stones("wall", 3, 1, 16, 4, [(9, 38), (24, 55), (15, 45), (31, 60)])
    stones("riser", 2, 0, 32, 2, [(30,)])
    stones("coping", 4, 2, 24, 5, [(20, 52)])
    fill(*REGIONS["nose"], 4, (3,), 0.25)
    stones("dark", 1, 0, 16, 1, [(20,), (44,)])
    # The passage floor: worn slabs like the drain's own.
    x0, y0, w, h = REGIONS["flag"]
    fill(x0, y0, w, h, 0)
    for a, b, c, d in ((0, 0, 38, 30), (40, 0, 24, 30), (0, 32, 22, 32), (24, 32, 40, 32)):
        fill(x0 + a, y0 + b, c, d, 3, (2, 4), 0.1)
        fill(x0 + a, y0 + b, c, 1, 4)
        fill(x0 + a, y0 + b, 1, d, 4)
        fill(x0 + a, y0 + b + d - 1, c, 1, 1)
    fill(*REGIONS["tread"], 3, (2, 4), 0.12)
    img.save(OUT / "street_steps.png")
    assert {c for _, c in img.getcolors()} <= set(pal), "a colour off the list"


def build():
    import bpy
    sys.path.insert(0, str(Path(__file__).parent))
    import build_props as B
    B.AW = B.AH = SIZE
    m = B.MeshBuilder("StreetSteps")

    def quad(axis, at, a0, a1, b0, b1, out, name):
        """A flat rectangle: axis x (a = z, b = y), y (a = z, b = x) or z (a = x, b = y)."""
        rx, ry, rw, rh = REGIONS[name]
        wide = rw / PPM
        cuts = [a0] + [k * wide for k in range(-8, 9) if a0 + 1e-6 < k * wide < a1 - 1e-6] + [a1]
        for p, q in zip(cuts, cuts[1:]):
            base = wide * ((p + 1e-6) // wide)
            pts, uvs = [], []
            for a, b in ((p, b0), (q, b0), (q, b1), (p, b1)):
                pts.append({"x": (at, b, a), "y": (b, at, a), "z": (a, b, at)}[axis])
                v = (2.0 - b) if name == "wall" else (b1 - b)
                uvs.append((rx + (a - base) * PPM, ry + min(max(v * PPM, 0), rh)))
            m.face(pts, uvs, {"x": (out, 0, 0), "y": (0, out, 0), "z": (0, 0, out)}[axis])

    near, far = -1.0, -2.0               # the flight's sides: rock, or the passage beside the first step
    foot, run, rise, steps = 0.30, 0.30, 0.14, 4
    door, lintel, roof, thick, jamb = 1.5, 1.74, 1.995, 0.20, 0.12
    quad("y", 0.01, near, 0.0, -0.5, 0.5, 1, "flag")
    quad("y", 0.01, far, near, -0.5, 0.5, 1, "flag")
    nose = 0.05

    def step(x, y, r, d):
        quad("x", x, far, near, y - r, y, -1, "riser")
        quad("y", y, far, near, x + nose, x + d, 1, "tread")
        quad("y", y, far, near, x, x + nose, 1, "nose")
    for k in range(steps):
        step(foot + run * k, rise * (k + 1), rise, run)
    quad("z", near, foot, 0.5, 0.0, rise, 1, "wall")
    sill = rise * steps
    for k in range(4):                   # on up inside the doorway
        step(door + 0.25 * k, sill + 0.15 * (k + 1), 0.15, 0.25)
    # The door frame, standing a little out of the wall.
    f0, f1 = door - 0.06, door - 0.06 + thick
    for z0, z1 in ((near - jamb, near), (far, far + jamb)):
        quad("x", f0, z0, z1, sill, lintel, -1, "wall")
        quad("z", z0, f0, f1, sill, lintel, -1, "wall")
        quad("z", z1, f0, f1, sill, lintel, 1, "wall")
    quad("x", f0, far, near, lintel, roof, -1, "coping")
    quad("y", roof, far, near, f0, f1, 1, "coping")
    quad("y", lintel, far, near, f0, f1, -1, "dark")
    quad("z", near, f0, door, sill, roof, 1, "wall")
    quad("z", far, f0, door, sill, roof, -1, "wall")
    # Cut corners under the lintel: the opening ends in a flat arch.
    x, y, w, h = REGIONS["wall"]
    for z, s in ((near - jamb, -1), (far + jamb, 1)):
        m.face([(f0, lintel, z), (f0, lintel, z + s * 0.2), (f0, lintel - 0.2, z)], [(x, y), (x + 13, y), (x, y + 13)], (-1, 0, 0))
    mat = bpy.data.materials.new("street_steps")
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    obj = m.build(mat)
    B.export(obj, OUT / "street_steps.glb")
    print("[build] street_steps.glb: tris", B.tri_count(obj))


if __name__ == "__main__":
    if "bpy" in sys.modules or "blender" in Path(sys.executable).name.lower() or "-b" in sys.argv:
        build()
    else:
        draw()
