"""Draws the first text pictures of the outer maps o4_swing and o7_den.

Run it once to lay a map out, then edit the .txt by hand; a second run writes over those edits.
Usage: python tools/world/draw_hill_maps.py o4_swing|o7_den
"""
import math
import os
import random
import sys

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "world", "screens")
CHARS = "." + "123456789abcdefghijklmnopqrstuvwxyz"


def lerp(a, b, t):
    return a + (b - a) * max(0.0, min(1.0, t))


class Map:
    def __init__(self, width, height, seed):
        self.w, self.h = width, height
        self.rng = random.Random(seed)
        self.cells = [["."] * width for _ in range(height)]
        self.level = [[0.0] * width for _ in range(height)]
        self.keep = set()

    def tiles(self):
        return [(x, y) for y in range(self.h) for x in range(self.w)]

    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.cells[y][x] = c

    def path(self, points, reach, c=","):
        for x, y in self.tiles():
            for (ax, ay), (bx, by) in zip(points, points[1:]):
                dx, dy = bx - ax, by - ay
                t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
                d = math.hypot(x - ax - t * dx, y - ay - t * dy)
                if d <= reach + 1.2:
                    self.keep.add((x, y))
                if d <= reach:
                    self.cells[y][x] = c
                    break

    def clear(self, cx, cy, rx, ry):
        for x, y in self.tiles():
            if math.hypot((x - cx) / rx, (y - cy) / ry) <= 1:
                self.keep.add((x, y))

    def trees(self, wanted, share):
        """Trees where wanted(x, y), off the kept ground."""
        for x, y in self.tiles():
            if self.cells[y][x] == "." and (x, y) not in self.keep and wanted(x, y) and self.rng.random() < share:
                self.cells[y][x] = "#"

    def sprinkle(self, c, count, wanted=lambda x, y: True):
        spots = [(x, y) for x, y in self.tiles() if self.cells[y][x] == "." and (x, y) not in self.keep and wanted(x, y)]
        for x, y in self.rng.sample(spots, min(count, len(spots))):
            self.cells[y][x] = c

    def open_view(self, reach, rows):
        """Fell the trees up to `reach` tiles south of a road in `rows`: they would stand between the camera and the party."""
        for x, y in self.tiles():
            if self.cells[y][x] == "," and y in rows:
                for dy in range(1, reach + 1):
                    for dx in (-1, 0, 1):
                        if 0 <= x + dx < self.w and y + dy < self.h and self.cells[y + dy][x + dx] == "#":
                            self.cells[y + dy][x + dx] = "."

    def write(self, name, headers):
        rows = ["".join(r) for r in self.cells]
        levels = ["".join(CHARS[max(0, round(v))] for v in r) for r in self.level]
        with open(os.path.join(OUT, name + ".txt"), "w", newline="\n") as f:
            f.write("\n".join([f"screen: {name}", "biome: forest", *headers, "", *rows, "", *levels]) + "\n")
        print("\n".join(f"{y:2} {r}  {l}" for y, (r, l) in enumerate(zip(rows, levels))))


