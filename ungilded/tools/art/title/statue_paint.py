"""Lays the title statue's stone the way the chapel's own is painted: 64 pixels a metre, one flat tone to a plane, broken light
runs on its edges, a dark line where two pieces meet and a few squared patches. Her face and hands have 128."""
import math

import bpy
import numpy as np
from mathutils import Vector

import statue_shapes as S

WIDE = 256
MOSS = ["2f3a2c", "3e4c36"]
FINE = ("face", "hands", "palms", "hair", "sign")


def ppm(part):
    return 128.0 if part in FINE else 64.0


def islands(at, parts):
    """Groups of touching faces that look the same way, as lists of faces, with the axis each looks along."""
    raw = np.cross(at[:, 1] - at[:, 0], at[:, 2] - at[:, 0])
    # The front shows most, so a slanted face goes with it.
    axis = np.argmax(np.abs(raw) * np.array([0.8, 0.75, 1.25]), axis=1)
    sign = np.sign(raw[np.arange(len(raw)), axis]).astype(int)
    look = axis * 2 + (sign > 0)
    edges, keys = {}, np.round(at * 20000).astype(int)
    for i in range(len(at)):
        k = [tuple(q) for q in keys[i].tolist()]
        for a in range(3):
            edges.setdefault((parts[i], frozenset((k[a], k[(a + 1) % 3]))), []).append(i)
    beside = [[] for _ in at]
    for g in edges.values():
        for a in g:
            beside[a] += [b for b in g if b != a]
    for i, name in enumerate(parts):
        # The face is painted from the front, whole.
        if name == 'face' and raw[i][2] > 0:
            look[i] = 5
    # A lone face takes its neighbours' side.
    for _ in range(4):
        for i, near in enumerate(beside):
            if near and sum(look[j] == look[i] for j in near) == 0:
                look[i] = look[near[0]]
            elif len(near) >= 3 and sum(look[j] == look[i] for j in near) == 1:
                others = [look[j] for j in near if look[j] != look[i]]
                if others.count(others[0]) == 2 and raw[i][others[0] // 2] * (1 if others[0] % 2 else -1) > 0:
                    look[i] = others[0]
    group, out = [-1] * len(at), []
    for i in range(len(at)):
        if group[i] >= 0:
            continue
        stack, mine = [i], []
        group[i] = len(out)
        while stack:
            a = stack.pop()
            mine.append(a)
            for b in beside[a]:
                if group[b] < 0 and look[b] == look[i]:
                    group[b] = len(out)
                    stack.append(b)
        out.append((mine, int(look[i])))
    return out


def lay(at, parts):
    """Where each corner lies on the texture, in pixels, and the texture's height."""
    uv, boxes = np.zeros((len(at), 3, 2)), []
    for mine, look in islands(at, parts):
        a = look // 2
        u, v = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[a]
        q = np.stack([at[mine][:, :, u], -at[mine][:, :, v]], axis=2) * ppm(parts[mine[0]])
        low = np.floor(q.reshape(-1, 2).min(0))
        uv[mine] = q - low
        w, h = np.ceil(q.reshape(-1, 2).max(0) - low).astype(int) + 1
        boxes.append((h, w, mine))
    boxes.sort(key=lambda b: (-b[0], -b[1]))
    x = y = tall = 0
    for h, w, mine in boxes:
        if x + w + 2 > WIDE:
            x, y, tall = 0, y + tall, 0
        uv[mine] += (x + 1, y + 1)
        x, tall = x + w + 2, max(tall, h + 2)
    return uv, int(math.ceil((y + tall) / 64) * 64)


def texels(uv, high):
    """The face and the place in it of every pixel the statue uses."""
    owner, share = np.full((high, WIDE), -1), np.zeros((high, WIDE, 3))
    miss = np.full((high, WIDE), 1e9)
    for i, t in enumerate(uv):
        x0, y0 = np.floor(t.min(0) - 0.6).astype(int)
        x1, y1 = np.ceil(t.max(0) + 0.6).astype(int)
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        a, b, c = t
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(area) < 1e-9:
            continue
        w1 = ((gx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (gy - a[1])) / area
        w2 = ((b[0] - a[0]) * (gy - a[1]) - (gx - a[0]) * (b[1] - a[1])) / area
        w = np.stack([1 - w1 - w2, w1, w2], axis=2)
        inside = np.clip(w, 0, 1)
        inside /= inside.sum(2, keepdims=True)
        far = np.hypot(*(np.moveaxis(inside @ t, 2, 0) - np.stack([gx, gy])))
        s = (slice(y0, y1), slice(x0, x1))
        near = (far < 1.0) & (far < miss[s])
        owner[s][near], miss[s][near], share[s][near] = i, far[near], inside[near]
    return owner, share


def rays(n=20):
    out = []
    for i in range(n):
        z = 1 - (i + 0.5) / n * 0.95
        a = i * 2.39996
        out.append((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z))
    return out


RAYS = rays()


def closed(p, n, tree):
    """How shut in the stone is at p, 0 to 1, and whether an edge stands beside it."""
    side = n.cross(Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))).normalized()
    up = side.cross(n)
    reach, shut = 0.060, 0.0
    for a, b, c in RAYS:
        hit = tree.ray_cast(p + n * 0.0015, side * a + up * b + n * c, reach)
        if hit[0] is not None:
            shut += (1 - hit[3] / reach) ** 0.5
    edge = False
    for d in (side, -side, up, -up):
        hit = tree.ray_cast(p + d * 0.013 + n * 0.006, -n, 0.03)
        edge |= hit[0] is None or hit[3] > 0.013
    return shut / len(RAYS), edge


