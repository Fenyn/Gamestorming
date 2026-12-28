"""Writes the homestead's day one state: the text picture assets/world/screens/h1_homestead.txt and what stands on it,
scenes/homestead/h1_day_one.tscn. Change this file and run it again, then paint the picture:
  python tools/world/homestead/draw_homestead.py
  tools/world/screens.ps1 paint h1_homestead
1 square is 1 m, x from the west, y (world z) from the north."""
import math
import os
import random

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
W, H = 64, 50
STOCK = "res://assets/models/scenery/"

# Kept clear for what gets built later: x, y, width, height.
PLOTS = {"farmhouse": (22, 8, 9, 6), "kitchen": (36, 8, 7, 6), "infirmary": (13, 9, 7, 5), "apothecary": (4, 10, 6, 5),
         "smithy": (44, 16, 7, 6), "trading_post": (5, 18, 9, 6), "barn": (44, 28, 7, 5), "pen": (44, 34, 6, 3),
         "shrine": (45, 8, 6, 5), "training": (5, 39, 11, 6), "dock": (47, 38, 3, 5)}
FIELDS = [(20, 30, 10, 6), (32, 30, 10, 6), (20, 38, 10, 6), (32, 38, 10, 6)]
YARD = (22, 15, 20, 10)
LOW_SOUTH = (17, 41, 47, 9)
BOARD = (23, 22, 2, 1)
CAMP = (19, 14, 7, 7)
DEAD = 7  # the orchard tree that is no longer alive
ORCHARD = [(x, y) for y in (31, 34, 37) for x in (6, 9.5, 13, 16.5)]


def inside(x, y, r, grow=0.0):
    return r[0] - grow <= x < r[0] + r[2] + grow and r[1] - grow <= y < r[1] + r[3] + grow


# ---------------------------------------------------------------- the ground

def noise(x, y, step, seed):
    """Smooth noise from 0 to 1, with bumps about step metres wide."""
    def at(i, j):
        return random.Random(i * 7919 + j * 104729 + seed * 31).random()
    gx, gy = x / step, y / step
    i, j = math.floor(gx), math.floor(gy)
    u, v = (gx - i) ** 2 * (3 - 2 * (gx - i)), (gy - j) ** 2 * (3 - 2 * (gy - j))
    return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v


# Where feet keep the yard bare: half the width, then the points of the path.
WORN = [(1.15, (27, 14.5), (28, 17.5), (31, 20)), (1.1, (33, 20), (28.5, 22.4), (24.5, 23.7), (24, 26)), (1.1, (40, 14.5), (38.6, 18), (35, 20.3)),
        (1.35, (33.4, 14), (34.6, 17), (33.5, 20)), (1.6, (33, 20), (31.5, 25.5)), (0.95, (24.4, 18), (28, 17.4)), (0.9, (35, 21), (40.6, 22.6), (41.5, 25)),
        (2.3, (33, 20.2)), (2.0, (24.2, 18)), (1.7, (41, 22.4)), (1.5, (24, 23.4))]


def to_path(x, y, path):
    """Metres from the bare middle of a path, less its half width."""
    half, points = path[0], path[1:]
    best = min(math.hypot(x - a, y - b) for a, b in points)
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        t = min(1, max(0, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
        best = min(best, math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)))
    return best - half


def stream_west(y):
    """The stream's west tile: 53, with a slow bend of one tile away from the road and the pond."""
    if 21 <= y <= 31 or 35 <= y <= 46:
        return 53
    return 53 + round(0.9 * math.sin(y / 4.2))


def ground():
    rng = random.Random(501)
    g = [["."] * W for _ in range(H)]

    def fill(r, c):
        for y in range(r[1], r[1] + r[3]):
            for x in range(r[0], r[0] + r[2]):
                g[y][x] = c

    keep = list(PLOTS.values()) + FIELDS + [YARD, (30, 28, 2, 17), (0, 23, 53, 7), (5, 30, 13, 9), (47, 14, 5, 22)]
    for y in range(H):
        for x in range(W):
            rim = min(y, H - 1 - y, x, W - 1 - x)
            # Deep bays and noses, and a thin edge, so no straight line shows from above.
            deep = rim - 7.5 * noise(x, y, 6.5, 3) + 1.2
            thick = 0.8 if deep < -1.5 else 0.5 if deep < 0 else 0.1 if deep < 1.5 else 0
            if rng.random() < thick and not any(inside(x, y, r, 1) for r in keep):
                g[y][x] = "#"
    # The wood closes in on both sides of the north path, so nobody walks round the hardwoods.
    for y in range(0, 7):
        for x in (*range(28, 32), *range(35, 39)):
            if y < 4 or 30 <= x <= 36:
                g[y][x] = "#"
    for cx, cy, r in [(15, 5, 2.4), (47, 5, 2.2), (59, 9, 2.4), (58, 18, 2.0), (59, 34, 2.4), (58, 42, 1.6)]:
        for y in range(H):
            for x in range(W):
                if math.hypot(x - cx, y - cy) <= r and rng.random() < 0.55 and not any(inside(x, y, p) for p in keep):
                    g[y][x] = "#"
    for cx, cy, rx, ry in [(17, 21.5, 3, 1.6), (47, 25, 0, 0), (3, 27.5, 0, 0), (10, 16.3, 4, 0.9), (59, 23, 2.4, 1.4), (48, 14, 2.4, 0.9), (18, 45, 1.6, 1.6)]:
        for y in range(H):
            for x in range(W):
                if rx and math.hypot((x - cx) / rx, (y - cy) / ry) < 1 and g[y][x] == "." and rng.random() < 0.6:
                    g[y][x] = "*"

    # Nothing tall stands south of the fields, the lane and the pond, where it would hide them from the camera.
    for y in range(LOW_SOUTH[1], H):
        for x in range(LOW_SOUTH[0], LOW_SOUTH[0] + LOW_SOUTH[2]):
            if g[y][x] == "#":
                g[y][x] = "."
    fill((0, 25, 53, 3), ",")
    # No crown hangs over the road on the far bank.
    for y in range(28, 32):
        for x in range(56, W):
            g[y][x] = "."
    fill((56, 25, 8, 3), ",")
    for y in range(YARD[1] - 1, YARD[1] + YARD[3]):
        for x in range(YARD[0] - 1, YARD[0] + YARD[2] + 1):
            off = min(to_path(x + 0.5, y + 0.5, w) for w in WORN)
            if off < 1.5 * noise(x, y, 2.3, 8) - 0.35 or noise(x, y, 2.6, 21) > 0.74:
                g[y][x] = ","
    fill((32, 0, 3, 15), ",")
    fill((30, 28, 2, 17), ",")
    fill(FIELDS[0], ",")
    fill((26, 13, 2, 2), ",")
    fill((39, 13, 2, 2), ",")
    # Grass grows in from the verges, and the wheels leave them here and there.
    for x in range(3, 52):
        if 28 <= x <= 34 or x > 50:
            continue
        for edge, out in [(25, 24), (27, 28)]:
            v = noise(x, edge * 5, 2.4, 33)
            if v > 0.72:
                g[edge][x] = "."
            elif v < 0.24 and g[out][x] == ".":
                g[out][x] = ","
    for y in range(31, 45):
        v = noise(3, y, 2.0, 44)
        if v > 0.66:
            g[y][30 if y % 2 else 31] = "."
    # Old ploughland shows through in the three fields nobody has touched.
    for i, (fx, fy, fw, fd) in enumerate(FIELDS[1:]):
        for y in range(fy, fy + fd):
            for x in range(fx, fx + fw):
                if noise(x * 0.5, y * 1.6, 2.2, 60 + i) > 0.62:
                    g[y][x] = ","
    # Flowers come in drifts.
    for y in range(H):
        for x in range(W):
            if g[y][x] == "." and noise(x, y, 5.0, 77) > 0.74 and rng.random() < 0.55 and not any(inside(x, y, f, 1) for f in FIELDS + [YARD]):
                g[y][x] = "*"
    for name, bare in [("farmhouse", 0.12), ("kitchen", 0.15)]:
        px, py, pw, ph = PLOTS[name]
        for y in range(py, py + ph):
            for x in range(px, px + pw):
                g[y][x] = "." if rng.random() < bare else ":"

    for y in range(H):
        for x in range(stream_west(y), stream_west(y) + 3):
            g[y][x] = "~"
    for y in range(37, 45):
        for x in range(50, 59):
            d = math.hypot((x + 0.5 - 54.5) / 4.75, (y + 0.5 - 41) / 4.2)
            if d < 1:
                g[y][x] = "~"
            elif d < 1.22 and g[y][x] == "." and rng.random() < 0.6:
                g[y][x] = "%"
    g[26][0], g[0][33], g[26][63] = "A", "B", "C"
    # Bare earth under the growth of the second field, which a building step clears away.
    painted = [list(row) for row in g]
    fx, fy, fw, fd = FIELDS[1]
    for y in range(fy, fy + fd):
        painted[y][fx:fx + fw] = "," * fw
    head = ["screen: h1_homestead", "biome: forest", "seed: 73001", "start: A", "yaw: 0",
            "exit: A -> h2_west_road:A", "exit: B -> h3_north_path:A", "exit: C -> h4_east_road:A"]
    path = os.path.join(ROOT, "assets", "world", "screens", "h1_homestead.txt")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(head) + "\n\n" + "\n".join("".join(r) for r in painted) + "\n")
    return g


