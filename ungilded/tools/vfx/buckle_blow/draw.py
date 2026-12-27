"""The buckle's blow on black: one blunt burst, squashed wide, with thick shards and three bits of the buckle.
python tools/vfx/buckle_blow/draw.py, from ungilded/. It writes assets/fx/buckle_blow/blow.png, eight pictures in a row."""
import math

from PIL import Image

W, H = 72, 52
X, Y = 36, 25
FLAT = 0.58
CORE, PALE, WARM, BRASS, DULL, DARK = "fff6df f3dca4 dcb069 a9793f 6f4c2e 3a2a20".split()
RAMP = [CORE, PALE, WARM, BRASS, DULL, DARK]
# A shard: degrees, half width in degrees, how far it reaches.
SHARDS = [(-7, 15, 27), (38, 15, 22), (77, 17, 18), (131, 13, 24), (174, 16, 27), (222, 14, 21), (263, 16, 23), (318, 15, 25)]
# Of each picture: the hole in the middle, where a shard starts, how much of its reach and width is left, steps down the ramp, the burst's size.
PICTURES = [
    (0, 0, 1.00, 1.0, 0, 1.0), (5, 0, 1.06, 1.0, 0, 1.0), (12, 13, 1.12, 0.9, 0, 1.0), (15, 17, 1.18, 0.8, 1, 0.8),
    (20, 20, 1.24, 0.65, 2, 0.6), (23, 23, 1.28, 0.5, 3, 0.4), (99, 99, 0, 0, 4, 0), (99, 99, 0, 0, 5, 0)]
# The buckle: half the frame, its tongue, a corner. Then the way each flies: start, speed, and the pull down.
BITS = [
    (["bbbbbbb.", "bbbbbbbb", "dd...dbb", "......bb", "......bd"], (5, -4), (3.5, -2.9)),
    (["ssssss.", "sdddsss", "ddd...."], (-6, -3), (-3.7, -2.1)),
    (["bbb.", "bbd.", ".bbb", "..dd"], (0, 5), (-1.3, 1.6))]
INK = {"b": WARM, "d": BRASS, "s": "c9c3b4"}
PULL = 0.42


def rgb(ink):
    return tuple(int(ink[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def burst(im, hole, start, reach, width, down, size):
    if not reach:
        return
    for y in range(H):
        for x in range(W):
            dx, dy = x - X, (y - Y) / FLAT
            r, a = math.hypot(dx, dy), math.degrees(math.atan2(dy, dx))
            if r < hole:
                continue
            depth = 11.5 * size - r if start == 0 else -1
            for at, half, far in SHARDS:
                off = abs((a - at + 180) % 360 - 180)
                across = math.radians(half * width - off) * max(r, 9) * (1 if r < far * reach * 0.75 else 0.8)
                along = far * reach - r
                if r >= start * (1 + 0.012 * (at % 7)) and across > 0 and along > 0:
                    depth = max(depth, min(across * 1.5, along * 0.9) + (2.2 if start == 0 else 0.6))
            if depth <= 0:
                continue
            heat = 4 - depth + r * 0.09
            im.putpixel((x, y), rgb(RAMP[max(0, min(5, int(heat) + down))]))


def bits(im, k):
    for n, (rows, at, speed) in enumerate(BITS):
        if k == 0 or k > (7 if n < 2 else 6):
            continue
        x, y = X + at[0] + speed[0] * k, Y + at[1] + speed[1] * k + PULL * k * k
        for _ in range((k + n) // 2 % 4):
            rows = ["".join(c) for c in zip(*rows[::-1])]
        for j, row in enumerate(rows):
            for i, c in enumerate(row):
                place = (round(x) + i - len(row) // 2, round(y) + j - len(rows) // 2)
                if c != "." and 0 <= place[0] < W and 0 <= place[1] < H:
                    ink = INK[c]
                    if k >= 6:
                        ink = DULL if c != "d" else DARK
                    im.putpixel(place, rgb(ink))


sheet = Image.new("RGBA", (W * len(PICTURES), H))
for k, picture in enumerate(PICTURES):
    im = Image.new("RGBA", (W, H))
    burst(im, *picture)
    bits(im, k)
    sheet.paste(im, (k * W, 0))
allowed = {rgb(c) for c in RAMP + list(INK.values())} | {(0, 0, 0, 0)}
assert not {c for _, c in sheet.getcolors(9999)} - allowed
sheet.save("assets/fx/buckle_blow/blow.png")
