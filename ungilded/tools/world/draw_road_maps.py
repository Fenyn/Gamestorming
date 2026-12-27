"""Draws o3_ford (Old Road) and o8_graves (Old graveyard): the text pictures and their landmark scenes.

A run writes over hand edits of both. Paint each picture after it: powershell -File tools/world/screens.ps1 paint <id>
Usage: python tools/world/draw_road_maps.py [o3_ford|o8_graves]
"""
import math
import os
import random
import sys

import footprint

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
# A collider cut to the model (footprint.py).
OUTLINE = "outline"
CHARS = "." + "123456789abcdefghijklmnopqrstuvwxyz"
METRES = 0.25  # a height level


def clamp(v, lo=0.0, hi=1.0):
    return max(lo, min(hi, v))


class Map:
    def __init__(self, width, height, seed, base):
        self.w, self.h = width, height
        self.rng = random.Random(seed)
        self.cells = [["."] * width for _ in range(height)]
        self.level = [[float(base)] * width for _ in range(height)]
        self.keep = set()
        self.landmarks = []

    def tiles(self):
        return ((x, y) for y in range(self.h) for x in range(self.w))

    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.cells[y][x] = c

    def raise_by(self, height):
        for x, y in self.tiles():
            self.level[y][x] += height(x, y)

    def path(self, points, reach, c=",", clear=1.5):
        for x, y in self.tiles():
            for (ax, ay), (bx, by) in zip(points, points[1:]):
                dx, dy = bx - ax, by - ay
                t = clamp(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy))
                d = math.hypot(x - ax - t * dx, y - ay - t * dy)
                if d <= reach:
                    self.cells[y][x] = c
                if d <= reach + clear:
                    self.keep.add((x, y))
                if d <= reach:
                    break

    def clear(self, cx, cy, r):
        for x, y in self.tiles():
            if math.hypot(x - cx, y - cy) <= r:
                self.keep.add((x, y))

    def trees(self, x, y, share):
        if self.cells[y][x] == "." and (x, y) not in self.keep and self.rng.random() < share:
            self.cells[y][x] = "#"

    def edge_trees(self, depth):
        for x, y in self.tiles():
            d = min(x, y, self.w - 1 - x, self.h - 1 - y)
            if d < depth + 1.2 * math.sin(x * 0.45 + y * 0.2) + math.sin(y * 0.6 - x * 0.31):
                self.trees(x, y, 1 if d < 1 else 0.72)

    def copse(self, cx, cy, r, share=0.45):
        for x, y in self.tiles():
            if math.hypot(x - cx, y - cy) <= r:
                self.trees(x, y, share)

    def sprinkle(self, c, count):
        while count:
            x, y = self.rng.randrange(3, self.w - 3), self.rng.randrange(3, self.h - 3)
            if self.cells[y][x] == "." and (x, y) not in self.keep:
                self.cells[y][x] = c
                count -= 1

    def open_view(self, places, road=5):
        """No tree may stand in the strip south of a path, or in the lower half of the screen at a place."""
        def fell(x, y):
            if 0 <= x < self.w and 0 <= y < self.h and self.cells[y][x] == "#":
                self.cells[y][x] = "."
        for x, y in list(self.tiles()):
            if self.cells[y][x] in ",:=":
                for dy in range(1, road + 1):
                    for dx in range(-2, 3):
                        fell(x + dx, y + dy)
        for px, py, reach in places:
            for dy in range(-1, reach + 1):
                for dx in range(-reach, reach + 1):
                    fell(px + dx, py + dy)

    def ford(self, tiles, stones):
        """Shallows: each corner of a tile beside water lies under the surface, so water tiles down the middle put the
        whole ford under it. A stepping stone stands on each, because no one can walk there."""
        for x, y in tiles:
            self.put(x, y, ",")
        for x, y in stones:
            self.put(x, y, "~")
            self.stand("outer_step_stone", x + 0.5, y + 0.5, self.rng.randrange(360), y_at=round(self.level[y][x]) * METRES - 0.32)

    # -------------------------------------------------- landmarks

    def ground(self, x, z):
        """Metres at a place, as OpenAir.Soften slopes it, away from water."""
        def lev(tx, ty):
            return round(self.level[int(clamp(ty, 0, self.h - 1))][int(clamp(tx, 0, self.w - 1))])
        tx, ty = int(x), int(z)
        own = lev(tx, ty)

        def corner(cx, cy):
            near = [v for v in (lev(a, b) for a in (cx - 1, cx) for b in (cy - 1, cy)) if abs(v - own) <= 2]
            return sum(near) / len(near) if near else own
        fx, fz = x - tx, z - ty
        return METRES * ((corner(tx, ty) * (1 - fx) + corner(tx + 1, ty) * fx) * (1 - fz)
                         + (corner(tx, ty + 1) * (1 - fx) + corner(tx + 1, ty + 1) * fx) * fz)

    def stand(self, model, x, z, turn=0.0, solid=None, scale=1.0, tilt=0.0, material="outer", y_at=None):
        """solid: the size of its collider in metres, before the turn, or OUTLINE for one cut to the model."""
        self.landmarks.append((model, x, self.ground(x, z) if y_at is None else y_at, z, turn, solid, scale, tilt, material))

    def write(self, name, headers):
        rows = ["".join(r) for r in self.cells]
        levels = ["".join(CHARS[max(0, round(v))] for v in r) for r in self.level]
        with open(os.path.join(ROOT, "assets/world/screens", name + ".txt"), "w", newline="\n") as f:
            f.write("\n".join([f"screen: {name}", "biome: forest", *headers, "", *rows, "", *levels]) + "\n")
        self.write_landmarks(name)
        print(name, self.w, "x", self.h, "trees", sum(r.count("#") for r in rows), "landmarks", len(self.landmarks))

    def write_landmarks(self, name):
        models = sorted({m[0] for m in self.landmarks})
        materials = sorted({m[8] for m in self.landmarks})
        shapes = sorted({m[5] for m in self.landmarks if m[5] and m[5] != OUTLINE})
        cut = sorted({m[0] for m in self.landmarks if m[5] == OUTLINE})
        outlines = footprint.measure([f"res://assets/models/scenery/{m}.res" for m in cut]) if cut else {}
        out = ["[gd_scene format=3]", "", "; Written by tools/world/draw_road_maps.py. The origin is the map's north-west corner, one metre to a tile.", ""]
        out += [f'[ext_resource type="Material" path="res://assets/models/scenery/scenery_{m}.tres" id="{m}"]' for m in materials]
        out += [f'[ext_resource type="ArrayMesh" path="res://assets/models/scenery/{m}.res" id="{m}"]' for m in models]
        out.append("")
        for i, s in enumerate(shapes):
            out += [f'[sub_resource type="BoxShape3D" id="box_{i}"]', f"size = Vector3({s[0]}, {s[1]}, {s[2]})", ""]
        for m in cut:
            points = ", ".join(f"{x:.4g}, {up:g}, {z:.4g}" for up in (0, footprint.TALL) for x, z in outlines[f"res://assets/models/scenery/{m}.res"])
            out += [f'[sub_resource type="ConvexPolygonShape3D" id="cut_{m}"]', f"points = PackedVector3Array({points})", ""]
        out += ['[node name="Landmarks" type="Node3D"]', ""]
        count = {}
        for model, x, y, z, turn, solid, scale, tilt, material in self.landmarks:
            count[model] = count.get(model, 0) + 1
            node = "".join(p.capitalize() for p in model.split("_")) + str(count[model])
            a, t = math.radians(turn), math.radians(tilt)
            # Turned about up, then leaned to its own side.
            ca, sa, ct, st = math.cos(a), math.sin(a), math.cos(t), math.sin(t)
            rows = [ca * ct, -ca * st, sa, st, ct, 0.0, -sa * ct, sa * st, ca]
            basis = ", ".join(f"{v * scale:.4f}" for v in rows)
            # The banner cloth fades while it hides someone of the party (FieldSegment.Overhead.cs).
            groups = ' groups=["overhead"]' if model == "outer_banner_cloth" else ""
            out += [f'[node name="{node}" type="MeshInstance3D" parent="."{groups}]',
                    f"transform = Transform3D({basis}, {x:.3f}, {y:.3f}, {z:.3f})",
                    f'material_override = ExtResource("{material}")',
                    "instance_shader_parameters/fill = 0.3",
                    f'mesh = ExtResource("{model}")', ""]
            if solid:
                out += [f'[node name="Body" type="StaticBody3D" parent="{node}"]', "collision_mask = 0", "",
                        f'[node name="Shape" type="CollisionShape3D" parent="{node}/Body"]',
                        *([f'shape = SubResource("cut_{model}")'] if solid == OUTLINE else
                          [f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, {solid[1] / 2}, 0)", f'shape = SubResource("box_{shapes.index(solid)}")']), ""]
        folder = os.path.join(ROOT, "scenes/world/landmarks")
        os.makedirs(folder, exist_ok=True)
        with open(os.path.join(folder, name + ".tscn"), "w", newline="\n") as f:
            f.write("\n".join(out))


def wall(m, model, x, y, length, down=False):
    """A ruined wall over pillar tiles, from its north-west tile east, or south with down. The far walls stand tall; the
    near ones are low, so they hide no one."""
    mid = round(m.level[y + length // 2][x] if down else m.level[y][x + length // 2])
    for i in range(length):
        m.level[y + i if down else y][x if down else x + i] = mid
        m.put(x if down else x + i, y + i if down else y, "P")
    cx, cz = (x + 0.5, y + length / 2) if down else (x + length / 2, y + 0.5)
    m.stand("outer_run_" + model, cx, cz, -90 if down else 0, y_at=round(m.level[y][x]) * METRES)


def old_road():
    B = 7
    m = Map(72, 48, 31, B)
    stream = lambda y: 14 + 1.6 * math.sin((y - 20) / 7.5) * clamp((abs(y - 20) - 2) / 5) - (1 if y > 30 else 0) * clamp((y - 30) / 6)
    gully = lambda y: 65.7 + 1.1 * math.sin(y / 5.2) * clamp((abs(y - 26) - 3) / 4)
    lip = lambda x: 13.6 + 1.3 * math.sin(x * 0.42) + 0.5 * math.sin(x * 1.3)  # the foot of the hill's cliff

    def hill(x, y):
        if y > lip(x):
            return 0
        top = 7 * clamp((x - 18.5) / 7) * clamp((38.5 - x) / 7)
        return top if top > 4 else top * clamp((lip(x) - y) / 4)  # its low ends run out as slopes
    m.raise_by(hill)
    m.raise_by(lambda x, y: 4 * clamp((12 - y) / 10) * clamp((x - 36) / 4) * clamp((49 - x) / 5))
    knoll = lambda cx, cy, rx, ry, top: lambda x, y: top * clamp(1.25 * (1 - math.hypot((x - cx) / rx, (y - cy) / ry) ** 2))
    m.raise_by(knoll(55, 9, 7.5, 6.5, 5))
    m.raise_by(knoll(5, 34, 7, 8, 3))
    m.raise_by(knoll(53, 41, 7, 5, 3))
    m.raise_by(lambda x, y: 2 * clamp((7 - x) / 4) * clamp((13 - y) / 4))

    road = [(0, 20), (19, 20), (25, 23), (33, 26), (41, 26), (50, 25), (57, 26), (71, 26)]
    m.path(road, 1.5)
    m.path([(41, 25), (43, 19), (41, 12), (42, 6), (42, 0)], 0.9)
    m.path([(41, 13), (37, 9), (30, 8), (24, 8), (19, 10), (9, 10)], 0.95)       # over the hill to the upper ford
    m.path([(9, 10), (6, 14), (7, 19)], 0.95)                                    # the west bank, back to the road
    m.path([(42, 9), (49, 7), (55, 9), (57, 15), (56, 24)], 0.95)                # over the knoll
    m.path([(33, 27), (33, 31)], 0.9)                                           # the station's gate
    m.path([(19, 21), (19, 28), (20, 34)], 0.95)                                 # down the stream to the pool
    m.path([(20, 34), (26, 35)], 0.95)
    m.path([(40, 35), (47, 35), (54, 32), (57, 27)], 0.95)

    for x, y in m.tiles():
        if abs(x - stream(y)) <= 1.5 or ((x - 13) / 4.4) ** 2 + ((y - 35) / 3.6) ** 2 < 1:
            m.put(x, y, "~")
            m.level[y][x] = B
        elif abs(x - stream(y)) <= 3.5:
            m.level[y][x] = B
        if abs(x - gully(y)) <= 2.7:
            m.put(x, y, "~")
            m.level[y][x] = 0
            m.keep.add((x, y))
        elif abs(x - gully(y)) <= 4.5:
            m.level[y][x] = B
            m.keep.add((x, y))
        if 0 < ((x - 13) / 4.4) ** 2 + ((y - 35) / 3.6) ** 2 - 1 < 0.9 and m.cells[y][x] == "." and m.rng.random() < 0.55 and x < 17:
            m.put(x, y, "%")
    # The main ford is five tiles across, where the stream runs wide and thin.
    for y in range(17, 24):
        for x in range(12, 17):
            if m.cells[y][x] != "~" and (y not in (17, 23) or 12 < x < 16):
                m.put(x, y, "~")
    m.ford([(x, y) for x in range(12, 17) for y in (19, 20, 21)], [(13, 20), (15, 20)])
    upper = [x for x in range(8, 20) if abs(x - stream(10)) <= 1.5]
    for x in upper:
        m.put(x, 9, "~")
        m.put(x, 10, ",")
        m.put(x, 11, "~")

    # The road's old paving still shows near the station and the bridge.
    for x, y in m.tiles():
        if m.cells[y][x] == "," and 20 < y < 29 and m.rng.random() < clamp(0.75 - abs(x - 36) / 9) + clamp(1.1 - abs(x - 61) / 6):
            m.put(x, y, ":")

    # The waystation: a hall to the west with its back wall standing, a yard to the east.
    for x in range(26, 41):
        for y in range(31, 40):
            m.put(x, y, ":" if m.rng.random() < (0.93 if x < 34 else 0.6) else ".")
            m.keep.add((x, y))
    wall(m, "back_a", 26, 31, 6)
    wall(m, "back_b", 34, 31, 7)
    wall(m, "side_a", 26, 32, 2, down=True)
    wall(m, "side_b", 26, 36, 2, down=True)
    wall(m, "cross_a", 34, 32, 3, down=True)
    wall(m, "side_a", 40, 32, 2, down=True)
    wall(m, "low_3", 26, 39, 3)
    wall(m, "low_5", 31, 39, 5)
    wall(m, "low_2", 38, 39, 2)
    m.stand("outer_column", 31.5, 33.5, 0, solid=(0.7, 2.2, 0.7))
    m.stand("outer_column_broken", 28.6, 33.5, 160, solid=OUTLINE)
    m.stand("outer_column_broken", 31.5, 36.7, 20, solid=OUTLINE)
    for x, y, t in ((37.4, 38.3, 20), (30.2, 40.3, 200), (41.3, 37.3, 80), (34.6, 36.0, 130), (27.8, 35.0, 300)):
        m.stand("outer_rubble", x, y, t)
    # What is left of a field wall.
    wall(m, "low_5", 46, 14, 5)
    wall(m, "low_3", 51, 14, 3, down=True)
    wall(m, "low_2", 46, 20, 2, down=True)

    m.clear(33, 35, 9)
    m.clear(8, 8, 4)
    m.clear(20, 35, 4)
    m.clear(50, 18, 4)
    m.clear(55, 9, 4)
    m.clear(44, 37, 4)
    m.clear(60, 26, 5)
    m.edge_trees(3.6)
    for spot in [(27, 4, 4), (34, 4, 4), (22, 3, 3), (4, 27, 4), (7, 41, 5), (21, 42, 5), (28, 45, 4), (49, 45, 5), (59, 38, 4), (60, 6, 4), (47, 11, 1.6),
                 (62, 17, 3), (69, 14, 4), (69, 38, 5), (3, 14, 3), (24, 29, 2), (37, 45, 4), (24, 17, 1.6), (37, 19, 1.6), (60, 44, 4), (48, 30, 2)]:
        m.copse(*spot, 0.45)
    m.sprinkle("#", 16)
    m.open_view([(7, 8, 9), (20, 34, 8), (33, 35, 10), (50, 18, 8), (44, 36, 7), (60, 26, 9), (55, 9, 6)])
    m.sprinkle("o", 22)
    for x in range(22, 37, 2):  # broken rock along the cliff's foot
        y = int(lip(x)) + 1
        if m.rng.random() < 0.6 and m.cells[y][x] == ".":
            m.put(x, y, "o")

    for x, y, lean in ((22.5, 18.4, -4), (34.5, 23.5, 3), (50.5, 22.5, -9), (59.6, 23.3, 5)):
        m.stand("outer_road_marker", x, y, m.rng.randrange(-15, 15), solid=(0.5, 1.2, 0.5), tilt=lean)
    for x, y, turn in ((20.4, 18.5, 8), (36.6, 22.9, -12), (57.6, 22.6, 6)):
        m.stand("outer_banner_pole", x, y, turn, solid=(0.3, 2.0, 0.3))
        m.stand("outer_banner_cloth", x, y, turn, material="outer_cloth")
    m.stand("standing_stone", 5.4, 7.2, 12, solid=(0.7, 2.0, 0.45), material="summer")
    m.stand("outer_bridge_west", 63.0, 26.5, solid=(0.8, 1.4, 4.0), y_at=B * METRES)
    m.stand("outer_bridge_east", 69.0, 26.5, y_at=B * METRES)
    m.stand("outer_bridge_fallen", 66.4, 26.5, y_at=-0.12)
    m.stand("outer_rubble", 61.2, 28.8, 40)
    m.stand("outer_rubble", 70.6, 24.4, 150)

    for x, y, c in [(0, 20, "A"), (42, 0, "B"), (29, 37, "1"), (7, 7, "2")]:
        m.put(x, y, c)
    m.write("o3_ford", ["seed: 71003", "start: A", "yaw: 0", "floor: 2", "exit: A -> o2_meadows:B", "exit: B -> o4_swing:A",
                        "spot: 1 chest chest_o3_station 1x2", "spot: 2 chest chest_o3_bank 1x2",
                        "roam: 20 32 grindylow 2", "roam: 51 18 boar 2"])


def graves():
    B = 4
    m = Map(30, 24, 47, B)
    # The crypt's terrace in the north-east, a hollow in the south-west, and rising woods to the north and east.
    m.raise_by(lambda x, y: 4 * clamp((x - 15.8) / 4.2) * clamp((13.5 - y) / 4) * clamp((31 - x) / 4))
    m.raise_by(lambda x, y: -3 * clamp(1.7 * (1 - math.hypot((x - 6) / 8, (y - 18) / 6) ** 2)))
    m.raise_by(lambda x, y: 3 * clamp((5 - x) / 3) * clamp((11 - y) / 5))
    m.path([(15, 0), (15, 6), (14, 11), (15, 17)], 0.95)
    m.path([(14, 11), (20, 13), (23, 12), (23, 9)], 0.95, ":")
    m.path([(15, 17), (20, 18), (26, 16), (26, 13), (23, 12)], 0.6)
    m.path([(15, 17), (10, 19), (6, 18)], 0.6)
    m.path([(14, 8), (9, 8), (5, 11), (5, 17)], 0.6)

    # The crypt: solid tiles under its back, a collider at its front, where a pillar tile would cover the door, a paved court before the door.
    for x in range(21, 26):
        for y in range(3, 7):
            m.level[y][x] = B + 4
            m.keep.add((x, y))
            if y < 6:
                m.put(x, y, "P")
    for x in range(20, 27):
        for y in range(7, 10):
            if m.rng.random() < 0.85 or x == 23:
                m.put(x, y, ":")
            m.keep.add((x, y))
    m.stand("outer_crypt", 23.5, 5.0, solid=(5.2, 3.0, 4.6), y_at=(B + 4) * METRES)
    m.clear(23, 6, 5)
    m.clear(15, 3, 3)

    # The yard's wall, fallen in places. No wall shuts a path.
    wall(m, "low_5", 7, 4, 5)
    wall(m, "low_3", 2, 12, 3, down=True)
    wall(m, "low_5", 27, 12, 5, down=True)
    wall(m, "low_3", 7, 21, 3)
    wall(m, "low_5", 12, 21, 5)
    wall(m, "low_5", 18, 21, 5)

    # Graves in rows that face the camera, with gaps where stones are lost; every tile beside them stays free.
    rows = [(6, range(7, 13, 2)), (10, range(7, 13, 2)), (13, range(5, 13, 2)), (16, range(8, 13, 2)), (15, range(17, 26, 2)), (19, range(17, 26, 2))]
    for y, xs in rows:
        for x in xs:
            if m.cells[y][x] != "." or m.rng.random() < 0.12:
                continue
            kind = m.rng.choice(["outer_grave_a", "outer_grave_a", "outer_grave_b", "outer_grave_c", "outer_grave_cross"])
            m.stand(kind, x + 0.5, y + 0.35, m.rng.randrange(-9, 10), solid=(0.8, 1.0, 0.4), tilt=m.rng.choice([0, 0, 3, -4, 8, -10]), scale=m.rng.uniform(0.92, 1.1))
            if m.rng.random() < 0.3:
                m.stand("outer_grave_slab", x + 0.5, y + 1.2, m.rng.randrange(-4, 5), scale=0.8)
            m.keep |= {(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1, 2)}
    # One stone apart from the rest, in the hollow: the chest lies behind it.
    m.stand("standing_stone", 4.5, 16.4, 10, solid=(0.7, 2.0, 0.45), material="summer")
    m.stand("outer_grave_cross", 7.4, 16.6, -6, solid=(0.7, 1.2, 0.4), tilt=9)
    for x, y, t in ((19.0, 5.4, 40), (27.6, 17.6, 10), (17.6, 21.4, 200)):
        m.stand("outer_rubble", x, y, t)
    m.stand("outer_column_broken", 20.4, 8.6, 60, solid=OUTLINE)
    m.stand("outer_column", 26.6, 8.6, 0, solid=(0.7, 2.2, 0.7))

    m.clear(5, 17, 3)
    m.edge_trees(2.2)
    for spot in [(3, 5, 4), (27, 3, 2.5), (18, 2, 2), (10, 1, 3), (2, 21, 3), (27, 21, 2.5), (3, 9, 2)]:
        m.copse(*spot, 0.6)
    m.open_view([(23, 9, 7), (5, 17, 5), (14, 12, 6), (21, 17, 7), (12, 18, 6)], road=4)
    for x, y in ((12, 5), (17, 9), (7, 20), (26, 20), (10, 11), (17, 22), (10, 22)):
        if m.cells[y][x] == ".":
            m.put(x, y, "%" if y == 20 else "o")
    # The loop round the eastern graves: along their foot, up beside the yard's wall and back to the end of the paving.
    for x, y in m.tiles():
        if x > 16 and y > 11 and m.cells[y][x] == ",":
            m.put(x, y, ".")
    m.put(23, 12, ":")
    loop = [(x, 17) for x in range(16, 27)] + [(26, y) for y in range(12, 17)] + [(25, 12), (24, 12), (25, 13)]
    for x, y in loop:
        if m.cells[y][x] == ".":
            m.put(x, y, ",")
    for x, y, c in [(15, 0, "A"), (5, 18, "1")]:
        m.put(x, y, c)
    m.write("o8_graves", ["seed: 71008", "start: A", "yaw: 0", "floor: 7", "exit: A -> o2_meadows:D",
                          "spot: 1 chest chest_o8_graves 1x2", "roam: 5 15 bat 1"])


MAPS = {"o3_ford": old_road, "o8_graves": graves}
for name in sys.argv[1:] or MAPS:
    MAPS[name]()
