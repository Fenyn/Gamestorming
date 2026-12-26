"""Draws the first text pictures of the outer world: o1_hollow and o2_meadows.

Run it once to lay a map out, then edit the .txt by hand; a second run writes over those edits.
Usage: python tools/world/draw_outer_maps.py
"""
import math
import os
import random

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "world", "screens")
CHARS = "." + "123456789abcdefghijklmnopqrstuvwxyz"


class Map:
    def __init__(self, width, height, seed):
        self.w, self.h = width, height
        self.rng = random.Random(seed)
        self.cells = [["."] * width for _ in range(height)]
        self.level = [[0.0] * width for _ in range(height)]
        self.keep = set()

    def tiles(self):
        return ((x, y) for y in range(self.h) for x in range(self.w))

    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.cells[y][x] = c

    def mound(self, cx, cy, rx, ry, top):
        for x, y in self.tiles():
            d = math.hypot((x - cx) / rx, (y - cy) / ry)
            if d < 1:
                self.level[y][x] += top * (0.5 + 0.5 * math.cos(math.pi * d))

    def path(self, points, reach, c=","):
        for x, y in self.tiles():
            for (ax, ay), (bx, by) in zip(points, points[1:]):
                dx, dy = bx - ax, by - ay
                t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
                d = math.hypot(x - ax - t * dx, y - ay - t * dy)
                if d <= reach:
                    self.cells[y][x] = c
                if d <= reach + 1.5:
                    self.keep.add((x, y))
                if d <= reach:
                    break

    def clear(self, cx, cy, r):
        for x, y in self.tiles():
            if math.hypot(x - cx, y - cy) <= r:
                self.keep.add((x, y))

    def edge_trees(self, depth):
        for x, y in self.tiles():
            d = min(x, y, self.w - 1 - x, self.h - 1 - y)
            wave = depth + 1.2 * math.sin(x * 0.45 + y * 0.2) + 1.0 * math.sin(y * 0.6 - x * 0.31)
            if self.cells[y][x] == "." and (x, y) not in self.keep and d < wave:
                self.cells[y][x] = "#" if d < 1 or self.rng.random() < 0.72 else "."

    def copse(self, cx, cy, r, share=0.5):
        for x, y in self.tiles():
            if math.hypot(x - cx, y - cy) <= r and self.cells[y][x] == "." and (x, y) not in self.keep and self.rng.random() < share:
                self.cells[y][x] = "#"

    def sprinkle(self, c, count, near=None):
        while count:
            x, y = self.rng.randrange(3, self.w - 3), self.rng.randrange(3, self.h - 3)
            if self.cells[y][x] == "." and (x, y) not in self.keep:
                self.cells[y][x] = c
                count -= 1

    def open_view(self, places, road=6):
        """Fell the trees that would stand between the camera (south, 36 degrees down) and the party: a tree hides
        about six tiles of ground behind it. Along a road that is a narrow strip; at each place it is the whole
        lower half of the screen."""
        def fell(x, y):
            if 0 <= x < self.w and 0 <= y < self.h and self.cells[y][x] == "#":
                self.cells[y][x] = "."
        for x, y in list(self.tiles()):
            if self.cells[y][x] in ",:=":
                for dy in range(1, road + 1):
                    for dx in range(-2, 3):
                        fell(x + dx, y + dy)
        for px, py in places:
            for dy in range(-1, 14):
                for dx in range(-11, 12):
                    fell(px + dx, py + dy)

    def write(self, name, headers):
        rows = ["".join(r) for r in self.cells]
        levels = ["".join(CHARS[max(0, round(v))] for v in r) for r in self.level]
        with open(os.path.join(OUT, name + ".txt"), "w", newline="\n") as f:
            f.write("\n".join([f"screen: {name}", "biome: forest", *headers, "", *rows, "", *levels]) + "\n")
        print(name, self.w, "x", self.h, "trees", sum(r.count("#") for r in rows))


def hollow():
    m = Map(40, 40, 11)
    cx, cy = 11, 22
    for x, y in m.tiles():
        m.level[y][x] = min(8, max(0, (math.hypot(x - cx, y - cy) - 6) / 1.4))
    m.mound(28, 10, 7, 6, 4)
    m.path([(cx, cy), (16, 19), (20, 14), (25, 11), (30, 11), (35, 15), (39, 15)], 1.3)
    m.path([(18, 17), (24, 26)], 0.6)
    m.clear(cx, cy, 7)
    m.clear(28, 7, 5)
    m.clear(24, 26, 2)
    for x, y in m.tiles():
        if math.hypot(x - cx, y - cy) <= 2.4:
            m.put(x, y, ":")
    for i in range(9):
        if i == 0:
            continue
        a = math.radians(-30 + i * 40)
        m.put(round(cx + 4.4 * math.cos(a)), round(cy + 4.4 * math.sin(a)), "|")
    m.edge_trees(4)
    for spot in [(20, 23, 3), (30, 22, 4), (33, 5, 3), (10, 8, 5), (22, 5, 3), (35, 21, 2), (6, 35, 3)]:
        m.copse(*spot, 0.45)
    m.open_view([(cx, cy), (24, 26)])
    m.sprinkle("o", 9)
    m.put(cx, cy, "A")
    m.put(39, 15, "B")
    m.put(24, 26, "1")
    m.put(cx - 1, cy - 4, "2")
    m.put(27, 9, "3")
    m.write("o1_hollow", ["seed: 71001", "start: A", "yaw: 0", "exit: A -> o0_ring:A", "exit: B -> o2_meadows:A",
                          "spot: 1 chest chest_o1_dell 1x2", "spot: 2 cross outer1_landing 3x1", "spot: 3 cross outer2_ridge 2x4"])


