"""Cut stone, gathered plane by plane. Metres."""
import math
import random

from mathutils import Vector


def at(table, y):
    """The table's value at y, on straight lines between its rows."""
    for (y0, a), (y1, b) in zip(table, table[1:]):
        if y <= y1:
            return a + (b - a) * max(0.0, (y - y0) / (y1 - y0))
    return table[-1][1]


class Block:
    def __init__(self):
        self.tris = []

    def face(self, points, out):
        p = [Vector(q) for q in points]
        n = sum(((p[i] - p[0]).cross(p[i + 1] - p[0]) for i in range(1, len(p) - 1)), Vector())
        if n.dot(Vector(out)) < 0:
            p.reverse()
        self.tris += [(p[0], p[i], p[i + 1]) for i in range(1, len(p) - 1)]

    def quad(self, a, b, c, d, out):
        """Four corners in turn, bent along the crease that stands out more."""
        a, b, c, d = map(Vector, (a, b, c, d))
        if ((a + c) - (b + d)).dot(Vector(out)) >= 0:
            self.face([a, b, c], out), self.face([a, c, d], out)
        else:
            self.face([b, c, d], out), self.face([b, d, a], out)

    def skin(self, rings, closed=True, inward=False, caps=(False, False)):
        for a, b in zip(rings, rings[1:]):
            mid = sum((Vector(p) for p in (*a, *b)), Vector()) / (2 * len(a))
            for i in range(len(a) if closed else len(a) - 1):
                j = (i + 1) % len(a)
                c = (Vector(a[i]) + Vector(a[j]) + Vector(b[i]) + Vector(b[j])) / 4 - mid
                self.quad(a[i], a[j], b[j], b[i], -c if inward else c)
        for ring, other, cap in ((rings[0], rings[1], caps[0]), (rings[-1], rings[-2], caps[1])):
            if cap:
                self.face(ring, sum((Vector(p) for p in ring), Vector()) - sum((Vector(p) for p in other), Vector()))

    def limb(self, points, sizes, caps=(True, True), across=None):
        """A squared length of stone through the points. sizes: half width and half height at each."""
        rings = []
        for k, p in enumerate(points):
            a, b = Vector(points[max(k - 1, 0)]), Vector(points[min(k + 1, len(points) - 1)])
            along = (b - a).normalized()
            side = Vector(across) if across else along.cross(Vector((0, 1, 0)) if abs(along.y) < 0.95 else Vector((0, 0, 1)))
            side = (side - along * side.dot(along)).normalized()
            up = side.cross(along)
            w, h = sizes[k]
            rings.append([Vector(p) + side * (w * x) + up * (h * y) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        self.skin(rings, caps=caps)


def pleats(start, stop, folds, rng, uneven=0.25):
    """Angles from start to stop with flat ridges and narrow valleys: (degrees, 1 for a ridge or 0 for a valley, its share of depth)."""
    widths = [rng.uniform(1 - uneven, 1 + uneven) for _ in range(folds)]
    a, out = start, []
    for w in widths:
        step = (stop - start) * w / sum(widths)
        deep = rng.uniform(1 - uneven, 1 + uneven * 0.6)
        out += [(a, 0, deep), (a + step * 0.24, 1, deep), (a + step * 0.78, 1, deep)]
        a += step
    return out
