"""Bellows for Vessel, rebuilt from concept bellowsB_s21_00001_. Front (nozzle) is Blender +Y."""
import math, sys
sys.path.insert(0, r"G:\Godot\Gamestorming\tools\comfy3d")
from mathutils import Vector
from partkit import Kit, smooth_closed, inset

W = r"G:\comfy3d_work\bellows"
kit = Kit("bellows", W + r"\m", tile={"oak": 0.95, "leather": 0.35, "brass": 0.3})

# Rounded at the back, narrower at the nozzle end, as in the painting.
half = [(0.0, -0.37), (0.12, -0.35), (0.195, -0.25), (0.215, -0.04), (0.2, 0.19), (0.14, 0.32), (0.0, 0.37)]
OUT = smooth_closed(half + [(-x, y) for x, y in half[-2:0:-1]], 40)

LEG, B0, B1 = 0.125, 0.125, 0.175          # leg height, lower board
HINGE = (0, -0.33, 0.445)                    # lid pivot at the back
TILT = 7                                    # degrees, front edge up
L0, L1 = 0.445, 0.49                        # lid, flat
kit.group("Lid", HINGE, (TILT, 0, 0))

for sx in (-1, 1):
    for y in (-0.255, 0.265):
        kit.box(f"leg_{sx}_{y}", (0.085, 0.085, LEG + 0.004), (sx * (0.15 if y > 0 else 0.155), y, (LEG + 0.004) / 2), "oak", bevel=0.012,
                taper=0.85, grain="z")
kit.slab("board", inset(OUT, -0.02), B0, B1, "oak", bevel=0.014, segments=3, grain="y")

# Bag: three horizontal pleats between the board and the tilted lid.
def lid_z(y):
    return HINGE[2] + (y - HINGE[1]) * math.tan(math.radians(TILT))
rings, N = [], 3
body = inset(OUT, 0.03)
steps = [(0.0, 0.004)]
for k in range(N):
    a, b = k / N, (k + 1) / N
    for t, d in ((0.10, 0.026), (0.22, 0.006), (0.38, -0.012), (0.5, -0.016), (0.62, -0.012), (0.78, 0.006), (0.90, 0.026)):
        steps.append((a + (b - a) * t, d))
steps.append((1.0, 0.004))
for t, d in steps:
    rings.append([(p[0], p[1], B1 - 0.002 + (lid_z(p[1]) + 0.002 - B1 + 0.002) * t) for p in inset(body, d)])
kit.loft("bag", rings, "leather", smooth=60)

# Leather hems nailed to both boards.
hem = [(p[0], p[1]) for p in inset(OUT, 0.012)]
kit.slab("hem_low", hem, B1 - 0.004, B1 + 0.012, "leather", bevel=0.004)
kit.slab("hem_top", hem, L0 - 0.012, L0 + 0.004, "leather", bevel=0.004, group="Lid")

kit.slab("lid", inset(OUT, -0.012), L0, L1, "oak", bevel=0.014, segments=3, grain="y", group="Lid")
nails = smooth_closed([tuple(p) for p in inset(OUT, 0.03)], 22)
for i, p in enumerate(nails):
    kit.stud(f"nail_{i}", (p[0], p[1], L1), "brass", segs=14, r=0.0115, h=0.009, group="Lid")

# Handle along the lid: brass posts, oak knobs, a turned grip.
HZ = L1 + 0.185
for tag, y in (("back", -0.18), ("front", 0.19)):
    kit.lathe(f"foot_{tag}", [(0, -0.003), (0.034, -0.003), (0.034, 0.008), (0.028, 0.014), (0.0165, 0.016), (0.0165, 0.02), (0, 0.02)],
              (0, y, L1), "brass", segs=24, group="Lid")
    kit.lathe(f"post_{tag}", [(0, 0), (0.0125, 0), (0.0125, 0.13), (0, 0.13)], (0, y, L1 + 0.016), "brass", segs=16, group="Lid")
    kit.lathe(f"knob_{tag}", [(0, -0.052), (0.017, -0.052), (0.021, -0.045), (0.022, -0.03), (0.031, -0.014), (0.0345, 0.002),
                              (0.032, 0.018), (0.022, 0.03), (0.010, 0.035), (0, 0.036)], (0, y, HZ), "oak", segs=24, group="Lid", grain="z")
g0, g1 = -0.18 + 0.024, 0.19 - 0.024
L = g1 - g0
kit.lathe("grip", [(0, 0), (0.016, 0), (0.018, 0.03 * L), (0.0175, 0.12 * L), (0.024, 0.32 * L), (0.0265, 0.5 * L), (0.024, 0.68 * L),
                   (0.0175, 0.88 * L), (0.018, 0.97 * L), (0.016, L), (0, L)], (0, g0, HZ), "oak", axis=(0, 1, 0), segs=24, group="Lid", grain="y")

# Nozzle with an open bore, low at the front, through a leather collar.
NZ, d = Vector((0, 0.318, 0.25)), Vector((0, 1, -0.12)).normalized()
kit.lathe("collar", [(0, 0), (0.045, 0), (0.047, 0.012), (0.041, 0.026), (0.034, 0.03), (0, 0.03)], NZ, "leather", axis=d, segs=24)
kit.lathe("nozzle", [(0, 0), (0.026, 0), (0.033, 0.02), (0.034, 0.05), (0.031, 0.056), (0.027, 0.06), (0.0225, 0.145), (0.0265, 0.150),
                     (0.0265, 0.163), (0.023, 0.168), (0.0165, 0.166), (0.014, 0.158), (0.014, 0.05), (0.0, 0.05)],
          NZ + d * 0.012, "brass", axis=d, segs=24)

# Hinge at the back, which the painting does not show.
for sx in (-1, 1):
    x = sx * 0.075
    kit.box(f"hinge_plate_{sx}", (0.036, 0.007, 0.315), (x, -0.385, 0.2925), "brass", bevel=0.0025)
    kit.lathe(f"hinge_pin_{sx}", [(0, -0.022), (0.009, -0.022), (0.009, 0.022), (0, 0.022)], (x, -0.386, 0.447), "brass", axis=(1, 0, 0), segs=14)
    for z in (0.141, 0.161):
        kit.stud(f"hinge_nail_{sx}_{z}", (x, -0.3885, z), "brass", r=0.0065, h=0.005, axis=(0, -1, 0))

kit.finish(W + r"\build", budget=12000)
