"""Atlas of the far gate and the king's road above the stair: sooty stone, gold, bronze, cloth. 64 pixels a metre.
The painters are draw_atlas.py's own. Writes atlas_gate.png and regions_gate.json for build_gate.gd."""
from pathlib import Path
src = (Path(__file__).parent / "draw_atlas.py").read_text(encoding="utf-8")
src = src[:src.index("\nROUGH = ")].replace("import lettering", "").replace("HERE = Path(__file__).parent", "HERE = Path('.')")
exec(src, globals())
HERE = Path(__file__).parent
rgb = lambda s: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in s.split()]
RAMPS.update(pale=rgb("23201c 3d3933 534e45 686156 7c7363"), shade=rgb("191714 24211d 302c27 3b362f 464037"), sooty=rgb("141311 1d1b19 272522 312e29"),
             gold=rgb("35210f 5a3915 85591e ae7f30 d8ab52"), bronze=rgb("0c0b09 14110d 1f1a12 2e2618 43371f"), road=rgb("151514 21201f 302f2d 403e3b 4f4d48"), red=rgb("2a1312 451a18 5e231e 733027"))
REGIONS.clear()
img.paste((0, 0, 0, 0), (0, 0, SIZE, SIZE))
PLACE.clear()
PLACE.update(pale_a=(0, 0), pale_b=(64, 0), big_a=(128, 0), big_b=(192, 0), shade_a=(256, 0), shade_b=(320, 0), ptrim=(384, 0), gold=(384, 32), pcope=(384, 48), bronze=(448, 0),
             dark=(64, 96), lantern=(80, 96), iron=(96, 96), flame_a=(192, 64), flame_b=(224, 64), panel=(256, 64), lattice=(304, 64), red=(368, 64), red_end=(432, 64),
             soot_1=(0, 160), soot_2=(96, 160), soot_3=(192, 160), soot_5=(288, 160), wicket=(384, 160), rise=(0, 260), plaindoor=(440, 160), grime_a=(0, 360), grime_b=(64, 360), foul_a=(128, 360), foul_b=(192, 360), pave_a=(256, 360), pave_b=(320, 360), sootstone=(384, 360), coal=(100, 260), goldplate=(140, 260))
for i, v in enumerate("abc"): PLACE.update({"step_" + v: ((0, 424), (0, 456), (128, 456))[i], "nose_" + v: (128, 424 + 8 * i), "riser_" + v: (256, 424 + 16 * i), "far_" + v: (384, 424 + 16 * i)})
FINE = [(32, [64]), (32, [36, 28])]
for v in "ab":
    stones("pale_" + v, "pale", FINE, 2.9, v, rough=0.9, patch=1.8)
    stones("grime_" + v, "pale", FINE, 2.3, v, rough=1.1, patch=2.6)
    stones("shade_" + v, "shade", FINE, 2.7, v, rough=0.7)
for v in "ab":
    stones("pave_" + v, "road", [(30, [38, 26]), (34, [28, 36])], 2.5, v, rough=.5, patch=.5)
    stones("foul_" + v, "sooty", FINE, 2.0, v, rough=1.1, patch=2.6)
    # Two rows of shade under every course, one of them worn away in places.
    for reg in ("pale_", "grime_", "foul_"):
        ox, oy = PLACE[reg + v]
        ramp = RAMPS["sooty" if reg == "foul_" else "pale"]
        for y in (30, 62):
            for x in range(64):
                if (x * 7 + y) % 11 > 2: px[ox + x, oy + y] = ramp[0] + (255,)
n4, n16 = noise("g4", 4, 128, 64), noise("g16", 16, 128, 64)
paint("ptrim", 64, 32, lambda x, y: ("pale", 1 if x == 63 or y == 31 else 4.2 if y < 2 else 3.6 + (n16(x, y) - .5) * 1.1 + (n4(x, y) - .5) * .7))
paint("pcope", 64, 16, lambda x, y: ("pale", 4.4 if y < 3 else 1.4 if y > 13 else 3.3 + (n16(x, y) - .5)))
paint("gold", 64, 16, lambda x, y: ("gold", (4.3 if y in (3, 4) else 3.4 if y < 7 else 2.5 if y < 11 else 1.3) + (n4(x, y) - .5) * 1.3 - (n16(x, y) > .72) * .8))
paint("goldplate", 32, 32, lambda x, y: ("gold", 2.7 + (n4(x, y) - .5) * 1.4 + (n16(x, y) - .5) * 1.4))
paint("bronze", 64, 64, lambda x, y: ("bronze", 2.5 + (n16(x, y) - .5) * 1.7 + (n4(x, y) - .5) * .9))
def panel(x, y):
    e = min(x, 47 - x, y, 63 - y)
    lit = y < 32 and y == e or x == e
    if e < 3: return "gold", (3.6 if lit else 2.0) - (e == 2) * 1.2 + (n4(x, y) - .5)
    if e < 5: return "bronze", 0.6
    if e == 5: return "bronze", 4.4 if lit else 1.2
    u, v = abs(x - 23.5) / 13, abs(y - 31.5) / 21
    d = u + v
    if .86 < d < 1.0: return "gold", 3.2 if y < 32 else 1.8
    return "bronze", (3.4 if d < .86 else 2.6) + (n16(x, y) - .5) * 1.3 + (n4(x, y) - .5) * .7