def features(p, s):
    """Her face's drawn lines, in pixels of 1/128 m: lowered lids, the side of the nose, the mouth."""
    x, y, z = S.unbowed(p)
    fx, fy = s["face"]
    if z < 0.02:
        return None
    u, v = int(abs(x) / fx * 128), math.floor((p.y - S.bowed(0, 0, 0.055).y) / fy * 128)
    # A lid hangs in the middle and rises to both ends.
    if (u, v) in ((3, -1), (4, -1), (2, 0), (5, 0)):
        return 1
    if (u, v) in ((3, 0), (4, 0)):
        return 5
    if (u, v) in ((1, -4),):
        return 2
    if (u, v) in ((0, -7), (1, -7)):
        return 2
    return None


def paint(at, flat, parts, tree, path, s):
    uv, high = lay(at, parts)
    owner, share = texels(uv, high)
    palette = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in s["stone"] + MOSS], np.uint8)
    rng = np.random.default_rng(9)
    broad, small = rng.random((40, 40, 40)), rng.random((97, 97, 97))
    pick = np.zeros((high, WIDE), int)
    for y, x in zip(*np.nonzero(owner >= 0)):
        i, w = owner[y, x], share[y, x]
        p, n, part = Vector(w @ at[i]), Vector(flat[i]), parts[i]
        cell = [int(math.floor(c * 64)) for c in p]
        # Patches are wider than high, as on the walls, and run together where two meet.
        patch = broad[(cell[0] // 5) % 40, (cell[1] // 3) % 40, (cell[2] // 5) % 40]
        speck = small[tuple(c % 97 for c in cell)]
        shut, edge = closed(p, n, tree)
        shut *= 0.75 if part == "plinth" else 1.0
        cloth = part in ("gown", "mantle", "veil", "sleeves")
        k = 0 if shut > (0.56 if cloth else 0.66) else 1 if shut > (0.42 if cloth else 0.50) else 2 if shut > (0.28 if cloth else 0.34) else 3
        # Planes that turn from the broken floor's light are a tone down, as the arches' far sides are.
        if k == 3 and cloth and n.x > 0.42:
            k = 2
        if k == 3:
            run = small[(cell[0] // 4) % 97, (cell[1] // 4) % 97, 7]
            if edge and n.y > -0.4 and run < 0.72:
                k = 4
            elif part not in FINE and patch > 0.91:
                k = 2
            elif part not in FINE and patch < 0.05:
                k = 4
        if part == "veil" and p.y < 1.36:
            k = 1 if shut > 0.34 else 2 if shut > 0.17 or n.x > 0.42 else 3
        # The chest behind the bowl stays dim, so that the hands stand out from it.
        if part == "gown" and 0.985 < p.y < 1.105 and p.z > 0:
            k = min(k, 2)
        if part == "lining":
            k = min(k, 1)
        elif part == "hair":
            k = 1 if shut > 0.4 else 2
        elif part == "face":
            k = 4 if shut < 0.52 else 3 if shut < 0.66 else 2
            k = k if (f := features(p, s)) is None else f
        elif part == "hands":
            # Light stone with a dark cut under each finger.
            k = 1 if n.y < -0.45 or shut > 0.62 else 3 if shut > 0.46 else 4
        elif part == "palms":
            k = 1 if abs(p.x) < 0.006 or shut > 0.6 else 2 if shut > 0.3 else 3
        elif part == "sign":
            k = 4 if n.z > 0.8 else 1
        # Her lamp stands to the left of the plinth and has blackened it there.
        soot = math.hypot(p.x + 0.33, (p.y - 0.30) * 0.6)
        if part == "plinth" and p.z > 0 and soot < 0.20:
            k = max(0, k - (2 if soot < 0.12 else 1))
        elif part == "plinth" and (n.y > 0.5 and p.x > 0.12 and patch > 0.55 or p.y < 0.08 and p.x > 0.08 and patch > 0.68) and speck > 0.25:
            k = 6 + int(speck > 0.7)
        pick[y, x] = k
    used = owner >= 0
    for _ in range(2):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            q, u = np.roll(pick, (dy, dx), (0, 1)), np.roll(used, (dy, dx), (0, 1))
            new = u & ~used
            pick[new], used[new] = q[new], True
    img = bpy.data.images.new("statue", WIDE, high)
    rgb = np.ones((high, WIDE, 4), np.float32)
    rgb[:, :, :3] = palette[pick] / 255.0
    img.pixels.foreach_set(rgb[::-1].ravel())
    img.filepath_raw, img.file_format = str(path), "PNG"
    img.save()
    return uv / np.array([WIDE, high]), (WIDE, high)
