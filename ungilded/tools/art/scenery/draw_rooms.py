"""Shape and paint the 3D props of the Freeplay rooms.

    python tools/art/scenery/draw_rooms.py
    Godot --headless --path . -s tools/art/scenery/save_rooms.gd

Writes rooms_atlas.png (ramp steps, as atlas.png), palette_rooms.png (colours, one row a ramp) and rooms_meshes.json here.
save_rooms.gd turns them into .res files. Every face gets its own painted patch at 64 pixels a metre. Metres, +Y up, the
front of a prop faces +Z, the origin is the floor under its middle.
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).parent
PPM, SIZE = 64, 512
STONE, SARCO, CLAY, BONE, WRAP, WOOD, STAVE, IRON, SNOW, RUBBLE, ENDS, BARK, SAND = range(13)
# Dark to light. The colours are measured from the flat sprites these props replace, then WOOD and STAVE are lighter and
# STONE is darker, because the room lights a model and did not light most sprites.
RAMPS = {
    STONE: "273236 344245 444f4f 566668 687a7a 7f9392 8f9e9d a2b4b0",
    SARCO: "27303a 31393e 3e4d56 4b6169 5b757c 67828b 7a98a0 93b0b6",
    CLAY: "1f1c20 2b2728 3a3734 4d4b45 615c56 746f67 8b877d a29e92",
    BONE: "32372f 42463d 5c5a48 77795c 909577 a9af8e bcc49d d2d8b4",
    WRAP: "4a4638 5e5a46 75725d 848166 968f72 a6a483 bab695 ccc8a8",
    WOOD: "332c36 42393f 524646 5f534e 705e53 837467 998977 b6a690",
    STAVE: "342e36 443d46 53484d 615151 6f5c55 7f6a5e 948170 af9b83",
    IRON: "2b2b33 383b45 4b5964 5a6b78 67828c 7c95a0 90a8b2 a8bec6",
    SNOW: "5f8688 7ca9a9 8dbcbe 98c8cb aad3d5 b7dcdd c5e2e3 daf0f0",
    RUBBLE: "26292a 363a39 474b48 585c57 6a6e67 7d8078 93958b aaaba0",
    ENDS: "392d30 514844 645650 716453 80735f 928672 a3967f b5a88f",
    BARK: "2a2024 3b2b2b 4c3832 5e473c 705648 846a56 9a8067 b29a7e",
    SAND: "483b3a 654b43 7d5945 946a4e a9805a bc9566 c8a472 d7b678",
}
# The camp lies in dim snow light, where a side away from the sun keeps about a fifth of its colour. Its palette is lighter.
SNOWY = {k: v for k, v in RAMPS.items()}
SNOWY |= {
    SNOW: "8fb2b6 aaccd0 bcdadd cbe4e7 daeef0 e6f5f6 f0fafb f9ffff",
    WOOD: "55433f 6f5749 886b57 9b7c64 ad8d73 bf9f84 d0b397 e2caad",
    STAVE: "57464a 6d5753 82685b 957968 a68a76 b89c86 cab09a ddc7b0",
    IRON: "474a56 57646f 6b7c87 7b8f9c 8aa3af 9db7c1 b0c8d0 c5dade",
    ENDS: "5a4740 756354 8b7765 9c8871 ad997f bfac91 d1bfa3 e3d3b8",
    BARK: "4a3734 604840 77594b 8c6b58 a07d66 b39177 c6a78b d9bea2",
}

# The Prologue sewer: the lantern falls straight on old bones, so they are dull.
SEWER = RAMPS | {BONE: "1c211e 262c28 343c36 424c45 50594f 5e685c 6e796b 7f8a7a"}

CLEAR = -9       # a step that leaves the pixel out


def noise(w, h, cell, rng):
    """Smooth blobs from 0 to 1, about `cell` pixels across."""
    gw, gh = max(2, w // cell + 2), max(2, h // cell + 2)
    g = rng.random((gh, gw))
    ys, xs = np.linspace(0, gh - 1.001, h), np.linspace(0, gw - 1.001, w)
    y0, x0 = ys.astype(int), xs.astype(int)
    fy, fx = (ys - y0)[:, None], (xs - x0)[None, :]
    a = g[y0][:, x0] * (1 - fx) + g[y0][:, x0 + 1] * fx
    b = g[y0 + 1][:, x0] * (1 - fx) + g[y0 + 1][:, x0 + 1] * fx
    return a * (1 - fy) + b * fy


def mottle(w, h, base, rng, cell=7):
    n = noise(w, h, cell, rng)
    return base + 0.6 * (n > 0.7) - 0.6 * (n < 0.27) + 0.6 * (rng.random((h, w)) > 0.985) - 0.6 * (rng.random((h, w)) > 0.985)


def cracks(s, rng, count):
    h, w = s.shape
    for _ in range(count):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        a = rng.uniform(0, math.tau)
        for _ in range(int(rng.uniform(8, 20))):
            a += rng.uniform(-0.5, 0.5)
            x, y = x + math.cos(a), y + math.sin(a)
            if 1 <= x < w - 1 and 1 <= y < h - 2:
                s[int(y), int(x)] -= 2
                s[int(y) + 1, int(x)] += 0.6


def rim(s, top=1.6, bottom=1.6, side=0.6):
    s[0] += top
    s[-1] -= bottom
    s[1:-1, 0] += side
    s[1:-1, -1] -= side


# ---- paints: each returns (ramp array or number, step array)

def stone(w, h, rng, ramp=STONE, base=4, crack=1):
    s = mottle(w, h, base, rng)
    cracks(s, rng, crack)
    rim(s)
    return ramp, s


def sandstone(w, h, rng):
    return stone(w, h, rng, SAND, 4, 1)


def sandbreak(w, h, rng):
    s = mottle(w, h, 3.4, rng, 4)
    cracks(s, rng, 4)
    return SAND, s


def shaft(w, h, rng):
    """A column of drums: a dark joint with a lit lip under it, and worn upright bands."""
    s = mottle(w, h, 4, rng, 9)
    s += np.where(noise(w, 1, 8, rng) > 0.55, 0.6, 0.0)
    for y in range(18, h, 27):
        s[y] -= 2.5
        if y + 1 < h:
            s[y + 1] += 1.5
    s[:4] -= 1
    return STONE, s


def ragged(w, h, rng):
    s = mottle(w, h, 5, rng, 4)
    cracks(s, rng, 5)
    return STONE, s


def panel(w, h, rng):
    """The long side of a stone coffin: a worn slab with a sunk border."""
    s = mottle(w, h, 4, rng, 6)
    cracks(s, rng, 5)
    s[4, 4:-4] -= 1.5
    s[-5, 4:-4] += 1.2
    s[4:-4, 4] -= 1.5
    s[4:-4, -5] += 1
    rim(s, 2.4)
    return STONE, s


def arcade(w, h, rng):
    """The long side of a richer coffin: a row of small arches between two ledges."""
    ramp = np.full((h, w), SARCO)
    s = mottle(w, h, 4, rng, 6)
    top, foot = 8, h - 8
    n = max(3, w // 11)
    step = (w - 8) / n
    s[top:foot, 4:-4] = 1.6
    for i in range(n + 1):
        x = int(4 + i * step)
        s[top + 4:foot, max(0, x - 1):x + 2] = 5
        s[top + 4:foot, min(w - 1, x + 1)] = 3
    for i in range(n):
        mid = 4 + (i + 0.5) * step
        for x in range(int(4 + i * step), min(w - 4, int(4 + (i + 1) * step) + 1)):
            r = abs(x + 0.5 - mid) / (step / 2)
            y = top + int(5 * r * r)
            s[top:y + 1, x] = 5
            s[min(foot - 1, y + 1), x] = 2.6
    s[top - 1] = 2
    s[foot] = 6
    rim(s, 2.4)
    return ramp, s


def inside(w, h, rng):
    s = mottle(w, h, 1.6, rng, 8)
    s[-3:] -= 1
    return SARCO, s


def rimtop(w, h, rng):
    s = mottle(w, h, 6, rng, 5)
    return STONE, s


def effigy(w, h, rng):
    """The front of a standing coffin carved as a shrouded figure with a bare face. Drawn on the half turn of its front."""
    ramp = np.full((h, w), SARCO)
    s = mottle(w, h, 4, rng, 7) * 0.4 + 2.5
    mid = (w - 1) / 2
    X, Y = np.meshgrid((np.arange(w) - mid) / PPM, (h - 1 - np.arange(h)) / PPM)
    s += np.clip(1.1 - np.abs(X) * 3.4, -0.9, 1.1)
    chest = Y < 1.16
    for y in (0.32, 0.5, 0.68, 0.86, 1.02):     # carved bindings that sag to the sides
        d = np.abs(Y - (y + 0.32 * X * X))
        band = (np.abs(X) > 0.075) & chest
        s[(d < 0.009) & band] = 1.9
        s[(np.abs(Y - 0.017 - (y + 0.32 * X * X)) < 0.008) & band] += 0.9
    for x in (-0.07, 0.0, 0.07):                # the straight bands down the middle
        s[(np.abs(X - x) < 0.008) & chest] = 1.9
    s[(np.abs(X - 0.03) < 0.012) & chest] += 1
    collar = np.abs(Y - (1.13 - 0.16 * np.abs(X)))
    s[collar < 0.022] = 6
    s[np.abs(Y - (1.10 - 0.16 * np.abs(X))) < 0.008] = 1
    face = (X / 0.125) ** 2 + ((Y - 1.33) / 0.165) ** 2 < 1
    hood = Y > 1.16
    s[hood & ~face] -= 0.6
    edge = ((X / 0.15) ** 2 + ((Y - 1.33) / 0.19) ** 2 < 1) & ~face
    s[edge] = 1.4
    ramp[face] = STONE
    s[face] = (5 + 1.2 * (Y > 1.40) - 1.0 * (np.abs(X) > 0.085) - 0.8 * (Y < 1.22))[face]

    def dot(x, y, dx, dy, v):
        s[(np.abs(X - x) <= dx) & (np.abs(Y - y) <= dy)] = v
    for side in (-1, 1):
        dot(side * 0.055, 1.375, 0.03, 0.009, 3)     # brow
        dot(side * 0.055, 1.35, 0.028, 0.009, 1)     # closed eye
        dot(side * 0.055, 1.332, 0.024, 0.008, 6)
        dot(side * 0.045, 1.262, 0.009, 0.009, 2)    # the mouth's corners turn down
    dot(0, 1.32, 0.012, 0.035, 7)
    dot(0.02, 1.31, 0.008, 0.03, 3.4)
    dot(0, 1.274, 0.035, 0.008, 1.4)
    return ramp, s


def shroud(w, h, rng):
    s = mottle(w, h, 3, rng, 7)
    for y in range(8, h, 11):
        s[y] -= 1.6
    return SARCO, s


def wrap(w, h, rng):
    """Linen strips wound round a body."""
    s = mottle(w, h, 4.4, rng, 5)
    X, Y = np.meshgrid(np.arange(w), np.arange(h))
    k = (X + Y * 0.45 + 2 * noise(w, h, 9, rng)) % 7
    s[k < 1.1] = 1.5
    s[(k >= 1.1) & (k < 2.2)] += 1.4
    return WRAP, s


def clay(w, h, rng):
    s = mottle(w, h, 4, rng, 6)
    for y, v in ((0, 2), (1, 1), (4, -2), (int(h * 0.32), -1.6), (int(h * 0.32) + 1, 1), (int(h * 0.4), -1.4)):
        if y < h:
            s[y] += v
    s[int(h * 0.75):] -= 1
    return CLAY, s


def dark(w, h, rng):
    return CLAY, np.zeros((h, w))


def skull(w, h, rng):
    """Wrapped once round the head: the face is in the middle of the strip. Painted twice as fine as the rest, as the sprite was."""
    s = mottle(w, h, 5.2, rng, 7)
    X, Y = np.meshgrid(np.arange(w) + 0.5 - w / 2, (np.arange(h) + 0.5) / h)
    face = np.abs(X) < w * 0.24
    s[(np.abs(Y - 0.36) < 0.045) & face] = 6.6
    for side in (-1, 1):
        r = np.hypot((X - side * w * 0.076) / (w * 0.05), (Y - 0.53) / 0.092)
        s[r < 1.35] = 3.2
        s[r < 1] = 0
        cheek = np.hypot((X - side * w * 0.12) / (w * 0.06), (Y - 0.68) / 0.05)
        s[cheek < 1] = 6.4
    s[(np.abs(X) < w * 0.026 * (Y - 0.56) / 0.1) & (Y > 0.56) & (Y < 0.68)] = 0.3
    s[(Y > 0.76) & (np.abs(X) > w * 0.16)] -= 1.6
    return BONE, s


skull.dense = 2


def crown(w, h, rng):
    return BONE, np.full((h, w), 5.0)


def teeth(w, h, rng):
    s = np.full((h, w), 6.4)
    s[:, ::3] = 1.6
    s[0] = 2.2
    s[h // 2] = 1
    return BONE, s


teeth.dense = 2


def bone(w, h, rng):
    s = mottle(w, h, 5, rng, 4)
    s[-1] -= 2
    return BONE, s


def crate(w, h, rng):
    """Boards between a frame."""
    s = mottle(w, h, 3, rng, 9)
    f = 6
    for y in range(f, h - f):
        if (y - f) % 9 == 8:
            s[y, f:-f] = 0.4
        elif (y - f) % 9 == 0:
            s[y, f:-f] += 1
    grain(s[f:-f, f:-f], rng, 0.05)
    for x0 in (0, w - f):
        s[:, x0:x0 + f] = mottle(f, h, 4, rng, 6)
        s[:, x0] += 1
    for y0 in (0, h - f):
        s[y0:y0 + f] = mottle(w, f, 4.4, rng, 6)
        s[y0] += 1.6
        s[y0 + f - 1] -= 2
    s[f:h - f, f] = 0.6
    s[f:h - f, w - f - 1] = 1.4
    for x in (2, w - 4):
        for y in (2, h - 4):
            s[y:y + 2, x:x + 2] = 7
            s[y + 1, x + 1] = 0
    return WOOD, s


def grain(s, rng, share):
    h, w = s.shape
    for _ in range(int(w * h * share / 5) + 1):
        y, x, n = int(rng.integers(0, h)), int(rng.integers(0, w)), int(rng.integers(3, 9))
        s[y, x:x + n] -= 1


def boards(w, h, rng):
    """Long boards along the face."""
    s = mottle(w, h, 3.4, rng, 10)
    grain(s, rng, 0.12)
    for y in range(0, h, 9):
        s[y] += 1.2
        if y:
            s[y - 1] = 0.4
    rim(s, 1.4, 1, 0.4)
    return WOOD, s


def beam(w, h, rng):
    s = mottle(w, h, 4, rng, 8)
    grain(s, rng, 0.1)
    s[0] += 1.4
    s[-1] -= 1.4
    return WOOD, s


def staves(w, h, rng):
    ramp = np.full((h, w), STAVE)
    s = mottle(w, h, 4, rng, 6)
    for i, x in enumerate(range(0, w, 8)):
        s[:, x:x + 8] += rng.choice([-1, 0, 0, 0.8])
        s[:, x] = 0.6
        if x + 1 < w:
            s[:, x + 1] += 1
    for y in (int(h * 0.14), int(h * 0.42), int(h * 0.74)):
        ramp[y:y + 5] = IRON
        s[y:y + 5] = 3.6 + (noise(w, 5, 6, rng) > 0.6)
        s[y] = 6
        s[y + 4] = 1
        if y + 5 < h:
            s[y + 5] -= 2
    return ramp, s


def tyre(w, h, rng):
    s = mottle(w, h, 3, rng, 6)
    s[0] += 1.5
    s[-1] -= 1
    return STAVE, s


def bark(w, h, rng):
    """Deep grooves that run along the log. The strip is wrapped round it, so along is down."""
    s = np.repeat(mottle(w, 1, 3.6, rng, 3), h, 0) + 0.8 * (noise(w, h, 6, rng) - 0.5)
    x = 0
    while x < w:
        top = 0
        while top < h:
            n = int(rng.integers(6, 20))
            at = min(w - 1, max(0, x + int(rng.integers(-1, 2))))
            s[top:top + n, at] = 0.6
            s[top:top + n, min(w - 1, at + 1)] += 1
            top += n + int(rng.integers(0, 4))
        x += int(rng.integers(4, 7))
    return BARK, s


def patchy(w, h, rng):
    """Snow that has slid off in places."""
    ramp, s = snow(w, h, rng)
    X, Y = np.meshgrid(np.abs((np.arange(w) + 0.5) / w * 2 - 1), np.arange(h))
    s[X + 0.75 * noise(w, h, 5, rng) > 1.12] = CLEAR
    s[noise(w, h, 9, rng) < 0.3] = CLEAR
    return ramp, s


def tufts(w, h, rng):
    """A patch of drifted snow from above: a round, uneven edge with a soft shadow along it."""
    X, Y = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h * 2 - 1)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    p = rng.uniform(0, math.tau, 3)
    reach = 0.88 + 0.05 * np.sin(a * 3 + p[0]) + 0.04 * np.sin(a * 5 + p[1]) + 0.02 * np.sin(a * 11 + p[2])
    s = 5.6 + 0.8 * (noise(w, h, 7, rng) > 0.6) - 0.6 * (noise(w, h, 9, rng) < 0.3)
    s[r > reach - 0.12] = 5.0
    s[r > reach - 0.05] = 4.2
    s[r > reach] = CLEAR
    return SNOW, s


def cut(w, h, rng):
    """The sawn end of a log, wider than the face so its corners never show."""
    X, Y = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h * 2 - 1)
    r = np.hypot(X, Y)
    s = 5.5 - 1.2 * ((r * 4.2).astype(int) % 2) + 0.6 * (noise(w, h, 4, rng) > 0.6)
    s[r > 0.74] = 1.6
    s[r < 0.14] = 3
    return ENDS, s


def snow(w, h, rng):
    n = noise(w, h, 8, rng)
    s = 5.4 + (n > 0.55) + (n > 0.75) - (n < 0.3)
    return SNOW, s


def snowside(w, h, rng):
    s = 3.4 + (noise(w, h, 5, rng) > 0.5)
    s = s + np.linspace(1.6, -1.2, h)[:, None]
    return SNOW, s


def chunk(w, h, rng, ramp=RUBBLE):
    s = mottle(w, h, 4, rng, 5)
    rim(s, 1.8, 1.4, 0.8)
    return ramp, s


# ---- atlas

atlas = np.zeros((SIZE, SIZE, 4), np.uint8)
patches, spots = {}, {}


def patch(paint, w, h, seed):
    """A painted patch of w x h pixels in the atlas. The same request twice gives the same patch."""
    fine = getattr(paint, "dense", 1)
    w, h = max(2, round(w * fine)), max(2, round(h * fine))
    key = (getattr(paint, "__name__", "paint"), w, h, seed)
    if key in patches:
        return patches[key]
    ramp, s = paint(w, h, np.random.default_rng(abs(hash((w * 31 + h * 17 + seed * 101, len(key[0])))) % 2**32))
    if key not in spots:                # the first pass only collects sizes
        patches[key] = (0, 0, w, h)
        return patches[key]
    x, y = spots[key]
    atlas[y:y + h, x:x + w, 0] = np.clip(np.rint(s), 0, 7).astype(np.uint8) * 32
    atlas[y:y + h, x:x + w, 1] = np.broadcast_to(ramp, (h, w)).astype(np.uint8) * 16
    atlas[y:y + h, x:x + w, 3] = np.where(s < -4, 0, 255)
    patches[key] = (x, y, w, h)
    return patches[key]


def pack():
    """Give every patch of the first pass a place, tallest first."""
    x = y = tall = 0
    for key, (_, _, w, h) in sorted(patches.items(), key=lambda p: (-p[1][3], -p[1][2], str(p[0]))):
        if x + w > SIZE:
            x, y, tall = 0, y + tall + 1, 0
        assert y + h <= SIZE, "the atlas is full"
        spots[key] = (x, y)
        x, tall = x + w + 1, max(tall, h)
    patches.clear()
    print("atlas used to row", y + tall)


# ---- shapes

def turn(yaw=0.0, pitch=0.0, roll=0.0, at=(0, 0, 0)):
    """A placing: roll about z, then pitch about x, then yaw about y, then the move."""
    cy, sy, cp, sp, cr, sr = (f(math.radians(a)) for a in (yaw, pitch, roll) for f in (math.cos, math.sin))
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rx = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]])
    rz = np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])
    return ry @ rx @ rz, np.array(at, float)


STILL = turn()


class Model:
    def __init__(self, name):
        self.name, self.v, self.n, self.uv, self.shade = name, [], [], [], []
        self.place = STILL
        models.append(self)

    def tri(self, p, uv, box, n=None, shade=(0, 0, 0)):
        m, t = self.place
        p = [m @ np.array(q, float) + t for q in p]
        if n is None:
            k = np.cross(p[1] - p[0], p[2] - p[0])
            if np.linalg.norm(k) < 1e-9:
                return
            n = [k / np.linalg.norm(k)] * 3
        else:
            n = [m @ (np.array(q, float) / np.linalg.norm(q)) for q in n]
        # Godot's front faces wind clockwise.
        order = (0, 1, 2) if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), n[0] + n[1] + n[2]) < 0 else (0, 2, 1)
        x, y, w, h = box
        for i in order:
            self.v.append([round(float(c), 4) for c in p[i]])
            self.n.append([round(float(c), 4) for c in n[i]])
            self.uv.append([(x + min(max(uv[i][0] * w, 0.02), w - 0.02)) / SIZE, (y + min(max(uv[i][1] * h, 0.02), h - 0.02)) / SIZE])
            self.shade.append(shade[i])

    def quad(self, a, b, c, d, paint, seed=0, out=None, shade=(0, 0, 0, 0)):
        """Corners seen from outside: top left, top right, bottom right, bottom left."""
        a, b, c, d = (np.array(q, float) for q in (a, b, c, d))
        w = max(np.linalg.norm(b - a), np.linalg.norm(c - d)) * PPM
        h = max(np.linalg.norm(d - a), np.linalg.norm(c - b)) * PPM
        box = patch(paint, w, h, seed)
        n = np.cross(d - a, b - a) if out is None else np.array(out, float)
        n = [n] * 3
        self.tri((a, b, c), ((0, 0), (1, 0), (1, 1)), box, n, (shade[0], shade[1], shade[2]))
        self.tri((a, c, d), ((0, 0), (1, 1), (0, 1)), box, n, (shade[0], shade[2], shade[3]))

    def box(self, size, at, side, top=None, seed=0, foot=0.0, bottom=False, skip="", taper=(1, 1)):
        """A box standing on `at`. `foot` darkens its lower edge; `taper` scales its top."""
        x, y, z = size[0] / 2, size[1], size[2] / 2
        X, Z = x * taper[0], z * taper[1]
        o = np.array(at, float)
        lo = [o + q for q in ((-x, 0, z), (x, 0, z), (x, 0, -z), (-x, 0, -z))]
        hi = [o + q for q in ((-X, y, Z), (X, y, Z), (X, y, -Z), (-X, y, -Z))]
        f = (0, 0, foot, foot)
        for i, tag in enumerate("fren"):   # front, right, end, n = left
            if tag in skip:
                continue
            j = (i + 1) % 4
            self.quad(hi[i], hi[j], lo[j], lo[i], side, seed + i % 2, outward(hi[i], hi[j], lo[j], o + (0, y / 2, 0)), f)
        self.quad(hi[3], hi[2], hi[1], hi[0], top or side, seed + 5, (0, 1, 0))
        if bottom:
            self.quad(lo[0], lo[1], lo[2], lo[3], top or side, seed + 5, (0, -1, 0))

    def lathe(self, rings, sides, paint, seed=0, smooth=True, foot=0.0, inward=False, spin=0.0):
        """Rings of (y, radius) or (y, rx, rz, z offset), from the top down, with the paint wrapped once round."""
        rings = [r if len(r) > 2 else (r[0], r[1], r[1], 0.0) for r in rings]
        long = [0.0]
        for a, b in zip(rings, rings[1:]):
            long.append(long[-1] + math.hypot(a[0] - b[0], a[1] - b[1]))
        wide = max(math.pi * (r[1] + r[2]) for r in rings)
        box = patch(paint, wide * PPM, long[-1] * PPM, seed)

        def point(r, i):
            t = i / sides * math.tau + spin
            return np.array((-math.sin(t) * r[1], r[0], r[3] - math.cos(t) * r[2]))

        def normal(k, i):
            a, b = rings[max(0, k - 1)], rings[min(len(rings) - 1, k + 1)]
            t = i / sides * math.tau + spin
            slope = (b[1] - a[1]) / max(1e-6, math.hypot(a[0] - b[0], a[1] - b[1]))
            n = np.array((-math.sin(t), slope, -math.cos(t)))
            return -n if inward else n
        end = rings[-1][0]
        for k in range(len(rings) - 1):
            for i in range(sides):
                q = [(k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i)]
                p = [point(rings[a], b) for a, b in q]
                uv = [(b / sides, long[a] / long[-1]) for a, b in q]
                flat = sum(normal(a, b) for a, b in q)
                n = [normal(a, b) if smooth else flat for a, b in q]
                s = [foot if a == len(rings) - 1 and rings[a][0] == end else 0 for a, _ in q]
                for t in ((0, 1, 2), (0, 2, 3)):
                    if min(np.linalg.norm(p[t[u]] - p[t[(u + 1) % 3]]) for u in range(3)) > 1e-5:
                        self.tri([p[u] for u in t], [uv[u] for u in t], box, [n[u] for u in t], [s[u] for u in t])

    def disc(self, y, r, sides, paint, seed=0, dome=0.0, wobble=None, up=1, spin=0.0):
        """A round top, raised by `dome` in the middle."""
        box = patch(paint, 2 * r * PPM, 2 * r * PPM, seed)
        ring = []
        for i in range(sides):
            t = i / sides * math.tau + spin
            ring.append(np.array((-math.sin(t) * r, y + (wobble[i] if wobble else 0), -math.cos(t) * r)))
        mid = np.array((0, y + dome, 0))
        uv = lambda q: (q[0] / r / 2 + 0.5, q[2] / r / 2 + 0.5)
        for i in range(sides):
            a, b = ring[i], ring[(i + 1) % sides]
            n = None if wobble else [(0, up, 0), (a[0] * dome * 2 / r, up, a[2] * dome * 2 / r), (b[0] * dome * 2 / r, up, b[2] * dome * 2 / r)]
            if n is None:
                k = np.cross(b - mid, a - mid)
                n = [k if k[1] * up > 0 else -k] * 3
            self.tri((mid, a, b), (uv(mid), uv(a), uv(b)), box, n)

    def sheet(self, nx, nz, point, paint, seed=0):
        """A soft surface: point(u, v) gives each corner of an nx by nz net."""
        P = [[np.array(point(i / nx, j / nz), float) for i in range(nx + 1)] for j in range(nz + 1)]
        N = [[np.zeros(3) for _ in range(nx + 1)] for _ in range(nz + 1)]
        for j in range(nz):
            for i in range(nx):
                k = np.cross(P[j + 1][i + 1] - P[j][i], P[j][i + 1] - P[j + 1][i])
                for a, b in ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)):
                    N[a][b] += k if k[1] > 0 else -k
        flat = np.array([q for r in P for q in r])
        size = flat.max(0) - flat.min(0)
        box = patch(paint, size[0] * PPM, size[2] * PPM, seed)
        lo = flat.min(0)
        for j in range(nz):
            for i in range(nx):
                q = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
                for t in ((0, 1, 2), (0, 2, 3)):
                    p = [P[q[u][0]][q[u][1]] for u in t]
                    if min(np.linalg.norm(p[u] - p[(u + 1) % 3]) for u in range(3)) < 1e-5:
                        continue
                    self.tri(p, [((c[0] - lo[0]) / size[0], (c[2] - lo[2]) / size[2]) for c in p], box, [N[q[u][0]][q[u][1]] for u in t])


def outward(a, b, c, middle):
    n = np.cross(b - a, c - a)
    return n if np.dot(n, (a + b + c) / 3 - middle) > 0 else -n


models = []


def snowcap(m, w, d, y, thick, seed, at=(0, 0)):
    """Snow lying on a flat top, hanging a little over its edges."""
    rng = np.random.default_rng(seed)
    bump = rng.uniform(-0.018, 0.018, (6, 6))
    lip = rng.uniform(0.03, 0.09, 24)

    def point(u, v):
        e = min(u, 1 - u, v, 1 - v)
        return ((u - 0.5) * w + at[0], y + thick * (0.72 if e == 0 else 1) + bump[int(v * 4)][int(u * 4)], (v - 0.5) * d + at[1])
    m.sheet(4, 4, point, snow, seed)
    ring = [(i / 4, 0) for i in range(4)] + [(1, i / 4) for i in range(4)] + [(1 - i / 4, 1) for i in range(4)] + [(0, 1 - i / 4) for i in range(4)]
    for i, (u, v) in enumerate(ring):
        a, b = np.array(point(u, v)), np.array(point(*ring[(i + 1) % 16]))
        c, e = b.copy(), a.copy()
        c[1], e[1] = y - lip[(i + 1) % 16], y - lip[i]
        m.quad(a, b, c, e, snowside, seed % 2, outward(a, b, c, np.array((at[0], y, at[1]))))


# ---- crypt

def column():
    m = Model("rooms_column")
    m.box((0.66, 0.16, 0.66), (0, 0, 0), stone, seed=1, foot=0.3)
    m.lathe([(1.84, 0.24), (0.22, 0.265), (0.16, 0.3)], 10, shaft, 1, smooth=False, foot=0.25)
    m.box((0.5, 0.1, 0.5), (0, 1.84, 0), stone, seed=2, taper=(1.36, 1.36), foot=0.35)
    m.box((0.72, 0.26, 0.72), (0, 1.94, 0), stone, seed=3)


def column_broken():
    m = Model("rooms_column_broken")
    m.box((0.68, 0.5, 0.68), (0, 0, 0), stone, seed=4, foot=0.35)
    m.place = turn(roll=-3, pitch=2, at=(0, 0.48, 0))
    jag = [1.36, 1.3, 1.1, 0.98, 1.04, 0.92, 1.12, 1.2, 1.38, 1.42]
    box = patch(shaft, math.tau * 0.265 * PPM, 1.42 * PPM, 2)
    pt = lambda i, y, r: np.array((-math.sin(i / 10 * math.tau) * r, y, -math.cos(i / 10 * math.tau) * r))
    for i in range(10):
        j = (i + 1) % 10
        a, b, c, d = pt(i, jag[i], 0.245), pt(i + 1, jag[j], 0.245), pt(i + 1, 0, 0.265), pt(i, 0, 0.265)
        n = pt(i + 0.5, 0, 1)
        uv = [(i / 10, 1 - jag[i] / 1.42), ((i + 1) / 10, 1 - jag[j] / 1.42), ((i + 1) / 10, 1), (i / 10, 1)]
        m.tri((a, b, c), uv[:3], box, [n] * 3, (0, 0, 0.25))
        m.tri((a, c, d), (uv[0], uv[2], uv[3]), box, [n] * 3, (0, 0.25, 0.25))
    m.disc(1.0, 0.245, 10, ragged, 1, dome=0.12, wobble=[y - 1.0 for y in jag])
    for k, (x, z, s, yaw) in enumerate(((0.43, 0.2, 0.17, 30), (-0.4, 0.38, 0.13, 70), (0.36, -0.36, 0.11, 10))):
        m.place = turn(yaw=yaw, roll=12, at=(x, -0.02, z))
        m.box((s, s * 0.7, s * 0.85), (0, 0, 0), stone, seed=6)


def coffin():
    """A stone case that stands on its foot, carved as a shrouded figure."""
    m = Model("rooms_coffin")
    m.box((0.74, 0.1, 0.52), (0, 0, 0), lambda w, h, r: stone(w, h, r, SARCO, 4, 0), seed=7, foot=0.3)
    rings = [(1.55, 0.05, 0.05), (1.5, 0.12, 0.11), (1.4, 0.16, 0.15), (1.24, 0.15, 0.145), (1.17, 0.2, 0.16), (1.06, 0.34, 0.2), (0.86, 0.37, 0.215), (0.4, 0.35, 0.205), (0.1, 0.28, 0.18)]
    sides, half = 14, 7
    front = patch(effigy, 1.0 * PPM, 1.55 * PPM, 1)
    back = patch(shroud, 1.0 * PPM, 1.45 * PPM, 1)

    def point(r, i):
        t = i / sides * math.tau
        x, z = -math.cos(t) * r[1], math.sin(t) * r[2]
        return np.array((x, r[0], z * (1 if z > 0 else 0.55)))

    def arc(r, i):                      # metres along the front from its middle
        k = i - half / 2
        return sum(np.linalg.norm(point(r, half / 2 + abs(k) * (j + 1) / 8) - point(r, half / 2 + abs(k) * j / 8)) for j in range(8)) * (1 if k > 0 else -1)
    for k in range(len(rings) - 1):
        for i in range(sides):
            q = [(k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i)]
            p = [point(rings[a], b) for a, b in q]
            n = [np.array((-math.cos(b / sides * math.tau), 0.35 if a < 2 or a == 5 else 0.0, math.sin(b / sides * math.tau))) for a, b in q]
            if i < half:
                uv, box = [(0.5 + arc(rings[a], b), 1 - rings[a][0] / 1.55) for a, b in q], front
            else:
                uv, box = [((b - half) / half, 1 - (rings[a][0] - 0.1) / 1.45) for a, b in q], back
            for t in ((0, 1, 2), (0, 2, 3)):
                m.tri([p[u] for u in t], [uv[u] for u in t], box, [n[u] for u in t], [0.2 if q[u][0] == len(rings) - 1 else 0 for u in t])
    top = [point(rings[0], i) for i in range(sides)]
    for i in range(1, sides - 1):
        m.tri((top[0], top[i], top[i + 1]), ((0.5, 0.01),) * 3, front, [(0, 1, 0)] * 3)


def chest_of_stone(m, L, W, H, side, floor=0.2, wall=0.075):
    """An open stone coffin lying along x."""
    x, z = L / 2, W / 2
    X, Z = x - wall, z - wall
    m.quad((-x, H, z), (x, H, z), (x, 0, z), (-x, 0, z), side, 1, (0, 0, 1), (0, 0, 0.25, 0.25))
    m.quad((x, H, -z), (-x, H, -z), (-x, 0, -z), (x, 0, -z), side, 2, (0, 0, -1), (0, 0, 0.25, 0.25))
    for s in (1, -1):
        m.quad((s * x, H, s * z), (s * x, H, -s * z), (s * x, 0, -s * z), (s * x, 0, s * z), stone, 8, (s, 0, 0), (0, 0, 0.25, 0.25))
        m.quad((-x, H, s * Z if s < 0 else z), (x, H, s * Z if s < 0 else z), (x, H, -z if s < 0 else Z), (-x, H, -z if s < 0 else Z), rimtop, 1, (0, 1, 0))
        m.quad((min(s * X, s * x), H, -Z), (max(s * X, s * x), H, -Z), (max(s * X, s * x), H, Z), (min(s * X, s * x), H, Z), rimtop, 2, (0, 1, 0))
        m.quad((-X, H, s * Z), (X, H, s * Z), (X, floor, s * Z), (-X, floor, s * Z), inside, 1, (0, 0, -s))
        m.quad((s * X, H, -Z), (s * X, H, Z), (s * X, floor, Z), (s * X, floor, -Z), inside, 2, (-s, 0, 0))
    m.quad((-X, floor, -Z), (X, floor, -Z), (X, floor, Z), (-X, floor, Z), inside, 3, (0, 1, 0))


def coffin_open():
    m = Model("rooms_coffin_open")
    chest_of_stone(m, 1.34, 0.68, 0.6, panel)
    m.place = turn(roll=90, at=(0, 0.36, 0))        # the head lies to the west
    rings = [(0.53, 0.03, 0.03, 0), (0.48, 0.1, 0.1, 0), (0.38, 0.12, 0.11, 0), (0.29, 0.1, 0.1, 0), (0.22, 0.13, 0.2, 0), (0.05, 0.15, 0.21, 0), (-0.25, 0.12, 0.16, 0), (-0.45, 0.09, 0.11, 0), (-0.53, 0.05, 0.08, 0)]
    m.lathe(rings, 8, wrap, 1)


def slab(m, L, W, T, seed, broken):
    """A piece of a lid lying flat, its broken end toward +x."""
    x, z = L / 2, W / 2
    edge = [(-x, z), (x - broken[0], z), (x - broken[1], z * 0.35), (x - broken[2], -z * 0.3), (x - broken[3], -z), (-x, -z)]
    box = patch(stone, L * PPM, W * PPM, seed)
    uv = lambda q: ((q[0] + x) / L, (q[1] + z) / W)
    for y, up in ((T, 1), (0, -1)):
        for i in range(1, 5):
            t = (edge[0], edge[i], edge[i + 1])
            m.tri([(q[0], y, q[1]) for q in t], [uv(q) for q in t], box, [(0, up, 0)] * 3, (0, 0, 0) if up > 0 else (0.5,) * 3)
    for i in range(6):
        a, b = edge[i], edge[(i + 1) % 6]
        A, B, C, D = (np.array((q[0], y, q[1])) for q, y in ((a, T), (b, T), (b, 0), (a, 0)))
        m.quad(A, B, C, D, rimtop if i in (0, 4, 5) else ragged, 3, outward(A, B, C, np.array((0, T / 2, 0))))


def coffin_broken():
    m = Model("rooms_coffin_broken")
    chest_of_stone(m, 1.2, 0.64, 0.56, arcade)
    m.place = turn(yaw=-8, roll=-52, at=(0.72, 0.29, 0.02))
    slab(m, 0.72, 0.62, 0.07, 9, (0.0, 0.08, 0.02, 0.12))
    m.place = turn(yaw=172, roll=-58, at=(-0.68, 0.27, 0.0))
    slab(m, 0.64, 0.6, 0.07, 10, (0.1, 0.0, 0.09, 0.03))
    for x, z, s, yaw in ((0.34, 0.45, 0.14, 25), (-0.2, 0.42, 0.09, 60), (-0.42, 0.46, 0.11, 5)):
        m.place = turn(yaw=yaw, roll=10, at=(x, -0.015, z))
        m.box((s, s * 0.6, s * 0.8), (0, 0, 0), stone, seed=6)


def urns():
    m = Model("rooms_urns")
    big = [(0.62, 0.135), (0.57, 0.115), (0.52, 0.12), (0.4, 0.185), (0.24, 0.175), (0.0, 0.1)]
    small = [(0.4, 0.095), (0.365, 0.078), (0.32, 0.085), (0.23, 0.13), (0.12, 0.12), (0.0, 0.07)]
    for k, (x, z, rings) in enumerate(((-0.29, -0.16, big), (0.09, -0.27, big), (0.31, 0.07, big), (-0.13, 0.2, small), (0.15, 0.33, small))):
        m.place = turn(yaw=k * 50, at=(x, 0, z))
        m.lathe(rings, 9, clay, 1 if rings is big else 2, foot=0.3)
        top, r = rings[0]
        m.lathe([(top, r), (top - 0.004, r - 0.025)], 9, rimtop_clay, 1)
        m.lathe([(top - 0.004, r - 0.025), (top - 0.11, r - 0.05)], 9, dark, 1, inward=True)
        m.disc(top - 0.11, r - 0.05, 9, dark, 1)


def rimtop_clay(w, h, rng):
    return CLAY, np.full((h, w), 6.0)


def embalming_table():
    """A stone table on four legs with a wrapped body on it and a jar under it."""
    m = Model("rooms_embalming_table")
    for x in (-0.55, 0.55):
        for z in (-0.2, 0.2):
            m.box((0.17, 0.58, 0.17), (x, 0, z), sandstone, seed=1, foot=0.3, taper=(0.75, 0.75))
            m.box((0.22, 0.09, 0.22), (x, 0, z), sandstone, seed=2, foot=0.3)
    m.box((1.36, 0.07, 0.6), (0, 0.58, 0), sandstone, seed=3, bottom=True)
    m.box((1.42, 0.09, 0.66), (0, 0.65, 0), sandstone, seed=4, bottom=True)
    m.box((0.12, 0.09, 0.34), (-0.56, 0.74, 0), sandstone, seed=5)          # a rest for the head
    m.place = turn(roll=90, at=(0.04, 0.86, 0))
    rings = [(0.62, 0.03, 0.03, 0), (0.57, 0.1, 0.095, 0), (0.46, 0.115, 0.11, 0), (0.37, 0.085, 0.09, 0), (0.3, 0.12, 0.2, 0), (0.08, 0.135, 0.205, 0), (-0.22, 0.12, 0.16, 0), (-0.46, 0.09, 0.12, 0), (-0.55, 0.12, 0.1, 0), (-0.6, 0.06, 0.06, 0)]
    m.lathe(rings, 10, wrap, 3)
    for x, z, s in ((-0.14, 0.05, 1.0), (0.16, -0.06, 0.85)):
        m.place = turn(yaw=x * 200, at=(x, 0, z))
        m.lathe([(0.36 * s, 0.04), (0.33 * s, 0.09), (0.27 * s, 0.085), (0.22 * s, 0.12), (0.1 * s, 0.11), (0.0, 0.07)], 9, clay, 2, foot=0.3)


def sand_rubble():
    """Fallen blocks of a sandstone floor and a drum of a column."""
    m = Model("rooms_sand_rubble")
    for x, y, z, sx, sy, sz, yaw, pitch, roll in ((-0.2, -0.03, -0.12, 0.5, 0.38, 0.42, 20, 6, -8), (0.24, -0.04, -0.2, 0.42, 0.3, 0.44, -35, -10, 5),
            (0.0, 0.3, -0.16, 0.44, 0.27, 0.36, 48, 14, 9), (-0.3, -0.03, 0.27, 0.28, 0.2, 0.26, 62, 0, 12), (0.4, -0.02, 0.12, 0.2, 0.15, 0.17, 10, 8, 0), (-0.02, -0.02, 0.42, 0.16, 0.12, 0.13, 30, 0, 6)):
        m.place = turn(yaw, pitch, roll, (x, y, z))
        m.box((sx, sy, sz), (0, 0, 0), sandstone if sx > 0.42 else sandbreak, seed=round(sx * 50), foot=0.25, bottom=True)
    m.place = turn(yaw=25, roll=90, at=(0.32, 0.16, 0.24))
    m.lathe([(0.19, 0.165), (-0.19, 0.17)], 10, sandstone, 6)
    m.disc(0.19, 0.165, 10, sandbreak, 7)
    m.disc(-0.19, 0.17, 10, sandbreak, 8, up=-1)


def head(m, at, yaw, pitch=0, roll=0, size=1.0):
    s = size
    m.place = turn(yaw, pitch, roll, at)
    rings = [(0.158, 0.002, 0.003, -0.02), (0.151, 0.044, 0.06, -0.018), (0.134, 0.064, 0.086, -0.014), (0.108, 0.075, 0.102, -0.01),
             (0.088, 0.076, 0.106, -0.006), (0.07, 0.069, 0.092, 0.0), (0.05, 0.058, 0.074, 0.008), (0.03, 0.043, 0.054, 0.018)]
    m.lathe([tuple(c * s for c in r) for r in rings], 12, skull, 1)
    m.box((0.066 * s, 0.036 * s, 0.05 * s), (0, 0.0, 0.043 * s), teeth, bone, seed=1, taper=(1.12, 1.1))


def rib(m, at, yaw, r, tall):
    """One curved bone, three straight pieces long."""
    m.place = turn(yaw, 0, 0, at)
    pts = [np.array((math.cos(a) * r, math.sin(a) * tall, 0)) for a in (0.1, 1.0, 1.9, 2.7)]
    for a, b in zip(pts, pts[1:]):
        d = b - a
        across = np.array((-d[1], d[0], 0)) / np.linalg.norm(d) * 0.013
        for z, s in ((0.013, 1), (-0.013, -1)):
            m.quad(a + across + (0, 0, z), b + across + (0, 0, z), b - across + (0, 0, z), a - across + (0, 0, z), bone, 2, (0, 0, s))
        m.quad(a + across + (0, 0, -0.013), b + across + (0, 0, -0.013), b + across + (0, 0, 0.013), a + across + (0, 0, 0.013), bone, 3, across if across[1] > 0 else -across)


def bones():
    m = Model("rooms_skull")
    head(m, (0, 0, 0), 15, roll=8, size=1.1)
    m = Model("rooms_skull_ribs")
    head(m, (-0.13, 0, 0.03), -20, roll=-10, size=1.05)
    for i, (x, r, h) in enumerate(((0.05, 0.075, 0.12), (0.1, 0.085, 0.14), (0.15, 0.08, 0.125), (0.2, 0.065, 0.1))):
        rib(m, (x + 0.02, 0, -0.02), 78 + i * 4, r, h)
    m.place = turn(yaw=28, at=(0.1, 0, 0.13))
    m.box((0.2, 0.025, 0.028), (0, 0, 0), bone, seed=4)
    m = Model("rooms_skull_pile")
    for x, y, z, yaw, roll in ((-0.12, 0, -0.03, -30, 6), (0.1, 0, -0.07, 25, -8), (0.02, 0, 0.12, 5, 10), (-0.005, 0.13, 0.0, -12, -4)):
        head(m, (x, y, z), yaw, roll=roll)


def sewer_pile():
    """Skulls that have rolled apart, with loose long bones. The face of the front one looks along +z, out of its corner."""
    m = Model("rooms_sewer_skulls")
    for x, y, z, yaw, pitch, roll, size in ((0.05, 0.0, 0.1, 6, 14, 9, 1.08), (-0.15, 0.01, 0.0, -48, -10, 24, 0.98), (0.17, 0.02, -0.07, 62, 8, -30, 0.95), (0.0, 0.125, -0.04, 18, 22, -14, 1.0)):
        head(m, (x, y, z), yaw, pitch, roll, size)
    m.place = turn()
    for a, b in (((-0.3, 0.015, 0.14), (-0.06, 0.02, 0.24)), ((0.14, 0.015, 0.26), (0.33, 0.05, 0.04)), ((-0.26, 0.02, -0.12), (-0.02, 0.09, -0.16))):
        bar(m, a, b, 0.026, bone, 6)
        for end in (a, b):
            m.place = turn(yaw=30, at=(end[0], max(0.0, end[1] - 0.02), end[2]))
            m.box((0.05, 0.036, 0.042), (0, 0, 0), bone, seed=5)
            m.place = turn()


def lump(m, at, size, seed, paint=chunk, rough=0.2, top=0.36):
    """A broken stone: a box with every corner pushed about."""
    rng = np.random.default_rng(seed)
    m.place = turn(yaw=float(rng.uniform(0, 360)), pitch=float(rng.uniform(-14, 14)), roll=float(rng.uniform(-14, 14)), at=at)
    x, y, z = size * 1.1, size * 0.62, size * 0.85
    c = {}
    for i in (0, 1):
        for j in (0, 1):
            for k in (0, 1):
                s = (top if j else 0.5)
                c[i, j, k] = np.array(((i * 2 - 1) * x * s, j * y, (k * 2 - 1) * z * s)) + rng.uniform(-rough, rough, 3) * size
    mid = np.array((0, y / 2, 0))
    for f in (((0, 1, 1), (1, 1, 1), (1, 0, 1), (0, 0, 1)), ((1, 1, 1), (1, 1, 0), (1, 0, 0), (1, 0, 1)), ((1, 1, 0), (0, 1, 0), (0, 0, 0), (1, 0, 0)), ((0, 1, 0), (0, 1, 1), (0, 0, 1), (0, 0, 0)), ((0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1))):
        a, b, d, e = (c[q] for q in f)
        w = round(size * PPM)
        box = patch(paint, w, w * 0.8, seed % 2)
        for t, uv in (((a, b, d), ((0, 0), (1, 0), (1, 1))), ((a, d, e), ((0, 0), (1, 1), (0, 1)))):
            n = outward(*t, mid)
            m.tri(t, uv, box, [n] * 3)


def rubble():
    m = Model("rooms_rubble")
    for k, (x, y, z, s) in enumerate(((-0.02, 0.1, -0.06, 0.28), (-0.24, -0.02, -0.03, 0.22), (0.2, -0.02, -0.12, 0.24), (0.02, -0.02, 0.18, 0.24), (-0.2, -0.02, 0.2, 0.17), (0.25, -0.02, 0.12, 0.18), (0.0, -0.02, -0.28, 0.2), (0.4, -0.02, 0.02, 0.1), (-0.4, -0.02, 0.12, 0.1))):
        lump(m, (x, y, z), s * 1.06, 20 + k, chunk, 0.09, 0.4)
    # Rubbish among the stones: two broken planks and a bone.
    m.place = turn()
    bar(m, (-0.42, 0.02, 0.22), (-0.06, 0.25, 0.12), 0.05, beam, 4)
    bar(m, (0.1, 0.03, 0.3), (0.46, 0.05, 0.14), 0.045, beam, 5)
    bar(m, (0.1, 0.2, 0.05), (0.27, 0.13, 0.16), 0.03, bone, 6)
    m = Model("rooms_block")
    m.place = turn(yaw=20, roll=4, at=(0, -0.01, 0))
    m.box((0.18, 0.13, 0.15), (0, 0, 0), lambda w, h, r: stone(w, h, r, SARCO, 3, 0), seed=11)


# ---- the snowed-in camp

def crates():
    m = Model("rooms_snow_crate")
    m.box((0.76, 0.76, 0.76), (0, 0, 0), crate, seed=1, foot=0.2)
    snowcap(m, 0.8, 0.8, 0.76, 0.1, 3)
    m = Model("rooms_snow_crate_low")
    m.box((0.78, 0.5, 0.7), (0, 0, 0), crate, seed=3, foot=0.2)
    snowcap(m, 0.82, 0.74, 0.5, 0.1, 4)


def one_barrel(m, at, yaw, seed, s=1.0):
    m.place = turn(yaw=yaw, at=at)
    rings = [(0.74 * s, 0.255 * s), (0.56 * s, 0.3 * s), (0.36 * s, 0.312 * s), (0.17 * s, 0.295 * s), (0.0, 0.25 * s)]
    m.lathe(rings, 12, staves, seed, foot=0.25)
    m.lathe([(0.77 * s, 0.25 * s), (0.69 * s, 0.278 * s)], 12, snowside, 2)
    m.disc(0.77 * s, 0.25 * s, 12, snow, 5 + seed, dome=0.055 * s)


def barrels():
    one_barrel(Model("rooms_snow_barrel"), (0, 0, 0), 0, 1, 1.12)
    m = Model("rooms_snow_barrels")
    for k, (x, z) in enumerate(((-0.29, -0.15), (0.29, -0.19), (0.02, 0.32))):
        one_barrel(m, (x, 0, z), k * 47, 1 + k % 2, 0.94)


def log(m, x, y, r, L, seed, snowed):
    """A log along z, sawn at both ends, with snow on its back if the sky sees it."""
    m.place = turn(pitch=90, at=(x, y, 0))
    m.lathe([(L / 2, r), (-L / 2, r)], 7, bark, seed % 2)
    m.disc(L / 2, r, 7, cut, seed % 3)
    m.disc(-L / 2, r, 7, cut, seed % 3, up=-1)
    if not snowed:
        return
    m.place = turn(at=(x, y, 0))
    lo, hi = (math.radians(a) for a in snowed)

    def point(u, v):
        a = lo + (hi - lo) * u
        up = 0.012 if u in (0, 1) else 0.03
        return (math.sin(a) * (r + up), math.cos(a) * (r + up), (v - 0.5) * (L + 0.02))
    m.sheet(4, 1, point, patchy, 8 + seed % 3)


def woodpile():
    m = Model("rooms_snow_woodpile")
    r = 0.098
    for row, count in enumerate((6, 5, 4, 3)):
        for i in range(count):
            snowed = (-52, 52) if row == 3 else (-62, -6) if i == 0 else (6, 62) if i == count - 1 else None
            log(m, (i - (count - 1) / 2) * r * 2.02, r + row * r * 1.74, r, 0.86 + 0.05 * ((row * 3 + i * 2) % 3 - 1), row * 5 + i, snowed)


def wheel(m, at, r, width):
    n = 14
    m.place = turn(pitch=90, at=at)     # the axle runs along z
    inner = r - 0.07
    m.lathe([(width / 2, r), (-width / 2, r)], n, tyre, 1, smooth=False)
    m.lathe([(width / 2, inner), (-width / 2, inner)], n, tyre, 2, smooth=False, inward=True)
    for y, s in ((width / 2, 1), (-width / 2, -1)):
        for i in range(n):
            a, b = i / n * math.tau, (i + 1) / n * math.tau
            p = [np.array((-math.sin(t) * q, y, -math.cos(t) * q)) for t, q in ((a, r), (b, r), (b, inner), (a, inner))]
            m.quad(*p, beam, 1, (0, s, 0))
    m.lathe([(width / 2 + 0.03, 0.05), (width / 2 + 0.028, 0.065), (-width / 2 - 0.03, 0.065)], 8, tyre, 3)
    m.disc(width / 2 + 0.03, 0.05, 8, hub, 1)
    m.disc(-width / 2 - 0.03, 0.05, 8, hub, 1, up=-1)
    base, at0 = m.place
    for k in range(8):
        a = math.radians(k * 45 + 10)
        spin = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
        m.place = (base @ spin, at0)
        w, t = 0.02, 0.018
        for y, s in ((t, 1), (-t, -1)):
            m.quad((0.06, y, -w), (inner, y, -w), (inner, y, w), (0.06, y, w), beam, 2, (0, s, 0))
        for z, s in ((w, 1), (-w, -1)):
            m.quad((0.06, t, z), (inner, t, z), (inner, -t, z), (0.06, -t, z), beam, 3, (0, 0, s))


def hub(w, h, rng):
    s = np.full((h, w), 4.0)
    s[: h // 2] = 6
    return IRON, s


def bar(m, a, b, t, paint=beam, seed=4):
    """A square bar from a to b."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    s = np.cross(d, (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0))
    s = s / np.linalg.norm(s) * t / 2
    u = np.cross(s, d)
    u = u / np.linalg.norm(u) * t / 2
    for p, q in ((s, u), (u, -s), (-s, -u), (-u, s)):
        m.quad(a + p + q, b + p + q, b + p - q, a + p - q, paint, seed, p)
    for e, k in ((a, -d), (b, d)):
        m.quad(e + u - s, e + u + s, e - u + s, e - u - s, paint, seed + 1, k)