paint("panel", 48, 64, panel)
def lattice(x, y):
    a, b = (x + y) % 16, (x - y) % 16
    if a in (0, 1) or b in (0, 1): return "gold", 2.4 if a == 0 or b == 0 else 1.4
    return "lamp", 2.6 if y > 34 else 1.6 if y > 14 else 1.1
paint("lattice", 64, 64, lattice)
fold = lambda x, y: math.sin(x / 64 * 6 * math.pi + y * .02) * .8
cloth = lambda x, y: ("red", 1.7 + fold(x, y) + (n16(x, y) - .5) * 1.1 - (x in (0, 63)))
paint("red", 64, 64, cloth)
paint("red_end", 64, 64, lambda x, y: ("red", cloth(x, y)[1] - (y > 40) * .6))
for x in range(64):
    for y in range(57 + (x * 7 % 5), 64): px[432 + x, 64 + y] = (0, 0, 0, 0)
# Steps, a joint at the left of each. Any shape in here would come back on every step, so there is only grain. The shader lays the soot.
for v in "abc":
    g = noise("grain" + v, 2, 128, 32)
    wear = noise("wear" + v, 8, 128, 32)
    paint("step_" + v, 128, 32, lambda x, y: ("road", .8 if x == 0 else 2.95 + (g(x, y) - .5) * .5))
    paint("nose_" + v, 128, 6, lambda x, y: ("road", .8 if x == 0 else 3.8 if y > 1 or g(x, y) > .4 else 3))
    paint("riser_" + v, 128, 12, lambda x, y: ("road", .8 if x == 0 else 3.7 if y < 1 + (wear(x, 0) > .5) else 1.6 if y > 8 else 2.45 + (g(x, y) - .5) * .5))
    paint("far_" + v, 128, 12, lambda x, y: ("road", .8 if x == 0 else 4.4 if y < 3 + (wear(x, 0) > .5) else 1.2 if y > 7 else 2.3 + (g(x, y) - .5) * .5))
stones("sootstone", "sooty", FINE, 0.9, "s", rough=0.8)
paint("dark", 16, 16, lambda x, y: ("sooty", 0))
paint("lantern", 16, 24, lambda x, y: ("gold", 3 if x < 2 or y < 2 else 1.8) if x in (0, 1, 14, 15) or y in (0, 1, 22, 23) else ("lamp", 2.6 if 4 < x < 11 and 5 < y < 19 else 1.4))
paint("iron", 64, 32, lambda x, y: ("iron", 1.5 + (n4(x, y) - .5) * 1.6 + (y % 8 == 0)))
paint("coal", 32, 32, lambda x, y: ("lamp", n4(x, y) * 3) if n4(x + 5, y) > .5 else ("sooty", n4(x, y) * 2))
def wicket(x, y):
    e = min(x, 51 - x, y)
    if e < 4: return "gold", 3.8 - e * .7
    if e == 4: return "bronze", 0
    if y in range(28, 34) or y in range(88, 94): return "iron", 2.4 if y in (28, 88) else 1.5
    if (x - 38) ** 2 + (y - 64) ** 2 < 14: return "gold", 3.6
    if 16 <= x < 36 and 40 <= y < 54: return ("iron", 2) if (x - 16) % 5 == 0 or y in (40, 53) else ("sooty", 0)
    return "bronze", 1.9 + (n4(x * 3, y // 6) - .5) * 1.4 - (x % 9 == 0) * 1.2 + (y > 104) * .9
paint("wicket", 52, 122, wicket)
def flame(seed):
    n = noise(seed, 8, 32, 48)
    def f(x, y):
        up = 47 - y
        half = 13 * (1 - up / 48) ** .7 * (.75 + .5 * n(x, y)) + 1
        d = abs(x - 15.5 - math.sin(up / 7 + len(seed)) * up / 12) / half
        return ("lamp", 2.7 - d * 1.6 - up / 34) if d < 1 else ("dark", 0)
    return f
RAMPS["dark"] = rgb("000000")
for v in "ab":
    paint("flame_" + v, 32, 48, flame("fl" + v * (1 if v == "a" else 4)))
    ox, oy = PLACE["flame_" + v]
    for x in range(32):
        for y in range(48):
            if px[ox + x, oy + y][:3] == (0, 0, 0): px[ox + x, oy + y] = (0, 0, 0, 0)
# Soot that runs down from a ledge, and soot that rises from a flame.
for name, w, h, up in (("soot_1", 96, 96, 0), ("soot_2", 96, 96, 0), ("soot_3", 96, 96, 0), ("soot_5", 96, 96, 0), ("rise", 96, 96, 1)):
    a, b = noise(name, 4, w, h), noise(name + "b", 12, w, h)
    col = [random.Random(name + str(x // 3)).random() for x in range(w)]
    paint(name, w, h, lambda x, y: ("shade", 1.1 + a(x, y) * 2.6))
    ox, oy = PLACE[name]
    for x in range(w):
        for y in range(h):
            t = (h - 1 - y if up else y) / h
            side = min(x, w - 1 - x) / (w / 2)
            if up: side *= .55 + 1.2 * t
            keep = (1 - t) * (.55 + .5 * col[x]) * min(1, side * 2.6) if not up else (1 - t) * min(1, side * 1.6)
            if keep < .32 + b(x, y) * .35: px[ox + x, oy + y] = (0, 0, 0, 0)
img.save(HERE / "atlas_gate.png")
json.dump(REGIONS, open(HERE / "regions_gate.json", "w"))
