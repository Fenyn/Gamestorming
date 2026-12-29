"""Writes the lake: the text picture assets/world/screens/f2_lake.txt, what stands on it (scenes/homestead/f2_day_one.tscn),
and the reeds, wild food and duck eggs to gather (scenes/homestead/f2_map.tscn). Run it, build the sand, then paint the picture:
  python tools/world/homestead/draw_lake.py
  Godot --headless --path . -s tools/art/outer/build_lake.gd
  tools/world/screens.ps1 paint f2_lake
1 square is 1 m, x from the west, y (world z) from the north."""
import math
import os
import random

import draw_homestead as home
from draw_homestead import ACROSS, FERN, IRIS, LOW, MEADOW, NETTLE, REED, RUSH, TALL, inside, noise

W, H = 54, 32
WEST, NORTH = 8, 15  # the middle row of the farm's road and the middle column of the wood's
RIVER = 18  # the river's west column, the wood's 26
DOCK = (14, 14, 7, 3)
FORD = (18, 7, 3, 2)  # the footbridge
SMOKER = (30, 1, 10, 6)
SHRINE = (3, 19, 7, 7)
MIDDLE = (31, 18.4, 16.3, 8.6)
# Where feet wore the ground: half the width, then the points of the path.
WORN = [(1.6, (0, 8.5), (9, 8.5), (15.5, 7.6)), (1.6, (15.5, 0), (15.5, 8)), (1.5, (10.5, 9), (11.6, 12.5), (12.4, 15.5)), (0.8, (15.5, 8.1), (22, 8.1)),
        (0.55, (21, 8.1), (26, 7.4), (32, 7.4), (41, 7.8), (46.5, 10.4), (49.4, 14.5), (49.8, 20), (47.6, 25), (42, 28), (33, 28.9), (24, 28.9), (17, 28.2), (12, 25.6), (11.4, 20), (12, 16))]

# What the player gathers, by square. Kinds and yields: G:/ug_riverside/SPOTS.md.
SPOTS = {
    "lake_reeds": [(13, 21), (14, 23), (13, 25), (16, 27), (19, 27), (40, 11), (47, 21), (28, 9)],
    "lake_berries": [(23, 5), (43, 5), (50, 24), (10, 27)],
    "field_mushroom": [(4, 13), (26, 4), (51, 17)],
    "wild_leek": [(8, 4), (22, 29), (38, 29)],
    "duck_nest": [(14, 26), (15, 20), (46, 23)],
}
FOOD = [s for k in ("lake_berries", "field_mushroom", "wild_leek") for s in SPOTS[k]]
ALL = [s for v in SPOTS.values() for s in v]
WET = SPOTS["lake_reeds"] + SPOTS["duck_nest"]
home.SWAY.update({"wild_leek": 0.07, "wild": 0.03})


def in_lake(x, y):
    a, b, rx, ry = MIDDLE
    dx, dy = (x - a) / rx, (y - b) / ry
    turn = math.atan2(dy, dx)
    # Bays and points, wide enough to read from above.
    edge = 1 + 0.055 * math.sin(3 * turn + 0.6) + 0.05 * math.sin(5 * turn + 2.1) + 0.03 * math.sin(8 * turn)
    if math.hypot(dx, dy) < edge:
        return True
    return math.hypot((x - 18.0) / 4.4, (y - 23.4) / 3.7) < 1  # the reed bay


def worn(x, y):
    return min(home.to_path(x, y, p) for p in WORN)