def swing():
    """A hill in two steps. The road climbs its east end, runs west along the ledge and comes round onto the top."""
    m = Map(40, 40, 41)
    low = lambda x: 28.5 + 1.8 * math.sin(x * 0.33)      # foot of the lower cliff
    high = lambda x: 19.0 + 1.7 * math.sin(x * 0.4 + 1)  # foot of the upper cliff
    ledge, top = 7, 14
    for x, y in m.tiles():
        base = 1 + (39 - y) * 0.05
        climb = lerp(ledge, top, (24.5 - y) / 8)
        if y > low(x):
            v = base
            if 25 <= x <= 29:
                v = lerp(base, ledge, (35 - y) / 7)
            if 3 <= x <= 6:
                v = lerp(base, ledge, (36 - y) / 7.5)
        elif y > high(x):
            v = climb if x <= 7 else ledge
        else:
            v = climb if x <= 7 else top
            v += 2.4 * (0.5 + 0.5 * math.cos(math.pi * min(1, math.hypot((x - 17) / 7, (y - 7) / 5))))
            v += max(0, 4 - y) * 0.6
        # A straight grass run from the road up to the middle of the top, for the soldiers' charge later. It cuts both cliffs.
        run = lerp(1.2, top, (35 - y) / 20)
        side = abs(x - 21)
        if side <= 2 and y >= 13:
            v = run
        elif x == 24 and y > low(x):
            # Here the ground meets the road's ramp, so that no sunk strip lies between them.
            v = max(run, v)
        m.level[y][x] = v
    m.path([(20, 39), (20, 36), (24, 34.5), (27, 33), (27, 27), (24, 24.5), (15, 24), (8, 24.5), (5, 22), (5, 16), (8, 13), (14, 12.5), (18, 12)], 1.0)
    m.path([(19, 36), (13, 37), (6, 36.5), (4.5, 34), (4.5, 28), (6, 25)], 0.5)
    m.clear(17, 12, 10.5, 7)
    m.clear(10, 34, 5, 3)
    m.clear(20, 37, 4, 3)
    for y in range(12, 38):
        m.clear(21, y, 2.5, 0.5)
    # The second way off the hilltop, for the guards later: open grass between the trees, no road, shut by trees at its end.
    for x, y in [(9, 9), (8, 8), (7, 7), (6, 6), (5, 5), (4, 4), (3, 3)]:
        m.clear(x, y, 1.5, 1.5)
    # The thicket the woman looks into: a thick wood down the whole east side.
    wood = lambda x, y: x > 28 + 1.3 * math.sin(y * 0.7) - (2.0 if y < 14 else 0) + (2.5 if 21 < y < 36 else 0)
    m.trees(wood, 0.8)
    m.trees(lambda x, y: y < 4 + 1.2 * math.sin(x * 0.6), 0.75)
    m.trees(lambda x, y: x < 2 + math.sin(y * 0.5), 0.8)
    m.trees(lambda x, y: x < 8 and y < 11, 0.7)
    m.trees(lambda x, y: y > 37 and not 17 <= x <= 23, 0.7)
    m.trees(lambda x, y: 16 < x < 23 and 29 < y < 33, 0.35)
    m.open_view(5, range(20, 40))
    for x, y in m.tiles():
        d = math.hypot((x - 10) / 3.3, (y - 33.6) / 1.7)
        if d < 1:
            m.put(x, y, "~")
            m.level[y][x] = 1
        elif d < 1.9 and m.cells[y][x] == ".":
            if y > low(x) + 1:
                m.level[y][x] = 1
            if m.rng.random() < 0.6:
                m.put(x, y, "*")
    for x, y in [(13, 31), (15, 34), (12, 31)]:
        m.put(x, y, "|")
    for x, y in [(12, 5), (13, 6), (22, 5), (23, 5), (11, 16), (12, 17), (16, 17), (25, 16), (24, 17)]:
        m.put(x, y, "*")
    for x, y in [(10, 5), (25, 7), (26, 17), (14, 26), (16, 21), (11, 21), (23, 27), (29, 31), (17, 34)]:
        m.put(x, y, "o")
    m.sprinkle("*", 16, lambda x, y: 20 < y < 34)
    m.sprinkle("o", 6, lambda x, y: y > 20)
    for x, y, c in [(20, 39, "A"), (13, 7, "1"), (16, 8, "2"), (11, 7, "3"), (20, 16, "4")]:
        m.put(x, y, c)
    m.write("o4_swing", ["seed: 71004", "start: A", "yaw: 0", "floor: 3", "exit: A -> o3_ford:B",
                         "spot: 1 cross outer_swing_woman 12x9", "spot: 2 cross outer_swing_undead 7x6",
                         "spot: 3 cross outer_swing_undead 2x11", "spot: 4 cross outer_swing_undead 11x2"])


def den():
    """A wolf's den: the way in narrows between rocks to a cave under a low cliff. Two scrambles lead round over its roof."""
    m = Map(24, 20, 77)
    face = lambda x: 6.6 + 0.5 * math.sin(x * 0.9)
    roof = 9
    for x, y in m.tiles():
        base = 1 + max(0, 12 - y) * 0.1
        v = roof + max(0, 3 - y) * 0.5 if y <= face(x) else base
        for cx in (4, 19):
            if abs(x - cx) <= 1:
                v = lerp(1, roof, (12 - y) / 8)
        if x < 2 or x > 21:
            v = lerp(base + 2, roof, (15 - y) / 9)
        if y > 12 and (6 <= x <= 8 - (y > 15) or 16 + (y > 16) <= x <= 17):
            v = base + 4  # the banks of the narrow way in
        m.level[y][x] = v
    m.path([(12, 19), (12, 17), (11, 14), (12.5, 11), (12, 8.5)], 0.9)
    m.path([(12, 9.5), (7, 11), (4, 13), (4, 5), (7, 3.5), (12, 3), (17, 3.5), (19, 5), (19, 13), (16.5, 11), (12, 9.5)], 0.4, ".")
    m.clear(12, 9.8, 4.6, 2.4)
    for x, y in [(8, 16), (16, 16), (9, 15), (8, 14), (14, 15), (14, 14), (9, 13), (15, 13), (9, 16), (15, 16), (8, 12), (16, 12)]:
        m.put(x, y, "o" if (x + y) % 3 else "|")
    m.trees(lambda x, y: y > 11 and not 9 <= x <= 15 and not (3 <= x <= 5 or 18 <= x <= 20) or y > 15 and not 9 <= x <= 15, 0.9)
    m.trees(lambda x, y: x < 2 or x > 21 or y < 1, 0.85)
    m.open_view(3, range(13, 20))
    for x, y, c in [(8, 9, "o"), (16, 9, "*"), (9, 8, "*"), (15, 8, "o"), (8, 5, "*"), (15, 4, "*"), (10, 2, "o"), (14, 2, "o"), (13, 2, "*")]:
        m.put(x, y, c)
    for x, y, c in [(12, 19, "A"), (9, 17, "1"), (12, 2, "2")]:
        m.put(x, y, c)
    m.write("o7_den", ["seed: 71007", "start: A", "yaw: 0", "floor: 6", "exit: A -> o2_meadows:C",
                       "spot: 1 cross outer_den_wolf 7x1", "spot: 2 chest chest_o7_den 1x2", "roam: 12 9 dire_wolf 3"])


{"o4_swing": swing, "o7_den": den}[sys.argv[1]]()