def wagon():
    """A two-wheeled hand cart with snow in its bed. The shafts run to +x and rest in the snow."""
    m = Model("rooms_snow_wagon")
    tilt = turn(roll=-7, at=(-0.18, 0.62, 0))
    x, z, H, t = 0.52, 0.31, 0.44, 0.045
    m.place = tilt
    flare = 0.07
    corner = lambda sx, sz, y, g=0.0: np.array((sx * (x + flare * y / H - g), y, sz * (z + flare * y / H - g)))
    for a, b, n in (((-1, 1), (1, 1), (0, 0, 1)), ((1, -1), (-1, -1), (0, 0, -1)), ((1, 1), (1, -1), (1, 0, 0)), ((-1, -1), (-1, 1), (-1, 0, 0))):
        m.quad(corner(*a, H), corner(*b, H), corner(*b, 0), corner(*a, 0), boards, 1, n, (0, 0, 0.2, 0.2))
        m.quad(corner(*b, H, t), corner(*a, H, t), corner(*a, 0.04, t), corner(*b, 0.04, t), boards, 2, [-c for c in n], (0.1, 0.1, 0.35, 0.35))
        p = [corner(*a, H + 0.035, t + 0.01), corner(*b, H + 0.035, t + 0.01), corner(*b, H, -0.012), corner(*a, H, -0.012)]
        m.quad(*p, snow, 9, (n[0] * 0.5, 1, n[2] * 0.5))
        m.quad(corner(*b, H + 0.035, t + 0.01), corner(*a, H + 0.035, t + 0.01), corner(*a, H - 0.02, t), corner(*b, H - 0.02, t), snowside, 4, [-c for c in n])
    m.quad((-x, 0, -z), (x, 0, -z), (x, 0, z), (-x, 0, z), boards, 3, (0, -1, 0), (0.4,) * 4)
    rng = np.random.default_rng(5)
    lift = rng.uniform(-0.025, 0.025, (5, 5))
    m.sheet(4, 4, lambda u, v: ((u - 0.5) * 1.06, 0.2 + 0.12 * abs(u - 0.45) + 0.1 * (2 * v - 1) ** 2 + lift[int(v * 4)][int(u * 4)], (v - 0.5) * 0.66), snow, 10)
    for s in (1, -1):
        bar(m, (-0.5, -0.03, s * 0.24), (0.5, -0.03, s * 0.24), 0.06)
        for q in (-0.38, 0.38):         # posts that hold the side boards
            m.quad((q - 0.03, H, s * (z + flare + 0.012)), (q + 0.03, H, s * (z + flare + 0.012)), (q + 0.03, 0, s * (z + 0.012)), (q - 0.03, 0, s * (z + 0.012)), beam, 6, (0, 0, s))
    m.place = STILL
    for s in (1, -1):
        a, b = np.array((0.3, 0.55, s * 0.25)), np.array((1.02, 0.2, s * 0.27))
        bar(m, a, b, 0.05)
        up = np.array((0.02, 0.028, 0))
        m.quad(a + up - (0, 0, 0.028), b + up - (0, 0, 0.028), b + up + (0, 0, 0.028), a + up + (0, 0, 0.028), snow, 11, (0.4, 1, 0))
    bar(m, (0.95, 0.235, -0.32), (0.95, 0.235, 0.32), 0.045)
    bar(m, (-0.2, 0.5, -0.46), (-0.2, 0.5, 0.46), 0.06)
    wheel(m, (-0.2, 0.5, 0.45), 0.5, 0.07)
    wheel(m, (-0.2, 0.5, -0.45), 0.5, 0.07)