def ground():
    rng = random.Random(1207)
    g = [["."] * W for _ in range(H)]
    clear = lambda x, y: any(inside(x, y, r) for r in (SMOKER, SHRINE)) or worn(x + 0.5, y + 0.5) < 1.0
    water = lambda x, y: in_lake(x + 0.5, y + 0.5) or RIVER <= x < RIVER + 3 and y < 16
    for y in range(H):
        for x in range(W):
            if water(x, y):
                g[y][x] = "~"
                continue
            near = any(water(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1))
            rim = min(y, x, W - 1 - x)
            deep = rim - 3.6 * noise(x, y, 4.5, 23) + 0.5
            # Nothing tall stands along the south, where it would hide the party from the camera.
            if y < 27 and not near and not clear(x, y) and rng.random() < (0.95 if rim == 0 else 0.8 if deep < 0 else 0.15 if deep < 1 else 0):
                g[y][x] = "#"
            elif worn(x + 0.5, y + 0.5) < (0.9 if worn(x + 0.5, y + 0.5) < -0.6 else 1.1 * noise(x, y, 2.3, 8) - 0.45):
                g[y][x] = ","
            elif near:
                g[y][x] = "%"
            elif noise(x, y, 4.0, 77) > 0.63 and rng.random() < 0.55 and not inside(x, y, SMOKER) and not inside(x, y, SHRINE):
                g[y][x] = "*"
    for x0, y0, w, h in (DOCK, FORD):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                g[y][x] = "="
    for y in range(WEST - 1, WEST + 2):
        for x in range(0, 10):
            g[y][x] = ","
    for x in range(NORTH - 1, NORTH + 2):
        for y in range(0, 8):
            g[y][x] = ","
    for x, y in ALL:
        ok = ".,%*~" if (x, y) in WET else ".,%*#"
        assert g[y][x] in ok, ("a spot is not on open ground", x, y, g[y][x])
        if g[y][x] in "*#":
            g[y][x] = "."
    g[WEST][0], g[0][NORTH] = "A", "B"
    head = ["screen: f2_lake", "biome: forest", "seed: 73005", "start: A", "yaw: 0", "floor: 4", "exit: A -> f1_farm:B", "exit: B -> r1_riverside:C"]
    with open(os.path.join(home.ROOT, "assets", "world", "screens", "f2_lake.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(head) + "\n\n" + "\n".join("".join(r) for r in g) + "\n")
    return g


def by_spot(x, z, near=0.8):
    return any(math.hypot(x - a - 0.5, z - b - 0.5) < near for a, b in ALL)


class Shore(home.Yard):
    """The spots stay free of everything else that grows."""

    def bed(self, kinds, x, z, n, rx, rz, size=(0.8, 1.15), avoid=",~=:", only=None, y=0.0, off=None):
        super().bed(kinds, x, z, n, rx, rz, size, avoid, only, y, lambda px, pz: by_spot(px, pz) or bool(off and off(px, pz)))

    def wet(self, kinds, x, z, n, rx, rz, size=(0.8, 1.1)):
        """Plants that stand in the shallows, their feet under water."""
        for _ in range(n):
            px, pz = x + self.r.gauss(0, rx * 0.5), z + self.r.gauss(0, rz * 0.5)
            if self.at(px, pz) in "~%" and not by_spot(px, pz, 0.7):
                self.put(self.r.choice(kinds), px, pz, size=self.r.uniform(*size), y=-0.24 if self.at(px, pz) == "~" else -0.12)


def sand(m):
    m.into("Sand")
    m.put("lake_sand", 0, 0, 0)


def dock(m):
    m.into("Dock")
    m.put("lake_dock", DOCK[0], DOCK[1] + 1.5, 0)
    m.put("lake_boat", 19.2, 18.3, 0.1, y=-0.15)
    m.put("*ward/bucket", 19.9, 14.5, 0.6)
    m.solid("bucket", 19.9, 14.5, 0.22, 0, 0.5)
    m.put("*ward/rope_coil", 19.0, 16.5, 0.4)
    m.put("eel_trap", 15.6, 14.4, 0.1, 0.85)
    m.put("*ward/basket_a", 13.4, 13.6, 0.3)
    m.solid("basket", 13.4, 13.6, 0.3, 0, 0.5)


def footbridge(m):
    m.into("Footbridge")
    for z in (FORD[1] - 0.12, FORD[1] + FORD[3] + 0.12):
        m.put("wood_rail", 19.5, z, 0.0)
        m.solid("rail", 19.5, z, 4.2, 0.2, 1.2)
    for x, z in [(17.3, 6.3), (21.7, 6.3), (17.3, 9.8), (21.7, 9.8)]:
        m.bed(RUSH + TALL + LOW, x, z, 4, 0.7, 0.4, (0.6, 0.95), avoid=",~=")


def quiet_places(m):
    m.into("WillowBench")
    m.tree("willow", 25.0, 6.2, 0, 0.4, 1.0)
    m.solid("tree", 25.0, 6.2, 0.36, 0)
    m.put("bench", 26.6, 6.5, 0.12)
    m.solid("bench", 26.6, 6.5, 1.5, 0.5, 0.6)
    m.bed(["*flowers_mixed"] + LOW + IRIS, 25.6, 5.6, 8, 1.6, 0.4, (0.7, 1.05))

    m.into("SunkenFence")
    # An old pasture ran down here before the water rose.
    for x, z, k, y, a in [(50.6, 11.6, "b", 0.0, 0.3), (48.9, 12.2, "a", -0.04, 0.35), (47.2, 12.9, "a", -0.3, 0.42), (45.6, 13.7, "b", -0.42, 0.5), (44.0, 14.6, "a", -0.62, 0.48), (42.5, 15.4, "b", -0.62, 0.5)]:
        if worn(x, z) > 0.5 or z > 12.5:
            m.put("fence_" + k, x, z, -a, y=y, tilt=(0.03 * (1 if k == "a" else -1), 0.0))
    m.solid("fence", 47.2, 12.9, 1.8, 0.25, 0.9, -0.42)

    m.into("CairnPoint")
    m.put("cairn", 34.6, 27.75, 0.4, 0.85)
    m.solid("cairn", 34.6, 27.75, 0.55, 0, 0.9)
    m.put("shells", 33.3, 27.8, 0.6)
    m.put("shells", 36.2, 27.6, 2.6, 0.8)
    m.put("driftwood", 36.9, 28.0, 0.3, 0.8, y=-0.05)
    m.bed(["*pebble", "*rock"], 34.8, 27.7, 10, 2.4, 0.5, (0.8, 1.6), avoid="~")


def water(m):
    m.into("ReedBay")
    for x, z, n in [(14.6, 21.6, 10), (15.2, 24.6, 13), (16.4, 26.3, 13), (18.6, 26.7, 9), (14.8, 26.0, 7)]:
        m.wet(RUSH + ["reed_b"], x, z, n, 1.6, 0.9)
    m.wet(IRIS, 15.0, 22.8, 5, 1.0, 0.8, (0.7, 1.0))
    m.into("Reeds")
    for x, z, n in [(44.8, 10.6, 9), (47.4, 20.8, 9), (46.6, 24.2, 8), (28.6, 10.0, 8), (22.4, 11.2, 7), (17.6, 11.0, 6), (40.6, 26.8, 6), (25.4, 27.4, 6)]:
        m.wet(RUSH + REED[:2], x, z, n, 1.6, 0.8)
    # The stubble under the reeds to cut stays when they are gone.
    for x, z in SPOTS["lake_reeds"]:
        m.put("rush_b", x + 0.5, z + 0.5, size=(0.9, 0.45, 0.9), y=-0.1)
    m.into("Water")
    for x, z, k in [(16.6, 22.4, "a"), (18.0, 24.4, "c"), (17.0, 24.9, "b"), (19.8, 24.8, "a"), (19.4, 22.6, "b"), (44.4, 21.8, "c"), (43.0, 23.2, "a"), (45.0, 19.6, "b"), (27.0, 11.6, "a"), (29.2, 11.4, "b"), (20.3, 4.4, "b"), (41.6, 11.9, "b")]:
        m.put("lily_" + k, x, z, y=-0.1)
    for x, z, k, q in [(23.4, 13.0, "b", 0.8), (24.2, 13.5, "a", 0.5), (39.4, 25.2, "a", 0.8), (38.2, 25.6, "b", 0.6), (31.6, 26.4, "b", 0.6), (18.8, 2.4, "b", 0.6), (20.6, 5.6, "a", 0.5), (45.8, 16.8, "b", 0.7)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.34)
    m.into("Banks")
    for x, z in [(17.4, 3.0), (21.6, 2.4), (17.5, 11.6), (21.7, 11.0), (24.4, 9.2), (35.0, 9.0), (43.6, 9.2), (48.6, 16.8), (48.2, 23.6), (37.4, 27.6), (29.4, 27.8), (21.4, 27.9), (12.8, 19.0), (12.8, 17.6)]:
        m.bed(["*rock", "*pebble", "*pebble"], x, z, 6, 1.2, 0.8, (0.8, 1.8), avoid="=~")
        m.bed(TALL + RUSH + LOW, x, z, 5, 1.4, 0.9, (0.6, 1.0))
    for x, z, k, q in [(23.2, 10.4, "a", 0.8), (42.2, 8.9, "b", 0.9), (49.0, 19.0, "a", 0.8), (44.4, 27.2, "b", 0.8), (27.6, 28.0, "a", 0.6), (12.7, 18.4, "b", 0.6)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.12)
        m.solid("boulder", x, z, 0.42 * q, 0, 0.7)
    m.put("driftwood", 31.0, 8.3, 0.2, 0.7, y=-0.05)
    m.put("driftwood", 48.4, 22.4, 1.2, 0.8, y=-0.08)
    m.put("shells", 24.6, 10.2, 1.0, 0.8)


def nests(m):
    """The nests stand all year. The gathering spot over one is its eggs."""
    m.into("DuckNests")
    for x, z in SPOTS["duck_nest"]:
        m.put("duck_nest", x + 0.5, z + 0.5, 0, y=-0.1)
        for a in (0.4, 1.5, 2.6, 3.6, 5.4):
            m.put(m.r.choice(RUSH), x + 0.5 + 0.62 * math.cos(a), z + 0.5 - 0.5 * abs(math.sin(a)), size=m.r.uniform(0.75, 1.0), y=-0.16)


def growth(m):
    m.into("Trees")
    for kind, x, z, v, q in [("canopy", 5.0, 5.0, 0, 1.0), ("birch", 11.6, 4.4, 0, 1.0), ("birch", 12.6, 3.7, 1, 0.9), ("willow", 8.0, 16.4, 0, 0.85), ("canopy", 44.6, 3.4, 1, 0.95), ("birch", 28.0, 3.0, 1, 0.95), ("thorn", 51.4, 13.2, 0, 0.85),
                             ("conifer", 2.0, 15.6, 0, 0.9), ("birch", 51.0, 22.0, 0, 1.0), ("thorn", 45.8, 28.6, 1, 0.75), ("oak_dead", 4.6, 27.0, 0, 0.6)]:
        m.tree(kind, x, z, v, m.r.uniform(0, 6), q)
        m.solid("tree", x, z, 0.32, 0)
        m.bed(TALL + LOW, x, z + 0.2, 5, 0.8, 0.6, (0.6, 1.0))
    m.into("BerryBushes")
    for x, z in SPOTS["lake_berries"]:
        m.put("wild_berries_bare", x + 0.5, z + 0.5, size=0.9)
        m.solid("bush", x + 0.5, z + 0.5, 0.42, 0, 0.7)
    m.into("Meadow")
    plot = lambda px, pz: inside(px, pz, SMOKER) or inside(px, pz, SHRINE)
    for _ in range(78):
        x, z = m.r.uniform(1, W - 1), m.r.uniform(1, H - 2)
        if m.at(x, z) not in ".*":
            continue
        kinds = m.r.choice([TALL, TALL + LOW, MEADOW + LOW, MEADOW, MEADOW + ["*flowers_mixed"], FERN[:2] + LOW, TALL + ["*fireweed"]])
        # The two plots stay open ground with short grass.
        m.bed(LOW if plot(x, z) else kinds, x, z, 3 if plot(x, z) else 7, 1.2, 0.8, (0.6, 0.85) if plot(x, z) else (0.7, 1.1), off=None if plot(x, z) else plot)
    for y in range(1, H - 3):
        for x in range(1, W - 1):
            if m.g[y][x] not in ".*" or by_spot(x + 0.5, y + 0.5, 1.0) or plot(x, y) or worn(x + 0.5, y + 0.5) < 0.6:
                continue
            if sum(m.at(x + dx, y + dy) == "#" for dx in (-1, 0, 1) for dy in (-1, 0, 1)) >= 2 and m.r.random() < 0.3:
                m.put(m.r.choice(["*bush", "*bush_low", "fern_a", "fern_c", "bramble_a", "*grass_tall_a", "sapling_a", "*rock"]), x + m.r.uniform(0.2, 0.8), y + m.r.uniform(0.2, 0.8), size=m.r.uniform(0.75, 1.1))
    m.into("SouthHedge")
    x = 0.6
    while x < W - 0.4:
        for z, kinds, q in [(H - 1.4, ["*bush_low", "fern_a", "bramble_a", "*bush_low"], (0.8, 1.0)), (H - 0.6, ["*bush", "*bush_low", "nettle_b"], (0.85, 1.1))]:
            m.put(m.r.choice(kinds), x + m.r.uniform(-0.25, 0.25), z + m.r.uniform(-0.2, 0.2), size=m.r.uniform(*q))
        x += 0.95
    m.solid("hedge", W / 2, H - 0.8, W, 0.8, 1.0)
    m.into("Road")
    for x in (3.4, 8.0):
        m.put("road_grass_" + m.r.choice("ab"), x, WEST + 0.5, 0.05, 0.8)
    m.put("road_grass_a", NORTH + 0.5, 3.4, ACROSS, 0.8)


def life(m):
    m.into("Animals")
    drake = m.animal("duck", 24.0, 20.4, 1, [(20, -8), (50, 40)])
    m.animal("duck_hen", 23.0, 21.4, -1, [(19, -8), (49, 40)], frame=9, follows=drake)
    drake = m.animal("duck", 36.4, 12.6, -1, [(30, -8), (62, 8)], frame=20)
    m.animal("duck_hen", 37.6, 13.4, 1, [(31, -8), (62, 9)], frame=4, follows=drake)
    m.animal("heron", 29.8, 26.2, 1, [(14, 42), (62, 30)])
    m.animal("frog", 16.8, 27.2, 1, [(17.4, 25.6), (18.2, 25.2)])
    a = m.animal("rabbit", 7.4, 21.6, 1, [(1.0, 24.0), (1.0, 18.0)])
    m.animal("rabbit", 8.2, 22.6, -1, [(1.0, 25.0), (1.0, 19.0)], frame=7, follows=a)
    for kind, x, z in [("dragonflies", 17.0, 23.4), ("dragonflies", 45.2, 21.4), ("dragonflies", 28.4, 10.6), ("butterflies", 34.6, 4.0), ("butterflies", 7.0, 22.4), ("butterflies", 50.6, 19.6), ("bees", 25.4, 5.0)]:
        m.scene(f"res://scenes/world/wildlife/{kind}.tscn", kind, x, z)
    m.into("Air")
    m.scene("res://scenes/homestead/drifting_leaves.tscn", "drifting_leaves", 27, 14, 5.0)


def spots():
    """What there is to gather, for homestead.tscn. A spot's name is its id in the save, so its square is in it."""
    o = ["[gd_scene format=3]\n",
         "; What can be gathered at the lake. Written by tools/world/homestead/draw_lake.py; change that and run it again.\n",
         '[ext_resource type="Script" path="res://scripts/homestead/HomesteadMap.cs" id="map"]',
         '[ext_resource type="Script" path="res://scripts/gathering/GatherSpots.cs" id="spots"]',
         '[ext_resource type="PackedScene" path="res://scenes/gathering/gather_spot.tscn" id="spot"]\n',
         '[node name="Lake" type="Node3D" node_paths=PackedStringArray("Spots")]\nscript = ExtResource("map")\nScreen = "f2_lake"\nSpots = NodePath("Spots")\n',
         '[node name="Spots" type="Node3D" parent="."]\nscript = ExtResource("spots")\nMap = "f2_lake"\n']
    for kind, places in SPOTS.items():
        y = {"lake_reeds": -0.12, "duck_nest": -0.1}.get(kind, 0)
        o += [f'[node name="{kind}_{x}_{z}" parent="Spots" instance=ExtResource("spot")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + 0.5}, {y}, {z + 0.5})\nKind = "{kind}"\n' for x, z in places]
    with open(os.path.join(home.ROOT, "scenes", "homestead", "f2_map.tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(o))


def reach(g, solids):
    """Where the party can walk from the farm's road, on a grid of 0.25 m with 0.3 m of body."""
    n, body = 4, 0.3

    def shut(i, j):
        x, z = (i + 0.5) / n, (j + 0.5) / n
        if not (0 <= x < W and 0 <= z < H) or g[int(z)][int(x)] in "#~":
            return True
        return any(a - body < x < c + body and b - body < z < d + body for a, b, c, d in solids)
    start = (6, WEST * n + 2)
    seen, todo = {start}, [start]
    while todo:
        i, j = todo.pop()
        for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if (a, b) not in seen and not shut(a, b):
                seen.add((a, b))
                todo.append((a, b))
    near = lambda x, y, far=1.2: any(math.hypot((i + 0.5) / n - x - 0.5, (j + 0.5) / n - y - 0.5) < far for i, j in seen)
    print("out of reach", [s for s in ALL if not near(*s)], "smoker", near(35, 4), "shrine", near(6, 22), "wood", near(15, 1), "bench", near(26, 7), "fence", near(48, 13), "cairn", near(34, 28), "dock end", near(20, 15))
    return {(i // n, j // n) for i, j in seen}


def casts(g, stood):
    """The squares a line could reach: c from the shore and the footbridge, D from the dock as well. For the fishing to come."""
    o = [list(r) for r in g]
    for y in range(H):
        for x in range(W):
            if g[y][x] != "~":
                o[y][x] = "=" if g[y][x] == "=" else "o" if (x, y) in stood else " "
                continue
            from_dock = shore = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                for far in range(1, 5):
                    a, b = x + dx * far, y + dy * far
                    if not (0 <= a < W and 0 <= b < H):
                        break
                    if (a, b) in stood:
                        from_dock |= inside(a, b, DOCK) and g[b][a] == "="
                        shore |= not (inside(a, b, DOCK) and g[b][a] == "=")
                    if g[b][a] != "~":
                        break
            o[y][x] = "D" if from_dock else "c" if shore else "~"
    return "\n".join("".join(r) for r in o)


def main():
    g = ground()
    print("\n".join("".join(r) for r in g))
    m = Shore(g, 43)
    for part in (sand, dock, footbridge, quiet_places, water, nests, growth, life):
        part(m)
    m.write("f2_day_one", "LakeDayOne", "The lake on day one. Written by tools/world/homestead/draw_lake.py", "f2_sounds")
    spots()
    stood = reach(g, m.solids)
    cast = casts(g, stood)
    if os.path.isdir("G:/ug_riverside"):
        with open("G:/ug_riverside/lake_casts.txt", "w", encoding="utf-8", newline="\n") as f:
            f.write(cast + "\n")


if __name__ == "__main__":
    main()