# ---------------------------------------------------------------- what stands on it

def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def turn(axis, t):
    c, s = math.cos(t), math.sin(t)
    return {"y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "x": [[1, 0, 0], [0, c, -s], [0, s, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis]


class Yard:
    """Groups of props under one root. A group holds what one later step clears or replaces."""

    def __init__(self, g):
        self.g, self.r = g, random.Random(9)
        self.ext, self.sub, self.nodes, self.trees, self.count = {}, {}, [], [], {}
        self.groups, self.group = [], ""

    def into(self, group):
        self.group = group
        self.groups.append(group)
        self.nodes.append(f'[node name="{group}" type="Node3D" parent="." groups=["yard_part"]]\n')

    def name(self, k):
        k = "".join(w.capitalize() for w in k.split("_"))
        self.count[k] = self.count.get(k, 0) + 1
        return f"{k}{self.count[k]}"

    def at(self, x, z):
        return self.g[min(H - 1, max(0, int(z)))][min(W - 1, max(0, int(x)))]

    def put(self, k, x, z, yaw=None, size=1.0, y=0.0, tilt=(0, 0)):
        """A model of the outside maps' own (life_), or with a star any other scenery model."""
        yaw = self.r.uniform(0, math.tau) if yaw is None else yaw
        sc = size if isinstance(size, tuple) else (size,) * 3
        b = mul(turn("y", yaw), mul(turn("x", tilt[0]), turn("z", tilt[1])))
        t = ", ".join(f"{b[i][j] * sc[j]:.4f}" for i in range(3) for j in range(3))
        path = STOCK + (k[1:] if k[0] == "*" else "life_" + k) + ".res"
        self.ext[path] = ("ArrayMesh", k.strip("*").replace("/", "_"))
        bends = next((v for start, v in SWAY.items() if k.strip("*").startswith(start)), 0)
        self.nodes.append(f'[node name="{self.name(k.strip("*").split("/")[-1])}" type="MeshInstance3D" parent="{self.group}"]\n'
                          f"transform = Transform3D({t}, {x:.2f}, {y:.3f}, {z:.2f})\nmesh = ExtResource(\"{self.ext[path][1]}\")\n"
                          + (f"instance_shader_parameters/sway = {bends}\n" if bends else ""))

    def scene(self, path, name, x, z, y=0.0, refuges=(), follows="", **props):
        """An instance of another scene. An animal gets its refuges as markers beside it."""
        self.ext[path] = ("PackedScene", os.path.basename(path)[:-5])
        n, paths = self.name(name), []
        for i, (rx, rz) in enumerate(refuges):
            self.nodes.append(f'[node name="{n}Refuge{i + 1}" type="Marker3D" parent="{self.group}"]\n'
                              f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {rx:.2f}, 0, {rz:.2f})\n")
            paths.append(f'NodePath("../{n}Refuge{i + 1}")')
        linked = [f'"{w}"' for w, on in (("Refuges", refuges), ("Follows", follows)) if on]
        links = f" node_paths=PackedStringArray({', '.join(linked)})" if linked else ""
        lines = [f'[node name="{n}" parent="{self.group}"{links} instance=ExtResource("{self.ext[path][1]}")]',
                 f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:.2f}, {y:.3f}, {z:.2f})"]
        lines += [f"{k} = {v}" for k, v in props.items()]
        if refuges:
            lines.append(f"Refuges = [{', '.join(paths)}]")
        if follows:
            lines.append(f'Follows = NodePath("../{follows}")')
        self.nodes.append("\n".join(lines) + "\n")
        return n

    def animal(self, kind, x, z, face, refuges, y=0.0, frame=0, follows=""):
        return self.scene(f"res://scenes/world/wildlife/{kind}.tscn", kind, x, z, y, refuges, follows, Facing=f"Vector2({face}, 0)", StartFrame=frame)

    def tree(self, kind, x, z, variant=-1, yaw=0.0, size=1.0):
        path = f"res://scenes/props/tree_{kind}.tscn"
        self.ext[path] = ("PackedScene", "tree_" + kind)
        n = self.name("tree_" + kind)
        c, q = math.cos(yaw) * size, math.sin(yaw) * size
        self.nodes.append(f'[node name="{n}" parent="{self.group}" instance=ExtResource("tree_{kind}")]\n'
                          f"transform = Transform3D({c:.4f}, 0, {q:.4f}, 0, {size:.4f}, 0, {-q:.4f}, 0, {c:.4f}, {x:.2f}, 0, {z:.2f})\n"
                          + (f"Variant = {variant}\n" if variant >= 0 else ""))
        self.trees.append(f"{self.group}/{n}")

    def solid(self, what, x, z, w, d, h=1.2, yaw=0.0):
        """A box, or a post when d is 0 (w is then its radius)."""
        k = ("box", w, h, d) if d else ("post", w, h)
        self.sub[k] = "_".join(str(v).replace(".", "") for v in k)
        n = self.name("block_" + what)
        c, q = math.cos(yaw), math.sin(yaw)
        self.nodes.append(f'[node name="{n}" type="StaticBody3D" parent="{self.group}"]\n'
                          f"transform = Transform3D({c:.4f}, 0, {q:.4f}, 0, 1, 0, {-q:.4f}, 0, {c:.4f}, {x:.2f}, {h / 2 - 0.1:.3f}, {z:.2f})\ncollision_mask = 0\n\n"
                          f'[node name="Shape" type="CollisionShape3D" parent="{self.group}/{n}"]\nshape = SubResource("{self.sub[k]}")\n')

    def wall(self, k, x, z, yaw=0.0):
        long, high = {"farm_north_a": (4.1, 2.4), "farm_north_b": (3.1, 1.6), "farm_west": (3.1, 1.5), "farm_low_1": (1.1, 0.9),
                      "farm_low_2": (2.1, 0.9), "farm_low_3": (3.1, 0.9)}[k]
        self.put(k, x, z, yaw)
        self.solid("wall", x, z, long, 1.1, high, yaw)

    def bed(self, kinds, x, z, n, rx, rz, size=(0.8, 1.15), avoid=",~=:", only=None, y=0.0, off=None):
        """A clump, thick in its middle, off the roads and the water or on one kind of tile."""
        done = 0
        for _ in range(n * 12):
            if done == n:
                break
            px, pz = x + self.r.gauss(0, rx * 0.5), z + self.r.gauss(0, rz * 0.5)
            c = self.at(px, pz)
            if ((c not in only) if only else (c in avoid)) or (off and off(px, pz)):
                continue
            self.put(self.r.choice(kinds), px, pz, None, self.r.uniform(*size), y)
            done += 1

    def bare(self, what, x, z, w, d):
        """Tiles where the map's own grass stays away."""
        self.ext["res://scripts/world/BarePatch.cs"] = ("Script", "bare")
        self.nodes.append(f'[node name="{self.name("bare_" + what)}" type="Marker3D" parent="{self.group}"]\n'
                          f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + w / 2}, 0, {z + d / 2})\n"
                          f'script = ExtResource("bare")\nSize = Vector2({w - 0.1:.1f}, {d - 0.1:.1f})\n')

    def write(self):
        o = ["[gd_scene format=3]\n",
             "; The homestead on day one. Written by tools/world/homestead/draw_homestead.py; change that and run it again.\n"
             "; The origin is the map's north-west corner, 1 m a tile, +X east, +Z south.\n",
             '[ext_resource type="Script" path="res://scripts/world/FieldLandmark.cs" id="landmark"]',
             '[ext_resource type="PackedScene" path="res://scenes/homestead/h1_sounds.tscn" id="sounds"]']
        o += [f'[ext_resource type="{t}" path="{p}" id="{i}"]' for p, (t, i) in self.ext.items()]
        o.append("")
        for k, i in self.sub.items():
            o.append(f'[sub_resource type="BoxShape3D" id="{i}"]\nsize = Vector3({k[1]}, {k[2]}, {k[3]})\n' if k[0] == "box"
                     else f'[sub_resource type="CylinderShape3D" id="{i}"]\nradius = {k[1]}\nheight = {k[2]}\n')
        paths = ", ".join(f'NodePath("{t}")' for t in self.trees)
        o.append('[node name="DayOne" type="Node3D" node_paths=PackedStringArray("Trees")]\nscript = ExtResource("landmark")\n'
                 f'Trees = [{paths}]\n\n[node name="Sounds" parent="." instance=ExtResource("sounds")]\n')
        with open(os.path.join(ROOT, "scenes", "homestead", "h1_day_one.tscn"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(o + self.nodes))
        print(len(self.nodes), "nodes in", len(self.groups), "groups")


# Metres of sway a metre up, by the start of a model's name.
SWAY = {"grass": 0.12, "fern": 0.07, "nettle": 0.07, "rush": 0.08, "reed": 0.07, "iris": 0.07, "bramble": 0.02, "sapling": 0.04, "meadow": 0.09,
        "flowers": 0.1, "fireweed": 0.08, "ivy": 0.02, "bush": 0.03, "thicket": 0.02}
MEADOW = ["meadow_a", "meadow_b", "meadow_c", "meadow_d"]
TALL, LOW = ["*grass_tall_a", "*grass_tall_b"], ["*grass_low_a", "*grass_low_b"]
NETTLE, BRAMBLE, FERN = ["nettle_a", "nettle_b"], ["bramble_a", "bramble_b"], ["fern_a", "fern_b", "fern_c"]
RUSH, REED, IRIS = ["rush_a", "rush_b", "rush_c"], ["reed_a", "reed_b", "reed_c"], ["iris_a", "iris_b"]
ACROSS = math.pi / 2


def farmhouse(m):
    m.into("FarmhouseRuin")
    m.wall("farm_north_a", 24.1, 8.5)
    m.wall("farm_north_b", 29.4, 8.5)
    m.wall("farm_west", 22.5, 10.5, ACROSS)
    m.wall("farm_low_1", 22.5, 12.6, ACROSS)
    m.wall("farm_low_2", 30.5, 10.2, ACROSS)
    m.wall("farm_low_1", 30.5, 12.5, ACROSS)
    m.wall("farm_low_2", 23.1, 13.5)
    m.wall("farm_low_1", 24.8, 13.5)
    m.wall("farm_low_3", 29.4, 13.5)
    m.put("hearth", 24.0, 9.4, 0)
    m.solid("hearth", 24.0, 9.4, 1.5, 0.8, 1.6)
    m.put("beams", 28.4, 10.8, 0.2)
    m.solid("beams", 28.3, 10.7, 1.8, 1.0, 0.8, 0.2)
    m.put("tiles", 28.0, 12.0, 0.4)
    m.put("ivy_a", 25.1, 9.0, 0, y=2.35)
    m.put("ivy_b", 28.9, 9.0, 0, y=1.6)
    m.put("ivy_b", 23.4, 14.0, 0, y=0.85)
    m.put("ivy_a", 30.0, 14.0, 0, (0.9, 0.8, 1), y=0.8)
    m.bed(NETTLE, 21.5, 11.6, 7, 0.35, 1.5)
    m.bed(TALL, 24.0, 14.5, 6, 1.6, 0.25, (0.7, 1.0))
    m.bed(TALL, 29.6, 14.5, 6, 1.6, 0.25, (0.7, 1.0))
    m.put("*outer_rubble", 31.7, 9.4, 0.6, 0.9)
    m.put("*outer_rubble", 31.4, 11.8, 2.1, 0.7)
    m.put("tower_blocks", 21.2, 9.4, 0.7, 0.55)
    m.put("tile_heap", 27.3, 9.2, 0.3, 0.7)
    m.put("beams", 26.6, 9.9, 2.3, 0.62)
    m.put("sapling_a", 29.5, 11.9, 0.4)
    m.bed(FERN, 29.5, 9.7, 4, 0.7, 0.4, (0.6, 0.9), avoid="~")
    m.bed(FERN, 23.4, 12.6, 3, 0.4, 0.5, (0.5, 0.8), avoid="~")
    m.bed(LOW, 27.6, 12.6, 5, 1.6, 0.6, (0.5, 0.8), avoid="~")
    for x, z, k in [(25.2, 12.5, 0), (28.7, 9.6, 1), (26.8, 11.4, 0)]:
        m.put(f"*rooms/moss_patch_{k}", x, z, y=0.02)
    m.put("ivy_b", 22.5, 10.9, ACROSS, y=1.45)
    m.put("ivy_a", 30.5, 10.6, ACROSS, y=0.85)
    m.put("leaf_drift", 24.9, 12.9, 0.4, 0.8, y=0.02)
    m.bed(["*rock", "*pebble"], 28.6, 15.0, 6, 2.2, 0.5, (0.8, 1.5), avoid="~")
    m.bed(["*rock", "*pebble"], 21.3, 12.9, 5, 0.6, 1.4, (0.8, 1.6), avoid="~")
    m.bed(TALL, 31.4, 13.6, 5, 0.6, 1.0, (0.8, 1.1))
    m.put("*ward/ladder", 30.2, 14.05, math.pi, y=0.0)


def kitchen(m):
    m.into("KitchenRuin")
    m.wall("farm_north_b", 41.4, 8.5, math.pi)
    m.wall("farm_low_3", 37.6, 8.5)
    m.wall("farm_west", 42.5, 10.5, -ACROSS)
    m.wall("farm_low_1", 42.5, 12.6, ACROSS)
    m.wall("farm_low_2", 36.5, 10.2, ACROSS)
    m.wall("farm_low_2", 37.1, 13.5, math.pi)
    m.wall("farm_low_2", 41.9, 13.5)
    m.put("hearth", 40.9, 9.4, 0)
    m.solid("hearth", 40.9, 9.4, 1.5, 0.8, 1.6)
    m.put("trough", 38.0, 9.6, 0.05)
    m.solid("trough", 38.0, 9.6, 1.8, 0.7, 0.6)
    m.put("tiles", 38.6, 11.6, 1.2, 0.9)
    m.put("ivy_a", 41.9, 9.0, 0, y=1.5)
    m.put("ivy_b", 37.2, 9.0, 0, y=0.85)
    m.put("ivy_a", 41.8, 14.0, 0, (0.8, 0.8, 1), y=0.8)
    m.put("*outer_rubble", 35.6, 12.2, 2.3, 0.9)
    m.put("*outer_rubble", 43.6, 9.2, 1.0, 0.75)
    m.put("tile_heap", 37.6, 12.4, 1.8, 0.65)
    m.put("beams", 38.9, 10.6, 1.1, 0.7)
    m.put("*ward/home_table", 41.4, 10.9, 0.5, 1.0, y=0.05, tilt=(0.0, 0.2))
    m.solid("table", 41.4, 10.9, 1.2, 0.8, 0.8, 0.5)
    m.put("*ward/shelf_goods_a", 39.4, 9.15, 0.0, y=0.02)
    m.put("*ward/pot_b", 40.0, 9.9, 0.3)
    m.put("sapling_b", 37.4, 11.0, 1.4, 0.9)
    m.bed(FERN, 41.8, 12.4, 3, 0.4, 0.4, (0.5, 0.85), avoid="~")
    m.bed(FERN, 37.4, 9.6, 3, 0.4, 0.5, (0.5, 0.8), avoid="~")
    m.bed(LOW, 39.4, 12.8, 4, 1.2, 0.5, (0.5, 0.8), avoid="~")
    m.put("ivy_b", 42.5, 10.8, ACROSS, y=1.45)
    m.put("ivy_a", 36.5, 10.4, ACROSS, y=0.85)
    for x, z, k in [(39.9, 12.2, 1), (38.4, 9.7, 0)]:
        m.put(f"*rooms/moss_patch_{k}", x, z, y=0.02)
    m.bed(["*rock", "*pebble"], 36.0, 14.4, 6, 1.6, 0.6, (0.8, 1.5), avoid="~")
    m.bed(["*rock", "*pebble"], 43.4, 13.4, 5, 0.8, 0.9, (0.8, 1.6), avoid="~")
    m.bed(TALL + ["*fireweed"], 35.4, 10.0, 5, 0.4, 1.4, (0.8, 1.1))
    m.bed(NETTLE, 43.5, 11.0, 7, 0.35, 1.6)
    m.bed(TALL, 37.0, 14.5, 5, 1.2, 0.25, (0.7, 1.0))
    m.bed(TALL, 42.0, 14.5, 5, 1.0, 0.25, (0.7, 1.0))


def footings(m, name, seed):
    """The outline of a building that is gone: low courses with gaps, all of it walked over."""
    x, y, w, d = PLOTS[name]
    m.into(name.title().replace("_", "") + "Footings")
    r = random.Random(seed)
    for side in range(4):
        long, at = (w if side % 2 == 0 else d), 0.0
        while at < long - 0.5:
            k = r.choice("abc")
            size = {"a": 1.9, "b": 1.3, "c": 0.8}[k]
            if at + size > long + 0.2:
                break
            if r.random() < 0.72:
                mid = at + size / 2
                px, pz = [(x + mid, y + 0.4), (x + w - 0.4, y + mid), (x + mid, y + d - 0.4), (x + 0.4, y + mid)][side]
                m.put("yard_footing_" + k, px, pz, (0 if side % 2 == 0 else ACROSS) + r.uniform(-0.06, 0.06))
            at += size + r.uniform(0.1, 0.5)
    for _ in range(5):
        m.put(r.choice(["*rock", "*pebble", "*rock"]), x + r.uniform(0.8, w - 0.8), y + r.uniform(0.8, d - 0.8), size=r.uniform(0.8, 1.2))
    m.put("slabs_lifted", x + w * r.uniform(0.35, 0.65), y + d * 0.5, size=0.8)
    for _ in range(3):
        m.bed(LOW + TALL[:1], x + r.uniform(0, w), y + r.choice([0.2, d - 0.1]), 3, 0.7, 0.2, (0.6, 0.9))


# Where the plough, the scarecrow and the wheel lie; the growth leaves them in sight.
RELICS = [(40.4, 32.4), (35.2, 40.6), (28.0, 39.4)]


def fields(m):
    # The game draws the first field from assets/homestead/farm.json (FarmPlots.cs).
    for i, (fx, fy, fw, fd) in list(enumerate(FIELDS))[1:]:
        m.into(f"Field{i + 1}Growth")
        # The old plough lines, broken where something grew through.
        for k in range(fd):
            z, x = fy + 0.55 + k * 0.97, fx + 0.3
            while x < fx + fw - 1.8:
                kind, long = m.r.choice([("a", 4.2), ("b", 3.0), ("c", 2.0)])
                if x + long > fx + fw:
                    kind, long = "c", 2.0
                if m.r.random() < 0.72:
                    m.put("yard_furrow_" + kind, x + long / 2, z + m.r.uniform(-0.06, 0.06), m.r.choice([0, math.pi]))
                x += long + m.r.uniform(0.0, 0.5)
        for _ in range(16):
            x, z = fx + m.r.uniform(0.8, fw - 0.8), fy + m.r.uniform(0.7, fd - 0.7)
            kinds, n = m.r.choice([(TALL, 5), (TALL + NETTLE, 5), (NETTLE, 5), (BRAMBLE, 2), (FERN[:2], 3), (TALL + ["*fireweed"], 5)])
            m.bed(kinds, x, z, n, 1.3, 0.9, (0.75, 1.1), off=lambda px, pz, f=(fx, fy, fw, fd): not inside(px, pz, f)
                  or any(math.hypot((px - a) / 1.7, (pz - b) / 1.3) < 1 for a, b in RELICS))
        stumps = [(fx + 2.3 + i, fy + 1.6), (fx + 7.6, fy + 3.9), (fx + 4.4, fy + 4.6)][:3 if i != 2 else 2]
        for x, z in stumps:
            m.put("yard_stump", x, z, size=m.r.uniform(0.62, 0.85))
            m.solid("stump", x, z, 0.36, 0, 0.7)
        for _ in range(7):
            x, z = fx + m.r.uniform(0.5, fw - 0.5), fy + m.r.uniform(0.5, fd - 0.5)
            m.put(m.r.choice(["*rock", "*rock", "*pebble"]), x, z, size=m.r.uniform(0.9, 1.5))
        for _ in range(2):
            x, z = fx + m.r.uniform(1, fw - 1), fy + m.r.uniform(1, fd - 1)
            if all(math.hypot(x - a, z - b) > 1.3 for a, b in stumps):
                m.put("*boulder_" + m.r.choice("ab"), x, z, size=0.75, y=-0.08)
                m.solid("boulder", x, z, 0.32, 0, 0.7)
    m.into("Field2Relics")
    m.put("yard_plough", 40.4, 32.4, 0.35, y=0.0)
    m.solid("plough", 40.4, 32.4, 1.9, 0.5, 0.7, 0.35)
    m.bed(TALL, 40.3, 31.9, 6, 1.6, 0.3, (0.8, 1.1))
    m.into("Field4Relics")
    m.put("yard_scarecrow", 35.2, 40.6, 0.55, 1.05)
    m.bed(TALL + LOW, 35.0, 39.7, 5, 1.8, 0.3, (0.6, 0.9))
    m.into("Field3Relics")
    m.put("*ward/cart_wheel", 28.6, 39.2, 0.4, 1.25, y=0.08, tilt=(1.25, 0))
    m.put("*rooms/broken_axle", 27.4, 39.7, 0.9, y=0.05)
    m.bed(TALL, 28.0, 39.2, 5, 1.2, 0.5, (0.8, 1.1))
    # What is left of the walls along the road and between the fields: low, with gaps to walk through.
    m.into("FieldEdges")
    for k, x, z, a in [("a", 21.2, 29.2, 0.05), ("b", 23.5, 29.3, -0.06), ("c", 28.6, 29.2, 0.1), ("b", 33.4, 29.2, 0.05), ("a", 36.6, 29.3, -0.04), ("c", 40.8, 29.2, 0.0),
                       ("b", 21.4, 37.0, 0.04), ("c", 25.9, 37.1, 0.0), ("a", 35.0, 37.0, 0.05), ("c", 39.6, 37.0, -0.1)]:
        m.put("field_wall_" + k, x, z, a)
        m.solid("field_wall", x, z, {"a": 2.0, "b": 1.6, "c": 1.0}[k], 0.7, 0.8, a)
        m.bed(TALL + LOW + MEADOW[:1], x, z - 0.6, 3, 1.4, 0.2, (0.6, 0.95))
        m.bed(["*rock", "*pebble"], x + 1.3, z + 0.2, 3, 0.9, 0.5, (0.8, 1.5))
    for x, z in [(26.4, 29.3), (38.8, 29.4), (23.6, 37.1), (37.4, 37.1), (32.6, 37.0)]:
        m.bed(BRAMBLE + TALL, x, z, 3, 0.7, 0.3, (0.6, 0.85))
    for k, x, z, a in [("a", 42.7, 31.4, ACROSS), ("b", 42.8, 34.2, ACROSS), ("a", 42.7, 40.2, ACROSS), ("b", 19.3, 32.0, -ACROSS), ("a", 19.3, 40.0, ACROSS), ("b", 19.2, 42.6, ACROSS)]:
        m.put("fence_" + k, x, z, a)
        m.solid("fence", x, z, 2.1, 0.25, 1.0, a)
        m.bed(TALL + NETTLE[:1], x + 0.3, z, 4, 0.25, 1.5, (0.7, 1.05))


def camp(m):
    """Where the settlers sleep until there is a roof: a fire, seats round it, beds under a cloth, a cart half unloaded."""
    m.into("Camp")
    x, z = 24.2, 18.0
    m.scene("res://scenes/homestead/campfire.tscn", "campfire", x, z)
    m.solid("fire", x, z, 0.5, 0, 0.6)
    for dx, dz, a in [(-1.35, 0.55, 1.25), (0.1, -1.45, 0.1), (1.35, 0.75, -1.1)]:
        m.put("*ward/log_seat", x + dx, z + dz, a, 1.15)
    m.put("*ward/kettle", x + 0.62, z + 0.35, 0.8)
    m.put("*ward/bowl_set", x - 0.75, z + 1.05, 0.3)
    # Goes once the farmhouse has beds; the fire and its seats stay.
    m.into("CampGear")
    m.put("yard_tent", 21.4, 16.0, 0.35, 1.12)
    m.solid("tent", 21.4, 15.9, 2.1, 2.4, 1.5, 0.35)
    m.put("*ward/bedroll", 23.2, 16.4, 0.18, 1.35, y=0.02)
    m.put("*ward/blanket_thrown", 25.6, 19.4, 0.9, y=0.02)
    m.put("*ward/blanket_folded", 23.7, 16.0, 0.4)
    m.put("*story/player_pack", 24.0, 16.5, 0.6)
    m.put("*ward/hand_lantern", 22.6, 17.3, 0.2)
    m.put("*ward/handcart", 21.2, 18.9, 0.35)
    m.solid("handcart", 21.2, 18.9, 1.5, 1.0, 1.0, 0.35)
    for k, dx, dz, a in [("ward/sack_a", 22.6, 19.4, 0.2), ("ward/sack_b", 23.0, 19.7, 1.0), ("ward/sack_a", 22.3, 19.9, 2.0), ("ward/basket_a", 23.5, 20.0, 0.3), ("ward/crate_a", 21.3, 20.1, 0.3),
                         ("rooms/toolbox", 24.6, 20.0, 0.5), ("ward/tool_roll", 25.3, 20.5, 0.3), ("ward/rope_coil", 22.7, 20.4, 0.0), ("ward/basket_b", 20.3, 19.9, 0.8)]:
        m.put("*" + k, dx, dz, a, y=0.01)
    m.put("*sewer/shovel", 21.9, 19.6, 0.6, tilt=(0.0, 0.28))
    m.put("yard_straw_a", 21.7, 17.0, 0.4)
    m.put("yard_straw_b", 22.9, 18.9, 1.4)
    m.put("*ward/wood_stack", 25.9, 16.2, 0.1, 0.6)
    m.into("CampGrass")
    m.bed(TALL + LOW, 19.9, 16.6, 8, 0.4, 1.6, (0.7, 1.0))

    m.into("Settlers")
    for who, px, pz, face, frame in [("elara", 25.8, 17.6, (-1, 0.4), 0), ("fenwick", 22.6, 18.0, (1, 0.4), 2), ("tharr", 40.0, 23.0, (1, -0.4), 1), ("arkus", 43.4, 22.7, (1, -0.4), 3)]:
        # By their art, not by HeroId: the field takes a HeroId for someone who has already joined the party.
        m.ext[f"res://assets/sprites/heroes/{who}/sprite.tres"] = ("Resource", who + "_art")
        m.scene("res://scenes/world/ward_person.tscn", who, px, pz, PersonId=f'"homestead_{who}"', Definition=f'ExtResource("{who}_art")', StartFrame=frame, Facing=f"Vector2({face[0]}, {face[1]})")


def meadow(m):
    """The open grass: bare gaps, thick clumps, drifts of flowers, and undergrowth where the wood begins."""
    m.into("MeadowGaps")
    for y in range(4, 47):
        x = 2
        while x < 61:
            start = x
            while x < 61 and m.g[y][x] in ".*" and noise(x, y, 4.2, 91) > 0.55:
                x += 1
            if x > start:
                m.bare("ground", start, y, x - start, 1)
            x += 1
    m.into("Meadow")
    plots = [r for n, r in PLOTS.items() if n not in ("farmhouse", "kitchen")]
    busy = lambda px, pz: any(inside(px, pz, f) for f in FIELDS + [YARD, CAMP])
    for _ in range(46):
        x, z = m.r.uniform(3, 61), m.r.uniform(5, 46)
        if m.at(x, z) not in ".*" or busy(x, z):
            continue
        thick = 0.5 if any(inside(x, z, p) for p in plots) else 1
        kinds, n = m.r.choice([(TALL, 9), (TALL + LOW, 9), (TALL + ["*fireweed"], 8), (MEADOW + LOW, 8), (MEADOW, 6), (FERN[:2] + LOW, 6)])
        m.bed(kinds, x, z, int(n * thick), 1.3, 0.9, (0.75, 1.2), off=busy)
    # Undergrowth along the wood, thick in some places and missing in others.
    for y in range(3, 47):
        for x in range(2, 62):
            if m.g[y][x] not in ".*" or busy(x, y) or any(inside(x, y, p) for p in plots):
                continue
            near = sum(m.at(x + dx, y + dy) == "#" for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if near >= 2 and noise(x, y, 5, 15) > 0.42 and m.r.random() < 0.42:
                k = m.r.choice(["*bush", "*bush_low", "*bush_low", "fern_a", "fern_b", "fern_c", "bramble_a", "*grass_tall_a", "*grass_tall_b", "*mushroom", "sapling_a", "*rock"])
                m.put(k, x + m.r.uniform(0.2, 0.8), y + m.r.uniform(0.2, 0.8), size=m.r.uniform(0.75, 1.15))
    for x, z, k in [(9.6, 8.4, "a"), (18.8, 18.6, "b"), (47.6, 13.8, "a"), (3.4, 38.6, "b"), (46.4, 37.2, "a"), (60.2, 29.8, "b")]:
        m.put("*boulder_" + k, x, z, size=0.9, y=-0.08)
        m.solid("boulder", x, z, 0.4, 0, 0.8)
        m.bed(LOW + MEADOW, x, z + 0.4, 4, 0.7, 0.4, (0.7, 1.0))


def life(m):
    m.into("Animals")
    drake = m.animal("duck", 53.8, 40.6, 1, [(46, 30), (62, 48)])
    m.animal("duck_hen", 55.0, 41.5, -1, [(47, 29), (62, 47)], frame=9, follows=drake)
    m.animal("duck_hen", 53.2, 42.2, 1, [(48, 28), (62, 46)], frame=18, follows=drake)
    m.animal("frog", 50.6, 41.2, 1, [(53.2, 41.2), (53.0, 40.0)])
    a = m.animal("rabbit", 43.8, 36.4, -1, [(47.5, 46.5), (42.0, 47.0)])
    m.animal("rabbit", 44.8, 36.9, -1, [(48.5, 46.5), (43.0, 47.0)], frame=7, follows=a)
    m.animal("rabbit", 18.2, 41.2, 1, [(17.0, 47.5), (3.0, 42.0)], frame=3)
    m.animal("crow", 19.3, 31.05, 1, [(2.0, 22.0), (12.0, 48.0)], y=0.98)
    a = m.animal("crow", 36.4, 34.0, -1, [(60, 30), (44, 48)], frame=5)
    m.animal("crow", 37.6, 34.4, 1, [(61, 31), (45, 48)], frame=14, follows=a)
    m.animal("doe", 10.0, 9.2, 1, [(2.5, 3.0), (18.0, 2.5)])
    for kind, x, z in [("butterflies", 29.0, 20.8), ("butterflies", 11.4, 35.6), ("butterflies", 17.0, 21.6), ("butterflies", 46.6, 14.0), ("bees", 13.0, 33.0), ("dragonflies", 52.0, 43.0), ("dragonflies", 56.6, 39.6)]:
        m.scene(f"res://scenes/world/wildlife/{kind}.tscn", kind, x, z)
    m.into("Air")
    m.scene("res://scenes/homestead/drifting_leaves.tscn", "drifting_leaves", 32, 24, 5.0)


def grounds(m):
    # Each tree is a group of its own, which scenes/homestead/hardwoods.tscn names, and blocks its share of the path.
    for i, (x, z, q, a, sx, w) in enumerate([(33.6, 6.0, 0.9, 0.3, 33.5, 1.4), (32.2, 4.9, 0.95, 2.1, 32.05, 1.5), (35.0, 4.7, 1.0, 4.0, 34.95, 1.5)]):
        m.into(f"NorthHardwood{i + 1}")
        m.tree("giant", x, z, 0, a, q)
        m.solid("hardwood", sx, 5.6, w, 1.6, 2.0)
    m.into("NorthHardwoodGrowth")
    m.bed(FERN, 33.5, 6.9, 5, 2.6, 0.3, (0.8, 1.1), avoid="~")
    m.bed(["bramble_a"], 33.4, 6.2, 2, 1.8, 0.2, (0.7, 0.9), avoid="~")

    m.into("Orchard")
    for i, (x, z) in enumerate(ORCHARD):
        if i == DEAD:
            m.tree("oak_dead", x, z, 0, 0.8, 0.62)
            m.solid("dead", x, z, 0.3, 0)
            m.put("driftwood", x + 1.2, z + 1.0, 0.5, 0.8)
            m.bed(["*mushroom"], x + 0.4, z + 0.5, 3, 0.5, 0.4)
            m.bed(TALL + FERN, x, z + 0.2, 5, 0.9, 0.5, (0.6, 1.0))
            continue
        x, z = x + m.r.uniform(-0.35, 0.35), z + m.r.uniform(-0.3, 0.3)
        m.tree("apple", x, z, i % 3, m.r.uniform(-0.5, 0.5), m.r.uniform(0.86, 1.12))
        m.solid("apple", x, z, 0.28, 0)
        if i in (1, 2, 5, 7, 8, 11):
            m.put("windfalls", x + 0.3, z + 0.9)
        m.bed(TALL, x - 0.2, z + 0.1, 5, 1.0, 0.5, (0.6, 1.0))
    for x, z in [(7.8, 32.8), (11.4, 35.6), (14.6, 32.4), (8.0, 38.4), (12.4, 38.6)]:
        m.bed(TALL + LOW, x, z, 9, 1.5, 0.8, (0.7, 1.1))
        m.bed(MEADOW + ["*flowers_mixed"], x + 0.9, z + 0.4, 3, 1.2, 0.8)
    m.bed(["*mushroom"], 10.2, 33.0, 4, 1.8, 1.6)

    m.into("Yard")
    # The well itself and the bedroll stand in homestead.tscn, where the interact key finds them.
    m.solid("well", 33.0, 20.0, 0.75, 0, 1.0)
    m.put("*ward/bucket", 34.15, 20.5, 0.5)
    m.put("yard_board", 24.0, 22.5, 0.0)
    m.solid("planning_board", 24.0, 22.5, 1.9, 0.35, 1.6)
    m.put("log_pile", 43.0, 23.0, 0.2, 0.9)
    m.solid("logs", 43.0, 23.0, 1.5, 1.7, 0.9, 0.2)

    m.into("YardWear")
    for x, z in [(29.4, 23.6), (37.6, 16.4), (24.5, 20.6), (39.7, 20.3), (35.8, 24.2), (30.4, 17.0)]:
        m.bed(["*pebble", "*rock"], x, z, 4, 1.4, 0.9, (0.6, 1.0), avoid="~")
    for x, z, n in [(29.6, 20.0, 7), (36.6, 17.4, 8), (30.4, 16.4, 6), (37.6, 21.4, 8), (27.6, 20.6, 8), (22.6, 21.2, 6), (36.2, 23.6, 7), (28.6, 24.2, 7), (41.4, 18.6, 7), (25.6, 21.4, 4)]:
        m.bed(LOW + LOW + TALL, x, z, n, 1.5, 0.9, (0.55, 0.95), avoid=",~:")
    for x, z in [(29.2, 21.0), (37.4, 17.8), (41.8, 17.0), (22.6, 24.0)]:
        m.bed(MEADOW, x, z, 3, 1.0, 0.7, (0.8, 1.05), avoid=",~:")
    for x, z, a in [(37.4, 24.6, 0.35), (33.9, 25.5, 0.12), (27.0, 25.4, -0.1), (32.3, 23.6, 1.25), (39.6, 23.4, 0.5)]:
        m.put("yard_ruts", x, z, a, y=0.03)
    m.put("puddle_b", 36.8, 24.4, 0.4, 0.85, y=0.0)
    for x, z, k in [(29.2, 24.8, "a"), (26.2, 19.8, "b"), (39.4, 21.3, "a"), (38.4, 24.8, "b"), (34.6, 16.2, "b")]:
        m.put("yard_straw_" + k, x, z)
    for x, z in [(30.4, 22.6), (22.9, 20.2), (41.0, 19.4)]:
        m.put("leaf_drift", x, z, size=0.7)

    # Slates off the two ruins. Each building clears its own.
    m.into("FarmhouseSlates")
    m.put("slabs_loose", 27.2, 15.6, 0.3, 0.95)
    m.put("slabs_loose", 28.6, 18.6, 1.7, 0.8)
    m.put("slabs_loose", 31.0, 20.4, 0.5, 0.9)
    m.into("KitchenSlates")
    m.put("slabs_loose", 39.9, 15.8, 2.2, 0.95)
    m.put("slabs_lifted", 37.6, 19.4, 0.9, 0.75)

    m.into("WellSide")
    for i, (x, z, k, q) in enumerate([(33.7, 20.9, "a", 1.25), (35.3, 19.8, "a", 0.9), (31.7, 20.6, "b", 1.0), (34.9, 22.3, "b", 0.8)]):
        m.put("yard_damp_" + k, x, z, size=(q, 1, q), y=0.03 + 0.006 * i)
    m.put("puddle_b", 34.2, 21.5, 0.3, (0.95, 1, 0.8), y=0.035)
    m.put("trough", 35.6, 19.3, ACROSS + 0.12)
    m.solid("trough", 35.6, 19.3, 0.8, 1.9, 0.6, 0.12)
    m.put("*ward/ladle_bucket", 35.0, 20.7, 0.9)
    m.bed(LOW + ["fern_a"], 35.9, 18.4, 5, 0.7, 0.35, (0.6, 0.9), avoid="~")
    m.bed(FERN[:2], 32.1, 19.1, 3, 0.4, 0.3, (0.5, 0.7), avoid="~")

    camp(m)

    m.into("WoodYard")
    m.put("yard_chop", 40.9, 22.3, 0.5)
    m.solid("block", 40.9, 22.3, 0.3, 0, 0.7)
    m.put("*ward/wood_stack", 42.6, 21.0, 0.15)
    m.solid("stack", 42.6, 21.0, 1.3, 0.6, 0.9, 0.15)
    m.put("*rooms/sled", 41.6, 24.2, 0.5)
    for x, z, k, a in [(43.6, 19.6, "a", 0), (44.1, 20.3, "b", 0.6), (42.9, 19.3, "c", 1.2)]:
        m.put(f"*ward/barrel_{k}", x, z, a)
    m.solid("barrels", 43.7, 19.8, 1.3, 1.0, 1.0)
    m.put("*ward/crate_b", 40.7, 15.1, 0.3)
    m.put("*ward/junk_pile_a", 44.4, 21.4, 0.4, 0.9)
    m.bed(TALL + NETTLE, 44.4, 20.6, 7, 0.6, 1.2, (0.7, 1.0))

    m.into("ShadeTrees")
    for kind, x, z, v, q in [("canopy", 18.4, 22.4, 0, 1.2), ("canopy", 49.2, 18.2, 1, 0.95), ("birch", 48.6, 11.4, 0, 1.0), ("birch", 20.2, 7.2, 1, 1.0), ("birch", 11.4, 7.6, 0, 1.05),
                             ("thorn", 17.6, 16.4, 0, 1.0), ("birch", 51.4, 13.2, 1, 0.95), ("birch", 44.8, 38.4, 0, 1.05), ("canopy", 14.6, 45.6, 0, 1.0),
                             ("thorn", 50.4, 23.2, 1, 0.9), ("conifer", 4.4, 44.0, 0, 0.9), ("birch", 3.6, 20.2, 1, 1.0), ("canopy", 58.4, 31.2, 1, 0.95), ("thorn", 60.4, 21.6, 0, 1.0)]:
        m.tree(kind, x, z, v, m.r.uniform(0, 6), q)
        m.solid("tree", x, z, 0.32, 0)
        m.bed(TALL + LOW, x, z + 0.2, 5, 0.8, 0.6, (0.6, 1.0))
        m.put("leaf_drift", x + 0.4, z + 0.8, size=0.6)

    meadow(m)
    life(m)

    m.into("BarnGround")
    m.bare("barn", 44, 28, 7, 9)

    m.into("SouthHedge")
    x = LOW_SOUTH[0] + 1.0
    while x < W - 1:
        for z, kinds, q in [(47.0, ["*bush_low", "*bush_low", "fern_a", "bramble_a"], (0.8, 1.05)), (47.9, ["*bush", "*bush_low", "bramble_b", "nettle_b"], (0.85, 1.1)), (49.0, ["*bush", "*bush", "sapling_b"], (0.95, 1.2))]:
            if m.at(x, min(z, H - 1)) != "~":
                m.put(m.r.choice(kinds), x + m.r.uniform(-0.25, 0.25), z + m.r.uniform(-0.25, 0.25), size=m.r.uniform(*q))
        x += 0.95
    for x, long in [(35.0, 36.0), (59.6, 7.0)]:
        m.solid("hedge", x, 48.0, long, 0.8, 1.0)
    for x, k in [(20.4, "a"), (33.8, "b"), (46.2, "a")]:
        m.put("*boulder_" + k, x, 46.6, size=0.8, y=-0.08)
        m.solid("boulder", x, 46.6, 0.38, 0, 0.8)

    m.into("Road")
    for x in (4, 9.6, 16.4, 44.6, 49.4):
        m.put("road_grass_" + m.r.choice("ab"), x, 26.5, m.r.uniform(-0.1, 0.1), 0.9)
    for x, k in [(7, "a"), (13, "b"), (20, "a"), (47, "b")]:
        m.put("ruts_" + k, x, 26.5, 0.0, y=0.015)
    for z in (31.0, 35.4, 40.2):
        m.put("road_grass_" + m.r.choice("ab"), 31.0, z, ACROSS, 0.7)
    for z in (9.0, 12.6):
        m.put("road_grass_" + m.r.choice("ab"), 33.5, z, ACROSS, 0.7)
    for x, z in [(2.4, 24.3), (2.4, 28.7)]:
        m.put("*outer_road_marker", x, z, 1.4, 1.2)
        m.solid("marker", x, z, 0.3, 0, 1.2)

    m.into("BrokenBridge")
    m.put("yard_bridge_west", 53.0, 26.5, 0.0)
    m.put("yard_bridge_east", 56.0, 26.5, 0.0)
    for x, z, a in [(52.3, 24.4, 0.1), (56.7, 24.4, -0.1), (52.3, 28.6, 3.2), (56.7, 28.6, 3.0)]:
        m.put("bridge_foot", x, z, a)
        m.solid("bridge_foot", x, z, 1.2, 0.5, 0.7, a)

    m.into("Water")
    for z, side, n in [(4, 1, 7), (10, -1, 9), (15, 1, 8), (20, -1, 7), (31, 1, 9), (34, -1, 6), (47, 1, 5)]:
        for _ in range(n):
            pz = z + m.r.gauss(0, 1.0)
            west = stream_west(int(pz))
            m.put(m.r.choice(RUSH + (IRIS if n > 7 else RUSH)), (west if side < 0 else west + 3) + side * m.r.uniform(-0.45, 0.35), pz, size=m.r.uniform(0.75, 1.1), y=-0.12)
    m.bed(REED, 51.4, 43.4, 9, 1.4, 1.0, (0.7, 1.0), only="~%", y=-0.12)
    m.bed(REED, 57.4, 38.8, 10, 1.2, 1.2, (0.75, 1.05), only="~%", y=-0.12)
    m.bed(RUSH, 57.8, 43.6, 7, 1.4, 0.8, only="~%.", y=-0.08)
    m.bed(IRIS, 51.0, 37.6, 4, 0.8, 0.5, only="~%.", y=-0.08)
    for x, z, k in [(56.4, 41.8, "a"), (57.2, 40.7, "c"), (52.0, 41.9, "b"), (51.7, 39.4, "c")]:
        m.put("lily_" + k, x, z, y=0.01)
    for x, z, k, q in [(53.6, 17.2, "b", 0.7), (54.6, 17.7, "a", 0.55), (55.2, 16.9, "b", 0.45)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.12)
    m.put("oak_fallen", 49.6, 42.6, 0.95, 0.72, y=-0.1)
    m.solid("trunk", 49.6, 42.6, 3.6, 0.5, 0.7, 0.95)
    m.bed(["*mushroom"] + FERN, 48.8, 43.0, 6, 0.9, 0.8, (0.6, 0.9))
    m.put("driftwood", 57.9, 41.6, 1.2, 0.75, y=-0.05)
    for x, z, q in [(50.0, 39.2, 1.0), (50.6, 38.7, 0.85), (51.1, 38.2, 0.9), (52.6, 31.8, 0.9), (53.1, 32.2, 0.8), (52.6, 22.4, 0.9), (53.2, 22.0, 0.8), (52.5, 12.6, 0.9)]:
        m.put("*outer_step_stone", x, z, size=q, y=0.0)
    for x, z in [(52.6, 6.6), (52.6, 13.6), (52.7, 20.8), (56.4, 18.8), (52.6, 30.4), (56.4, 32.6), (50.2, 40.4), (52.2, 45.4), (56.8, 45.0), (58.9, 41.0), (52.5, 35.8)]:
        m.bed(["*rock", "*pebble", "*rock"], x, z, 6, 0.6, 1.2, (0.9, 2.0), avoid="")
        m.bed(TALL + RUSH, x, z, 4, 0.7, 1.2, (0.7, 1.0))
    for x, z, k, q in [(52.4, 29.6, "a", 0.7), (56.8, 34.0, "b", 0.8), (49.9, 38.0, "b", 0.7), (57.0, 12.4, "a", 0.8), (58.9, 43.0, "a", 0.7), (52.3, 17.8, "a", 0.6)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.1)
        m.solid("boulder", x, z, 0.4 * q + 0.05, 0, 0.7)
    m.bed(REED, 50.6, 42.0, 5, 0.6, 1.0, (0.7, 1.0), only="~%", y=-0.12)
    m.bed(IRIS, 52.4, 45.0, 5, 1.0, 0.5, only="~%.", y=-0.06)
    m.tree("willow", 48.7, 41.0, 0)
    m.solid("willow", 48.7, 41.0, 0.4, 0)


def main():
    m = Yard(ground())
    farmhouse(m)
    kitchen(m)
    for i, name in enumerate(("infirmary", "apothecary", "smithy", "trading_post")):
        footings(m, name, 40 + i)
    fields(m)
    grounds(m)
    m.write()


if __name__ == "__main__":
    main()
