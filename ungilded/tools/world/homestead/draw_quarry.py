"""Writes the old quarry: the text picture assets/world/screens/q1_quarry.txt, what stands on it (scenes/homestead/q1_day_one.tscn),
and the rocks and clay to gather (scenes/homestead/q1_map.tscn). Run it, then paint the picture:
  python tools/world/homestead/draw_quarry.py
  tools/world/screens.ps1 paint q1_quarry
1 square is 1 m, x from the west, y (world z) from the north."""
import math
import os
import random

import draw_homestead as home
from draw_homestead import ACROSS, FERN, LOW, MEADOW, NETTLE, RUSH, TALL, inside, noise

W, H = 42, 30
ROAD = 30  # the middle column of the road
FACE = 5  # the foot of the rock face
SMITHY = (29, 8, 8, 6)
KILN = (18, 21, 9, 6)
CART = (33, 21, 8, 6)
CLAY = (3, 21, 9, 7)
POOL = (6.7, 26.7, 2.7, 1.5)
# Where feet and sledges wore the ground bare: half the width, then the points of the path.
WORN = [(1.5, (30.5, 30), (30.5, 16.5)), (2.4, (32.5, 13.5), (31, 16)), (1.1, (30, 18.5), (24, 15.2), (15, 14.4), (8, 13)), (0.9, (22, 15.5), (15.5, 20), (11, 23.6))]

# What the player gathers, by square.
SPOTS = {
    "quarry_rock": [(5, 8), (7, 7), (6, 10), (9, 9), (11, 12), (12, 7), (14, 10), (15, 12), (17, 8), (19, 7), (19, 11), (22, 9), (23, 12), (24, 7)],
    "clay": [(3, 24), (5, 23), (8, 23), (10, 25), (11, 22), (9, 27)],
}
ALL = [s for v in SPOTS.values() for s in v]


def in_pool(x, y, grow=1.0):
    a, b, rx, ry = POOL
    return math.hypot((x - a) / (rx * grow), (y - b) / (ry * grow)) < 1


def worn(x, y):
    return min(home.to_path(x, y, p) for p in WORN)


def in_pit(x, y):
    """The stone floor: wide under the face, running out into grass to the south."""
    return y < 13 + 6.5 * noise(x, 3, 6, 31) - 0.012 * (x - 19) ** 2