def drift(name, rx, rz, tall, seed):
    """A low patch of drifted snow with a ragged, tufted edge."""
    m = Model(name)
    rng = np.random.default_rng(seed)
    lift = rng.uniform(0.75, 1.2, (7, 7))

    def point(u, v):
        x, z = u * 2 - 1, v * 2 - 1
        r = min(1.0, math.hypot(x, z))
        return (x * rx, 0.012 + tall * (1 - r * r) ** 1.5 * lift[round(v * 6)][round(u * 6)], z * rz)
    m.sheet(6, 6, point, tufts, seed)


def build():
    models.clear()
    column(), column_broken(), coffin(), coffin_open(), coffin_broken(), urns(), bones(), sewer_pile(), rubble()
    embalming_table(), sand_rubble()
    crates(), barrels(), woodpile(), wagon()
    drift("rooms_drift_a", 0.25, 0.18, 0.06, 1)
    drift("rooms_drift_b", 0.36, 0.34, 0.1, 2)
    drift("rooms_drift_c", 0.34, 0.24, 0.075, 3)


def main():
    build()
    pack()
    build()
    Image.fromarray(atlas).save(HERE / "rooms_atlas.png")
    for name, ramps in (("palette_rooms_snow", SNOWY), ("palette_rooms_sewer", SEWER), ("palette_rooms", RAMPS)):
        pal = np.zeros((16, 8, 3), np.uint8)
        for row, ramp in ramps.items():
            pal[row] = [[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in ramp.split()]
        Image.fromarray(pal).save(HERE / f"{name}.png")
    step, row = atlas[..., 0] // 32, atlas[..., 1] // 16
    view = np.where(atlas[..., 3:] > 0, pal[row, step], np.uint8(255 // 2))
    Image.fromarray(view.astype(np.uint8)).resize((SIZE * 2, SIZE * 2), 0).save(HERE / "rooms_atlas_view.png")
    (HERE / "rooms_meshes.json").write_text(json.dumps({m.name: {"v": m.v, "n": m.n, "uv": m.uv, "shade": m.shade} for m in models}), encoding="utf-8")
    for m in models:
        v = np.array(m.v)
        print(f"{m.name:24} {len(v) // 3:4} tris  {np.round(v.min(0), 2)} to {np.round(v.max(0), 2)}")


if __name__ == "__main__":
    main()