def meadows():
    m = Map(80, 64, 23)
    # Straight and square to the road where the bridge crosses.
    stream = lambda y: 35 + 2.4 * math.sin(y / 8.5) * max(0, min(1, (abs(y - 28) - 2) / 6))
    m.mound(56, 12, 17, 10, 7)
    m.mound(12, 14, 14, 11, 4)
    m.mound(24, 48, 9, 8, 3)
    m.mound(68, 40, 9, 7, 3)
    for x, y in m.tiles():
        m.level[y][x] *= max(0, min(1, (abs(x - stream(y)) - 3) / 6, (math.hypot((x - 54) / 9, (y - 50) / 6) - 1.2) * 1.5))
        m.level[y][x] *= max(0, min(1, (min(x, y, 79 - x, 63 - y) - 2) / 4))
    m.path([(0, 35), (12, 35), (23, 30), (32, 28), (39, 28), (50, 31), (66, 33), (79, 32)], 1.5)
    m.path([(21, 31), (19, 22), (23, 10), (22, 0)], 0.8)
    m.path([(16, 34), (18, 44), (25, 54), (24, 63)], 0.8)
    m.path([(47, 30), (52, 22), (56, 15)], 0.8)
    m.path([(56, 32), (60, 40), (65, 47), (66, 53)], 0.8)
    for x, y in m.tiles():
        if abs(x - stream(y)) <= 1.5:
            m.put(x, y, "~")
        if abs(y - 28) <= 1 and abs(x - 35) <= 2:
            m.put(x, y, "=")
        if (x - 54) ** 4 / 9 ** 4 + (y - 50) ** 4 / 6 ** 4 < 1 and math.hypot((x - 54) / 9, (y - 50) / 6) < 0.99:
            m.put(x, y, "~")
        elif math.hypot((x - 54) / 9, (y - 50) / 6) <= 1.22 and (x < 52 or y > 53) and m.rng.random() < 0.7:
            m.put(x, y, "%")
        h = math.hypot((x - 56) / 15, (y - 12) / 7)
        if h < 1 and m.cells[y][x] == "." and m.rng.random() < 1.05 - h:
            m.put(x, y, "*")
    for x, y in m.tiles():
        if 9 <= x < 18 and 46 <= y < 52:
            wall = x in (9, 17) or y in (46, 51)
            gap = (x, y) in ((13, 46), (14, 46), (17, 48), (17, 49), (9, 50), (11, 51), (15, 51))
            m.put(x, y, "P" if wall and not gap else (":" if m.rng.random() < 0.7 else "."))
            m.keep.add((x, y))
    m.clear(13, 48, 7)
    m.clear(56, 12, 12)
    m.clear(54, 50, 11)
    m.clear(19, 30, 5)
    m.clear(22, 42, 4)
    m.clear(56, 37, 5)
    m.edge_trees(4)
    for spot in [(9, 24, 5), (28, 18, 4), (29, 38, 4), (45, 40, 4), (44, 12, 4), (72, 24, 5), (73, 52, 4), (33, 55, 0), (43, 57, 4), (29, 6, 3), (10, 57, 4), (46, 23, 2), (69, 8, 3)]:
        m.copse(*spot, 0.45)
    m.sprinkle("#", 34)
    m.open_view([(3, 35), (64, 10), (66, 54), (13, 49)])
    m.sprinkle("o", 26)
    for x, y in [(21, 3), (22, 3), (23, 3), (23, 60), (24, 60), (25, 60), (76, 31), (76, 32), (76, 33), (76, 30), (76, 34)]:
        m.put(x, y, "o")
    for x, y, c in [(0, 35, "A"), (79, 32, "B"), (22, 0, "C"), (24, 63, "D"), (64, 10, "1"), (66, 54, "2"), (13, 49, "3"), (2, 31, "4")]:
        m.put(x, y, c)
    m.write("o2_meadows", ["seed: 71002", "start: A", "yaw: 0", "floor: 1", "exit: A -> o1_hollow:B", "exit: B -> o3_ford:A",
                           "exit: C -> o7_den:A", "exit: D -> o8_graves:A", "spot: 1 chest chest_o2_hill 1x2", "spot: 2 chest chest_o2_pond 1x2",
                           "spot: 3 chest chest_o2_farm 1x2", "spot: 4 cross outer3_road 1x15",
                           "roam: 21 28 sprigjacks 2", "roam: 22 42 vipers 3", "roam: 55 39 wolf 1"])


hollow()
meadows()