def ground():
    rng = random.Random(811)
    g = [["."] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            cx, cy = x + 0.5, y + 0.5
            rim = min(H - 1 - y, x, W - 1 - x)
            deep = rim - 3.2 * noise(x, y, 4.5, 23) + 0.4
            clear = any(inside(x, y, r) for r in (CLAY, KILN, CART)) or worn(cx, cy) < 1.2
            # Nothing tall stands along the south, where it would hide the party from the camera.
            if 13 <= y < 26 and not clear and rng.random() < (0.95 if rim == 0 else 0.8 if deep < 0 else 0.15 if deep < 1 else 0):
                g[y][x] = "#"
            elif worn(cx, cy) < 0.9 * noise(x, y, 2.3, 8) - 0.35:
                g[y][x] = ","
            elif y < FACE:
                g[y][x] = "%"
            elif in_pit(cx, cy):
                g[y][x] = "." if noise(x, y, 2.6, 71) > 0.64 else "%"
            elif noise(x, y, 4.0, 77) > 0.66 and rng.random() < 0.5:
                g[y][x] = "*"
            if in_pool(cx, cy):
                g[y][x] = "~"
            elif inside(x, y, CLAY) and g[y][x] in ".*" and (in_pool(cx, cy, 1.7) or y < 25) and rng.random() < 0.85:
                g[y][x] = ","
    for y in range(H - 13, H):
        for x in (ROAD - 1, ROAD, ROAD + 1):
            g[y][x] = ","
    for x, y in ALL:
        assert g[y][x] in ".,%*", ("a spot is not on open ground", x, y, g[y][x])
        if g[y][x] == "*":
            g[y][x] = "."
    # Trees close both ends of the pit; an open edge would draw a road there.
    for y in range(14):
        g[y][0] = g[y][W - 1] = "#"
    g[H - 1][ROAD] = "A"
    head = ["screen: q1_quarry", "biome: forest", "seed: 73004", "start: A", "yaw: 0", "floor: 3", "exit: A -> r1_riverside:B"]
    with open(os.path.join(home.ROOT, "assets", "world", "screens", "q1_quarry.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(head) + "\n\n" + "\n".join("".join(r) for r in g) + "\n")
    return g


def by_spot(x, z, near=0.8):
    return any(math.hypot(x - a - 0.5, z - b - 0.5) < near for a, b in ALL)


class Pit(home.Yard):
    """The spots stay free of everything else that grows."""

    def bed(self, kinds, x, z, n, rx, rz, size=(0.8, 1.15), avoid=",~=:", only=None, y=0.0, off=None):
        super().bed(kinds, x, z, n, rx, rz, size, avoid, only, y, lambda px, pz: by_spot(px, pz) or bool(off and off(px, pz)))


def rock_face(m):
    m.into("RockFace")
    for k, x, z, a in [("a", 3.2, 5.2, 0.05), ("c", 9.3, 4.6, 0.0), ("b", 14.9, 5.1, -0.05), ("a", 21.5, 4.7, 0.04), ("c", 27.6, 5.0, -0.03), ("b", 33.2, 4.8, 0.03), ("c", 38.8, 5.4, -0.12)]:
        m.put("quarry_face_" + k, x, z, a)
    m.solid("face", W / 2, 2.4, W + 4, 5.4, 3.0)
    # The pit turns forward at both ends.
    for x, z, a in [(1.5, 8.2, ACROSS), (1.1, 12.3, ACROSS + 0.06), (40.4, 8.6, -ACROSS), (40.8, 12.9, -ACROSS - 0.06)]:
        m.put("quarry_face_low", x, z, a)
    m.solid("side", 0.6, 10.2, 1.9, 11.0, 2.0)
    m.solid("side", 41.3, 10.4, 1.9, 11.0, 2.0)
    # Growth on the ledges.
    for x, z, y in [(5.0, 3.6, 2.2), (11.2, 3.5, 1.4), (17.2, 3.6, 2.2), (23.6, 3.2, 2.2), (30.6, 3.3, 1.4), (35.6, 3.3, 2.2), (2.6, 2.2, 4.2), (14.0, 2.4, 4.2), (20.4, 2.2, 4.2), (33.0, 2.0, 4.2)]:
        for _ in range(4):
            m.put(m.r.choice(FERN + LOW + ["*bush_low", "*grass_tall_a"]), x + m.r.uniform(-1.0, 1.0), z + m.r.uniform(-0.1, 0.15), size=m.r.uniform(0.6, 0.95), y=y - 0.1)
    for x, z, y, k in [(8.0, 4.72, 2.2, "a"), (19.0, 4.62, 2.2, "b"), (30.2, 4.55, 1.5, "b"), (25.6, 2.75, 4.2, "a"), (12.6, 2.7, 2.9, "b")]:
        m.put("ivy_" + k, x, z, 0, 1.2, y=y)
    for i in range(24):
        x = 0.8 + i * 1.78
        m.put(m.r.choice(["*bush", "*bush", "sapling_a", "*bush_low", "fern_c", "thicket" if i % 9 == 4 else "*bush"]), x, m.r.uniform(-0.6, 1.4), size=m.r.uniform(0.8, 1.15), y=6.05 if not 6.6 < x < 12.2 and not 24.9 < x < 30.6 and x < 36 else 5.4)
    # Trees and scrub on the shoulders at both ends.
    for side, x in ((1, 0.0), (-1, W)):
        for z in (6.4, 7.6, 9.0, 10.4, 11.8, 13.2, 14.4):
            m.put(m.r.choice(["*bush", "sapling_a", "*bush", "thicket"]), x - side * m.r.uniform(0.2, 1.6), z, size=m.r.uniform(0.9, 1.2), y=2.9)
    # What fell off it.
    for x, z, q in [(1.9, 6.4, 0.9), (10.4, 5.9, 0.8), (16.4, 6.0, 1.0), (26.2, 6.0, 1.1), (38.6, 6.6, 1.1), (39.2, 12.4, 0.8), (2.9, 13.6, 0.9)]:
        if not by_spot(x, z, 1.1):
            m.put("quarry_rubble", x, z, size=q)
            m.solid("rubble", x, z, 0.7 * q, 0, 0.6)
    m.bed(["*rock", "*pebble"], 20, 5.8, 46, 34, 0.7, (0.8, 2.0), avoid="~")


def works(m):
    """What the quarrymen left."""
    m.into("QuarryWorks")
    m.put("quarry_frame", 27.0, 9.4, 0.25)
    m.solid("frame", 27.0, 9.4, 1.9, 1.5, 1.2, 0.25)
    m.put("*ward/rope_coil", 26.0, 10.7, 0.4)
    m.put("quarry_ladder", 20.8, 5.35, 0.08)
    m.put("quarry_props", 13.4, 5.6, 0.1)
    m.solid("props", 13.2, 5.7, 1.2, 0.5, 1.0)
    m.put("quarry_props", 37.4, 6.2, -0.3)
    m.solid("props", 37.3, 6.2, 1.4, 0.6, 1.0)
    m.put("quarry_blocks", 26.4, 16.6, 0.12)
    m.solid("blocks", 26.5, 16.6, 2.6, 0.9, 0.9, 0.12)
    m.put("quarry_block", 24.0, 17.7, 0.7)
    m.solid("block", 24.0, 17.7, 1.0, 0.7, 0.6, 0.7)
    m.put("quarry_block", 35.6, 17.0, -0.35)
    m.solid("block", 35.6, 17.0, 1.0, 0.7, 0.6, -0.35)
    m.put("quarry_block", 28.2, 23.6, 1.3, y=-0.12, tilt=(0.0, 0.12))
    m.solid("block", 28.2, 23.6, 1.0, 0.7, 0.5, 1.3)
    m.put("*rooms/sled", 21.4, 14.0, 0.5)
    m.solid("sled", 21.4, 14.0, 1.4, 0.8, 0.5, 0.5)
    for x, z in [(28.6, 10.8), (24.9, 17.2), (34.6, 16.6)]:
        m.put("*rooms/chips", x, z)


def floor(m):
    m.into("PitFloor")
    # Worn stone under the whole pit, each sheet a little higher than the last so none share a height.
    n = 0
    for z in (7.4, 10.2, 12.8):
        x = 4.6 + (z % 1.7)
        while x < 38.5:
            px, pz = x + m.r.uniform(-0.6, 0.6), z + m.r.uniform(-0.5, 0.5)
            if in_pit(px, pz + 1.2) and not (SMITHY[0] < px < SMITHY[0] + SMITHY[2] and SMITHY[1] + 1 < pz):
                m.put("quarry_ground_" + ("a" if n % 3 else "b"), px, pz, m.r.uniform(0, 6), m.r.uniform(0.85, 1.05), y=0.001 * n)
                n += 1
            x += 4.1
    for k, x, z, q in [("c", 10.0, 10.6, 1.0), ("a", 5.0, 12.4, 1.0), ("a", 17.2, 9.6, 0.9), ("c", 21.4, 11.6, 0.9), ("b", 15.6, 14.0, 1.0), ("b", 26.0, 13.4, 1.0), ("a", 36.6, 14.8, 0.9), ("b", 8.6, 15.2, 1.1), ("b", 13.2, 8.8, 0.9), ("b", 38.4, 9.8, 1.0)]:
        m.put("quarry_slab_" + k, x, z, size=q, y=0.02)
    for k, x, z, q in [("a", 9.2, 13.6, 0.7), ("b", 16.6, 13.2, 0.9), ("b", 20.6, 9.2, 0.8), ("b", 25.2, 10.8, 1.0), ("b", 30.9, 20.4, 0.8)]:
        m.put("puddle_" + k, x, z, 0.3, q, y=0.035)
    for x, z in [(6, 12), (10, 8.2), (15, 9), (20.4, 13.0), (24.6, 9.6), (27.6, 13.2), (37.6, 12.0), (12.0, 13.6), (18.4, 15.8), (4.0, 7.0), (36.2, 8.0), (7.6, 16.0)]:
        m.bed(LOW + TALL[:2] + ["fern_b", "*pebble", "*rock"], x, z, 7, 1.6, 0.9, (0.55, 0.95), avoid=",~")
    for x, z, k, q in [(3.8, 15.8, "a", 0.8), (17.0, 17.4, "b", 0.7), (38.0, 16.4, "a", 0.9), (10.4, 17.8, "b", 0.8)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.08)
        m.solid("boulder", x, z, 0.42 * q, 0, 0.7)
        m.bed(LOW + MEADOW, x, z + 0.4, 4, 0.7, 0.4, (0.7, 1.0))


def old_forge(m):
    """Where the smithy goes: level ground, a hearth and the corner of a hut. The building clears both groups."""
    home.PLOTS["smithy"] = SMITHY
    home.footings(m, "smithy", 57)
    m.into("OldForge")
    x, z, w, d = SMITHY
    m.put("hearth", x + 2.0, z + 0.7, 0)
    m.solid("hearth", x + 2.0, z + 0.7, 1.5, 0.8, 1.6)
    m.wall("farm_low_2", x + 5.4, z + 0.5)
    m.wall("farm_low_1", x + w - 0.5, z + 1.4, ACROSS)
    m.put("*outer_rubble", x + 3.7, z + 0.9, 0.6, 0.7)
    m.put("beams", x + 5.6, z + 2.4, 0.3, 0.55)
    m.bed(NETTLE[:1] + LOW, x + 5.4, z + 1.3, 7, 2.0, 0.5, (0.5, 0.8), avoid="~")
    m.bed(LOW, x + 3.4, z + 3.6, 7, 3.0, 1.0, (0.5, 0.8), avoid=",~")
    # He is here once the smithy is built.
    m.into("Smith")
    m.ext["res://assets/sprites/heroes/arkus/sprite.tres"] = ("Resource", "arkus_art")
    m.scene("res://scenes/world/ward_person.tscn", "arkus", x + 1.1, z + 6.9, PersonId='"homestead_arkus"', Definition='ExtResource("arkus_art")', StartFrame=3, Facing="Vector2(1, 0.3)")


def clay(m):
    m.into("ClayGround")
    for k, x, z, q in [("a", 6.2, 24.0, 1.1), ("a", 9.6, 24.6, 0.9), ("b", 3.8, 25.4, 1.2), ("b", 11.2, 22.8, 1.0), ("b", 9.4, 27.4, 1.0)]:
        m.put("clay_ground_" + k, x, z, 0.2 if k == "a" else 1.2, q)
    m.into("ClayBank")
    m.put("clay_bank", 6.6, 21.6, 0.0)
    m.solid("bank", 6.6, 20.9, 5.0, 2.0, 1.2)
    m.put("thicket", 1.6, 24.2, size=0.9)
    m.put("*bush", 1.5, 26.0)
    m.put("*boulder_b", 2.2, 22.9, size=0.7, y=-0.1)
    m.solid("bank", 1.5, 24.6, 1.6, 4.0, 1.2)
    m.put("*ward/bucket", 9.6, 22.3, 0.5)
    m.put("*boulder_a", 5.0, 27.9, size=0.6, y=-0.12)
    m.put("*boulder_b", 8.6, 26.0, size=0.45, y=-0.12)
    m.put("lily_a", 6.4, 26.6, y=0.01)
    for x, z, n in [(4.3, 27.4, 6), (8.9, 28.0, 5), (6.6, 28.3, 6), (4.2, 26.0, 4)]:
        m.bed(RUSH + RUSH + TALL, x, z, n, 1.1, 0.5, (0.7, 1.05), avoid="", y=-0.06)


def growth(m):
    m.into("Trees")
    for kind, x, z, v, q in [("birch", 14.2, 19.6, 0, 1.0), ("birch", 15.4, 19.0, 1, 0.85), ("birch", 38.8, 18.6, 1, 0.95), ("canopy", 3.0, 18.4, 0, 1.0), ("conifer", 39.6, 20.2, 0, 0.95), ("thorn", 27.6, 20.2, 0, 0.8), ("oak_dead", 36.4, 19.6, 0, 0.6), ("thorn", 13.0, 27.4, 1, 0.75)]:
        m.tree(kind, x, z, v, m.r.uniform(0, 6), q)
        m.solid("tree", x, z, 0.32, 0)
        m.bed(TALL + LOW, x, z + 0.2, 5, 0.8, 0.6, (0.6, 1.0))
    m.into("Meadow")
    plot = lambda px, pz: inside(px, pz, KILN) or inside(px, pz, CART)
    for _ in range(46):
        x, z = m.r.uniform(1, W - 1), m.r.uniform(15, H - 2)
        if m.at(x, z) not in ".*" or inside(x, z, CLAY, 0.5):
            continue
        kinds = m.r.choice([TALL, TALL + LOW, MEADOW + LOW, MEADOW, MEADOW + ["*flowers_mixed"], FERN[:2] + LOW, TALL + ["*fireweed"]])
        # The two plots stay open ground with short grass.
        m.bed(LOW if plot(x, z) else kinds, x, z, 3 if plot(x, z) else 7, 1.2, 0.8, (0.6, 0.85) if plot(x, z) else (0.7, 1.1), off=None if plot(x, z) else plot)
    for y in range(14, H - 3):
        for x in range(1, W - 1):
            if m.g[y][x] not in ".*" or by_spot(x + 0.5, y + 0.5, 1.0) or plot(x, y) or inside(x, y, CLAY):
                continue
            if sum(m.at(x + dx, y + dy) == "#" for dx in (-1, 0, 1) for dy in (-1, 0, 1)) >= 2 and m.r.random() < 0.3:
                m.put(m.r.choice(["*bush", "*bush_low", "fern_a", "fern_c", "bramble_a", "*grass_tall_a", "sapling_a", "*rock"]), x + m.r.uniform(0.2, 0.8), y + m.r.uniform(0.2, 0.8), size=m.r.uniform(0.75, 1.1))
    m.into("SouthHedge")
    x = 0.6
    while x < W - 0.4:
        for z, kinds, q in [(H - 1.5, ["*bush_low", "fern_a", "bramble_a", "*bush_low"], (0.8, 1.05)), (H - 0.6, ["*bush", "*bush_low", "nettle_b"], (0.85, 1.1))]:
            if not 28.4 < x < 32.6 and m.at(x, z) != "~":
                m.put(m.r.choice(kinds), x + m.r.uniform(-0.25, 0.25), z + m.r.uniform(-0.2, 0.2), size=m.r.uniform(*q))
        x += 0.95
    for a, b in [(0, 27.9), (33.1, W)]:
        m.solid("hedge", (a + b) / 2, H - 0.8, b - a, 0.8, 1.0)


def road(m):
    m.into("Road")
    for z in (19.6, 23.4, 27.2):
        m.put("road_grass_" + m.r.choice("ab"), ROAD + 0.5, z, ACROSS, 0.8)


def life(m):
    m.into("Animals")
    a = m.animal("crow", 24.6, 18.0, 1, [(30, -10), (46, 8)], frame=5)
    m.animal("crow", 26.0, 18.3, -1, [(31, -10), (47, 9)], frame=14, follows=a)
    m.animal("rabbit", 20.6, 24.6, 1, [(16.0, 31.5), (22.0, 31.5)])
    m.animal("frog", 4.9, 25.1, 1, [(6.4, 26.2), (7.2, 27.0)])
    for kind, x, z in [("butterflies", 22.0, 23.0), ("butterflies", 36.0, 23.6), ("bees", 16.4, 20.6), ("dragonflies", 6.8, 26.6)]:
        m.scene(f"res://scenes/world/wildlife/{kind}.tscn", kind, x, z)
    m.into("Air")
    m.scene("res://scenes/homestead/drifting_leaves.tscn", "drifting_leaves", 21, 17, 5.0)


def spots():
    """The rocks and the clay as gathering spots, for homestead.tscn. A spot's name is its id in the save, so its square is in it."""
    o = ["[gd_scene format=3]\n",
         "; What can be gathered in the quarry. Written by tools/world/homestead/draw_quarry.py; change that and run it again.\n",
         '[ext_resource type="Script" path="res://scripts/homestead/HomesteadMap.cs" id="map"]',
         '[ext_resource type="Script" path="res://scripts/gathering/GatherSpots.cs" id="spots"]',
         '[ext_resource type="PackedScene" path="res://scenes/gathering/gather_spot.tscn" id="spot"]\n',
         '[node name="Quarry" type="Node3D" node_paths=PackedStringArray("Spots")]\nscript = ExtResource("map")\nScreen = "q1_quarry"\nSpots = NodePath("Spots")\n',
         '[node name="Spots" type="Node3D" parent="."]\nscript = ExtResource("spots")\nMap = "q1_quarry"\n']
    for kind, places in SPOTS.items():
        o += [f'[node name="{kind}_{x}_{z}" parent="Spots" instance=ExtResource("spot")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + 0.5}, 0, {z + 0.5})\nKind = "{kind}"\n' for x, z in places]
    with open(os.path.join(home.ROOT, "scenes", "homestead", "q1_map.tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(o))


def reach(g, solids):
    """The spots and plots the party can't get to from the road, on a grid of 0.25 m with 0.3 m of body."""
    n, body = 4, 0.3

    def shut(i, j):
        x, z = (i + 0.5) / n, (j + 0.5) / n
        if not (0 <= x < W and 0 <= z < H) or g[int(z)][int(x)] in "#~":
            return True
        return any(a - body < x < c + body and b - body < z < d + body for a, b, c, d in solids)
    start = (ROAD * n + 2, (H - 2) * n)
    seen, todo = {start}, [start]
    while todo:
        i, j = todo.pop()
        for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if (a, b) not in seen and not shut(a, b):
                seen.add((a, b))
                todo.append((a, b))
    near = lambda x, y: any(math.hypot((i + 0.5) / n - x - 0.5, (j + 0.5) / n - y - 0.5) < 1.2 for i, j in seen)
    print("out of reach", [s for s in ALL if not near(*s)], "smithy", near(33, 12), "kiln", near(22, 24), "cart", near(36, 24), "off the map", [s for s in seen if s[1] < FACE * n - 2 or s[0] < 2 or s[0] > W * n - 3][:3])


def main():
    g = ground()
    print("\n".join("".join(r) for r in g))
    m = Pit(g, 41)
    for part in (rock_face, works, floor, old_forge, clay, road, growth, life):
        part(m)
    m.write("q1_day_one", "QuarryDayOne", "The old quarry on day one. Written by tools/world/homestead/draw_quarry.py", "q1_sounds")
    spots()
    reach(g, m.solids + [(x + 0.1, y + 0.1, x + 0.9, y + 0.9) for x, y in ALL])


if __name__ == "__main__":
    main()
