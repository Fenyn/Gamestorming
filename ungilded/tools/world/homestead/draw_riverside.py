"""Writes the riverside wood: the text picture assets/world/screens/r1_riverside.txt, what stands on it
(scenes/homestead/r1_day_one.tscn), and the trees and wild food to gather (scenes/homestead/r1_map.tscn). Run it, then paint the picture:
  python tools/world/homestead/draw_riverside.py
  tools/world/screens.ps1 paint r1_riverside
1 square is 1 m, x from the west, y (world z) from the north."""
import math
import os
import random

import draw_homestead as home
from draw_homestead import ACROSS, BRAMBLE, FERN, IRIS, LOW, MEADOW, NETTLE, REED, RUSH, TALL, inside, noise

W, H = 46, 34
ROAD = 16  # the middle row of the road
NORTH, SOUTH = 34, 23  # the middle columns of the two paths
STAND = (4, 3, 20, 10)  # where the trees to fell stand
MEADOW_AT = (3, 21, 17, 10)
SITE = (33, 20, 9, 6)
RUIN = (34, 20, 7, 5)
HERBS = (34, 27, 7, 3)
HUT = (37, 5, 8, 6)
WASHOUT = (41.4, 16.2, 1.9, 3.6)
CLEARINGS = [(8, 25, 3.4, 2.0), (15.4, 27.6, 3.0, 1.7), (14.6, 7.6, 2.2, 1.6), (41, 8, 3.0, 2.0), (30.8, 12.0, 1.6, 1.2)]

# What the player gathers, by square. Kinds and yields: G:/ug_riverside/SPOTS.md.
SPOTS = {
    "tree": [(5, 5), (8, 4), (6, 8), (10, 9), (13, 10), (9, 12), (12, 4), (15, 4), (18, 8), (20, 6), (18, 11), (22, 4), (22, 9), (15, 12)],
    "wild_berries": [(4, 22), (8, 22), (13, 23), (17, 22), (5, 28)],
    "field_mushroom": [(7, 29), (12, 29), (16, 6), (3, 25), (31, 30)],
    "wild_leek": [(20, 21), (25, 20), (19, 27), (25, 11), (30, 22)],
    "wild_herb": [(10, 26), (15, 26), (18, 30), (35, 28), (39, 28)],
}
# Heaps of fallen rock over the north path, in metres. Breaking a front one and the back one opens it.
ROCKFALL = [(33.9, 4.1), (35.1, 4.1), (34.5, 2.4)]
# Brambles over the south path, in metres. Cutting one opens it.
OVERGROWTH = [(21.9, 30.1), (23.1, 30.1), (24.3, 30.1), (25.5, 30.1)]
FOOD = [s for k, v in SPOTS.items() if k != "tree" for s in v]
ALL = [s for v in SPOTS.values() for s in v]
home.SWAY.update({"wild_leek": 0.07, "wild": 0.03})


def river_west(y):
    """The river's west tile: 26, with a bend of one tile away from the road and the edges."""
    if 12 <= y <= 19 or y <= 1 or y >= 32:
        return 26
    return 27 if 22 <= y <= 29 else 25 if 5 <= y <= 8 else 26


def in_washout(x, y, grow=1.0):
    a, b, rx, ry = WASHOUT
    return math.hypot((x - a - 0.5 * math.sin(y * 0.9)) / (rx * grow), (y - b) / (ry * grow)) < 1


def on_road(x, y):
    return abs(y - ROAD) <= 1 or abs(x - NORTH) <= 1 and y <= ROAD or abs(x - SOUTH) <= 1 and y >= ROAD


def ground():
    rng = random.Random(977)
    g = [["."] * W for _ in range(H)]
    keep = [STAND, MEADOW_AT, SITE, HERBS, HUT, (0, ROAD - 3, 40, 7), (SOUTH - 2, ROAD, 5, 18), (25, 0, 5, H), (NORTH - 1, 0, 3, ROAD)]
    kept = lambda x, y: any(inside(x, y, r) for r in keep)
    for y in range(H):
        for x in range(W):
            rim = min(y, H - 1 - y, x, W - 1 - x)
            deep = rim - 4.5 * noise(x, y, 5.0, 23) + 0.6
            thick = 0.95 if rim == 0 else 0.85 if deep < -1 else 0.55 if deep < 0 else 0.12 if deep < 1.2 else 0
            # Nothing tall stands along the south, where it would hide the party from the camera.
            if rng.random() < thick and not kept(x, y) and y < 30:
                g[y][x] = "#"
    # The wood closes in on the rockfall and on the washed-out road, so nobody walks round them.
    for y in range(0, 6):
        for x in (29, 30, 31, 32, 36, 37, 38):
            if x in (32, 36) and y in (0, 5) or x == 29 and y > 3:
                continue
            g[y][x] = "#"
    for y in (*range(11, 14), *range(19, 21)):
        for x in range(41 if y < 13 else 42, W):
            g[y][x] = "#"
    for cx, cy, r in [(1, 9, 1.5), (1, 20, 1.4), (30, 9, 1.0), (44, 27, 1.8), (2, 13, 1.0)]:
        for y in range(H):
            for x in range(W):
                if math.hypot(x - cx, y - cy) <= r and not kept(x, y):
                    g[y][x] = "#"
    for y in range(H):
        for x in range(W):
            if on_road(x, y) and not (y < 4 and x in (32, 36)):
                g[y][x] = ","
    # Grass grows in from the verges, and the wheels leave them here and there.
    for x in range(3, W - 3):
        if 24 <= x <= 30:
            continue
        for edge, out in [(ROAD - 1, ROAD - 2), (ROAD + 1, ROAD + 2)]:
            v = noise(x, edge * 5, 2.4, 53)
            if v > 0.70:
                g[edge][x] = "."
            elif v < 0.24 and g[out][x] == ".":
                g[out][x] = ","
    for y in range(20, 30):
        if noise(9, y, 2.0, 41) > 0.5:
            g[y][SOUTH - 1 if y % 3 else SOUTH + 1] = "."
    for y in range(6, 13):
        if noise(5, y, 2.0, 47) > 0.55:
            g[y][NORTH - 1 if y % 3 else NORTH + 1] = "."
    # A trodden way into the stand of trees, and one into the meadow.
    for y in range(3, 31):
        for x in range(3, 25):
            if g[y][x] in "." and min(home.to_path(x + 0.5, y + 0.5, p) for p in [(0.5, (17, 15), (15.6, 11), (14.6, 7.6)), (0.5, (12, 18), (11.6, 21), (9, 25))]) < 0.8 * noise(x, y, 2.0, 8) - 0.2:
                g[y][x] = ","
    # Flowers come in drifts, thick in the meadow.
    for y in range(H):
        for x in range(W):
            much = 0.50 if inside(x, y, MEADOW_AT) else 0.70
            if g[y][x] == "." and noise(x, y, 4.0, 77) > much and rng.random() < 0.6 and not inside(x, y, RUIN):
                g[y][x] = "*"
    for y in range(H):
        for x in range(river_west(y), river_west(y) + 3):
            g[y][x] = "=" if abs(y - ROAD) <= 1 else "~"
    for x, y in [(29, 6), (29, 7), (28, 6), (28, 7), (26, 23), (26, 24), (26, 25), (26, 26), (29, 14), (25, 13)]:
        if g[y][x] in ".*":
            g[y][x] = "%"
    for y in range(ROAD - 4, ROAD + 5):
        for x in range(37, W):
            if in_washout(x + 0.5, y + 0.5):
                g[y][x] = "~"
            elif in_washout(x + 0.5, y + 0.5, 1.4) and g[y][x] in ".*," and rng.random() < 0.4:
                g[y][x] = "%"
    for x, y in ALL:
        if g[y][x] in "#*%" or g[y][x] == "," and not on_road(x, y):
            g[y][x] = "."
        assert g[y][x] == ".", ("a spot is not on open ground", x, y, g[y][x])
    g[ROAD][0], g[0][NORTH], g[H - 1][SOUTH], g[ROAD][W - 1] = "ABCD"
    head = ["screen: r1_riverside", "biome: forest", "seed: 73003", "start: A", "yaw: 0", "floor: 2", "exit: A -> h1_homestead:C", "exit: B -> q1_quarry:A",
            "exit: C -> f2_lake:B", "exit: D -> far_country:A"]
    with open(os.path.join(home.ROOT, "assets", "world", "screens", "r1_riverside.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(head) + "\n\n" + "\n".join("".join(r) for r in g) + "\n")
    return g


# ---------------------------------------------------------------- what stands on it

def by_spot(x, z, near=0.75):
    return any(math.hypot(x - a - 0.5, z - b - 0.5) < near for a, b in ALL)


class Wood(home.Yard):
    """The spots stay free of everything else that grows."""

    def bed(self, kinds, x, z, n, rx, rz, size=(0.8, 1.15), avoid=",~=:", only=None, y=0.0, off=None):
        super().bed(kinds, x, z, n, rx, rz, size, avoid, only, y, lambda px, pz: by_spot(px, pz) or bool(off and off(px, pz)))


def bridge(m):
    m.into("Bridge")
    for z in (ROAD - 1.12, ROAD + 2.12):
        m.put("wood_rail", 27.5, z, 0.0, y=0.0)
        m.solid("rail", 27.5, z, 4.2, 0.2, 1.2)
    for x, z, a in [(25.2, 14.2, 0.1), (29.8, 14.2, -0.1), (25.2, 18.8, 3.2), (29.8, 18.8, 3.0)]:
        m.put("bridge_foot", x, z, a)
        m.solid("bridge_foot", x, z, 1.2, 0.5, 0.7, a)
        m.bed(RUSH + TALL, x, z + 0.4, 4, 0.7, 0.3, (0.6, 0.9), avoid=",~=")


def rockfall(m):
    """Loose stone round the rockfall on the north path. The rocks that shut it are the spots of ROCKFALL, which stay gone once broken."""
    m.into("NorthRockfall")
    m.bed(["*rock", "*pebble"], NORTH + 0.5, 5.6, 14, 2.6, 1.0, (0.9, 2.0), avoid="~")
    for x, z, k in [(32.6, 5.2, "a"), (36.5, 5.0, "b")]:
        m.put("*boulder_" + k, x, z, size=0.65, y=-0.08)
        m.solid("boulder", x, z, 0.28, 0, 0.6)


def washout(m):
    """The east road, torn away by water that came down off the hill. The far side is shut as well."""
    m.into("EastWashout")
    for x, z, k, q in [(39.5, 13.4, "a", 0.8), (43.6, 13.8, "b", 1.1), (39.8, 19.6, "b", 0.9), (43.7, 15.4, "a", 0.9), (43.2, 17.3, "b", 1.2), (43.5, 18.7, "a", 0.8), (41.8, 15.2, "a", 0.5), (41.0, 17.9, "b", 0.55)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.12)
        m.solid("boulder", x, z, 0.42 * q, 0, 0.8)
    # The road's last tile stays clear, because the party would arrive there.
    m.solid("washout", 43.35, 16.4, 0.7, 6.4, 1.0)
    m.put("driftwood", 40.4, 14.6, 0.7, 0.8, y=-0.05)
    m.put("driftwood", 42.6, 18.2, 2.3, 0.65, y=-0.08)
    m.put("*outer_road_marker", 39.3, 18.5, 0.6, 1.1, tilt=(0.1, 0.5))
    m.solid("marker", 39.3, 18.5, 0.35, 0, 0.8)
    m.put("fence_b", 39.2, 14.2, 1.2)
    m.solid("fence", 39.2, 14.2, 1.6, 0.25, 0.9, 1.2)
    m.bed(["*rock", "*pebble"], 39.4, 16.6, 18, 0.9, 3.0, (0.8, 1.9), avoid="~")
    m.bed(["*rock", "*pebble"], 43.4, 16.4, 12, 0.5, 3.0, (0.8, 1.9), avoid="~")
    m.bed(RUSH + TALL, 40.8, 12.6, 5, 1.0, 0.5, (0.7, 1.0), avoid="~")
    m.bed(RUSH + TALL, 40.8, 20.0, 6, 1.0, 0.4, (0.7, 1.0), avoid="~")


def overgrowth(m):
    """What grows beside the brambles on the south path. The brambles are the spots of OVERGROWTH, which stay gone once cut."""
    m.into("SouthOvergrowth")
    m.bed(NETTLE + TALL + FERN, 20.9, 29.6, 9, 0.4, 1.8, (0.7, 1.05), avoid="~")
    m.bed(TALL + FERN, 25.7, 29.4, 6, 0.3, 1.8, (0.7, 1.0), avoid="~")
    m.bed(NETTLE[:1] + LOW, 23.4, 28.4, 6, 2.0, 0.3, (0.6, 0.85), avoid="~")
    # A hedge from the brambles down to the one along the south, or the party would walk round them.
    for z, k in [(29.4, "*bush_low"), (30.1, "*bush"), (30.9, "*bush_low"), (31.6, "*bush")]:
        m.put(k, 20.5 + m.r.uniform(-0.1, 0.1), z, m.r.uniform(0, 6), 1.0)
    m.solid("hedge", 20.5, 31.0, 0.8, 3.6, 1.0)


def site(m):
    """Where the apothecary goes: the foundation and one low corner of the house that stood here."""
    home.PLOTS["apothecary_site"] = RUIN
    home.footings(m, "apothecary_site", 52)
    m.into("OldApothecary")
    x, z, w, d = RUIN
    m.wall("farm_low_3", x + 1.6, z + 0.5)
    m.wall("farm_low_2", x + 0.5, z + 1.9, ACROSS)
    m.wall("farm_low_1", x + 6.0, z + 0.5)
    m.put("ivy_b", x + 1.2, z + 1.0, 0, y=0.8)
    m.put("*outer_rubble", x + 4.0, z + 0.7, 0.6, 0.8)
    m.put("tile_heap", x + 2.2, z + 1.8, 0.4, 0.6)
    m.put("*ward/shelf_goods_a", x + 1.6, z + 1.15, 0.0, 1.0, y=0.02)
    m.put("*ward/pot_b", x + 2.6, z + 1.2, 0.3)
    m.put("*ward/jar_a", x + 1.0, z + 1.6, 0.8)
    m.put("beams", x + 4.8, z + 2.0, 0.4, 0.55)
    m.bed(FERN + LOW, x + 3.4, z + 2.8, 9, 2.6, 1.2, (0.5, 0.8), avoid="~")
    m.bed(NETTLE, x - 0.3, z + 2.4, 5, 0.3, 1.2, (0.7, 1.0))

    m.into("HerbPatch")
    hx, hz, hw, hd = HERBS
    for k in range(2):
        z0 = hz + 0.8 + 1.5 * k
        for i in range(3):
            m.put("yard_furrow_c", hx + 1.1 + 2.3 * i, z0, m.r.choice([0, math.pi]), 0.95)
        m.bed(["iris_b", "fern_b", "*flowers_mixed", "meadow_b", "*grass_low_a", "wild_herb"], hx + 3.4, z0, 11, 6.0, 0.3, (0.55, 0.9))
    for px, pz, a in [(hx + 1.0, hz - 0.2, 0.05), (hx + 5.4, hz - 0.15, -0.05), (hx + 0.0, hz + 1.7, ACROSS)]:
        m.put("field_wall_c", px, pz, a)
        m.solid("wall", px, pz, 1.0, 0.7, 0.5, a)
    m.bed(TALL + NETTLE[:1], hx + 3.4, hz + 3.2, 8, 5.0, 0.3, (0.6, 0.95))


def finds(m):
    m.into("Woodcutter")
    # Someone cut wood here once.
    m.put("yard_stump", 14.2, 7.0, size=0.8)
    m.solid("stump", 14.2, 7.0, 0.36, 0, 0.7)
    m.put("yard_chop", 13.2, 8.0, 0.5, 0.95)
    m.solid("block", 13.2, 8.0, 0.3, 0, 0.7)
    m.put("*ward/wood_stack", 15.6, 7.4, 0.25)
    m.solid("stack", 15.6, 7.4, 1.3, 0.6, 0.9, 0.25)
    m.put("*rooms/chips", 13.6, 8.6, 0.3)
    m.put("yard_stump", 11.4, 6.4, size=0.62)
    m.solid("stump", 11.4, 6.4, 0.3, 0, 0.6)
    m.put("yard_stump", 20.4, 9.6, size=0.7)
    m.solid("stump", 20.4, 9.6, 0.32, 0, 0.6)
    m.bed(["*mushroom"], 11.4, 6.8, 4, 0.5, 0.3)

    m.into("MeadowStone")
    m.put("*standing_stone", 11.6, 24.4, 0.3, 0.95, tilt=(0.06, -0.08))
    m.solid("stone", 11.6, 24.4, 0.4, 0, 1.6)
    m.put("stone_fallen", 13.6, 25.0, 0.7, 0.75)
    m.solid("fallen", 13.6, 25.0, 1.7, 0.7, 0.5, 0.7)
    m.bed(["*flowers_red", "*flowers_mixed"] + LOW, 11.6, 25.0, 8, 1.3, 0.4, (0.8, 1.15))

    m.into("Riverbank")
    m.put("eel_trap", 26.3, 24.6, 0.5, 0.9)
    m.put("bench", 30.8, 24.4, -ACROSS + 0.1)
    m.solid("bench", 30.8, 24.4, 1.4, 0.5, 0.6, -ACROSS + 0.1)
    m.put("cairn", 30.6, 20.6, 0.4, 0.7)
    m.solid("cairn", 30.6, 20.6, 0.5, 0, 0.8)
    m.put("*ward/cart_wheel", 9.4, 18.6, 0.5, 1.2, y=0.08, tilt=(1.25, 0))
    m.bed(TALL, 9.3, 18.3, 5, 0.9, 0.4, (0.7, 1.0))


def trees(m):
    m.into("ShadeTrees")
    for kind, x, z, v, q in [("willow", 30.6, 27.4, 0, 0.95), ("willow", 24.0, 8.0, 0, 0.8), ("canopy", 2.6, 18.9, 1, 0.95), ("birch", 36.9, 13.2, 0, 1.0), ("birch", 38.0, 12.4, 1, 0.95), ("canopy", 43.4, 22.4, 0, 1.05),
                             ("birch", 30.6, 13.4, 1, 0.9), ("thorn", 19.4, 19.6, 0, 0.9), ("thorn", 32.0, 18.9, 1, 0.8), ("oak_dead", 43.0, 28.6, 0, 0.75), ("conifer", 1.6, 24.4, 0, 0.9), ("conifer", 40.2, 3.6, 0, 0.9)]:
        m.tree(kind, x, z, v, m.r.uniform(0, 6), q)
        m.solid("tree", x, z, 0.32, 0)
        m.bed(TALL + LOW, x, z + 0.2, 5, 0.8, 0.6, (0.6, 1.0))
        m.put("leaf_drift", x + 0.4, z + 0.8, size=0.6)

    m.into("Fallen")
    # Boughs the wind took down, all of them low.
    for x, z, a, q in [(7.6, 6.2, 0.4, 0.55), (16.8, 9.8, 2.0, 0.6), (21.0, 12.4, 1.1, 0.5), (4.0, 10.4, 2.6, 0.5), (39.4, 5.4, 0.8, 0.5), (32.0, 28.8, 1.9, 0.55), (18.6, 24.0, 0.2, 0.5)]:
        if not by_spot(x, z, 0.9):
            m.put("driftwood", x, z, a, q, y=-0.03)
            m.bed(["*mushroom"] + FERN[:2], x, z + 0.4, 3, 0.7, 0.3, (0.5, 0.8))
    for x, z, k, q in [(8.6, 14.0, "a", 0.8), (3.4, 6.6, "b", 1.0), (17.0, 3.4, "a", 0.8), (19.6, 24.8, "b", 0.8), (6.4, 26.4, "a", 0.7), (32.2, 22.6, "a", 0.8), (42.8, 6.2, "b", 0.9), (33.0, 31.0, "b", 0.8)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.08)
        m.solid("boulder", x, z, 0.42 * q, 0, 0.8)
        m.bed(LOW + MEADOW, x, z + 0.4, 4, 0.7, 0.4, (0.7, 1.0))


def water(m):
    m.into("Water")
    for z, side, n in [(3, -1, 6), (6, 1, 9), (10, -1, 8), (12.6, 1, 5), (20.4, 1, 7), (22.4, -1, 9), (27, 1, 9), (28.6, -1, 5), (31, 1, 6)]:
        for _ in range(n):
            pz = min(H - 0.5, max(0.5, z + m.r.gauss(0, 0.9)))
            west = river_west(int(pz))
            px = (west if side < 0 else west + 3) + side * m.r.uniform(-0.45, 0.35)
            if abs(pz - ROAD - 0.5) > 2.4 and not by_spot(px, pz):
                m.put(m.r.choice(RUSH + REED[:2] + (IRIS if n > 7 else RUSH)), px, pz, size=m.r.uniform(0.75, 1.1), y=-0.12)
    for x, z, k in [(27.2, 8.2, "a"), (26.0, 6.4, "c"), (29.2, 25.6, "b"), (28.2, 27.8, "a")]:
        m.put("lily_" + k, x, z, y=0.01)
    for x, z, k, q in [(27.0, 11.0, "b", 0.7), (28.0, 11.5, "a", 0.5), (27.3, 20.6, "a", 0.55), (28.4, 21.4, "b", 0.7), (27.8, 30.6, "a", 0.6), (26.6, 2.6, "b", 0.6)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.14)
    for x, z in [(25.6, 4.0), (29.4, 7.0), (25.4, 12.4), (29.6, 13.0), (25.4, 19.8), (29.6, 22.0), (26.4, 24.6), (30.4, 29.4), (25.6, 31.4), (29.5, 10.2)]:
        m.bed(["*rock", "*pebble", "*rock"], x, z, 7, 0.6, 1.2, (0.9, 2.0), avoid="=")
        m.bed(TALL + RUSH, x, z, 4, 0.6, 1.2, (0.7, 1.0))
    for x, z, k, q in [(25.3, 9.6, "a", 0.8), (29.7, 8.8, "b", 0.7), (30.2, 26.0, "a", 0.8), (25.7, 22.0, "b", 0.6)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.1)
        m.solid("boulder", x, z, 0.4 * q + 0.05, 0, 0.7)


def road(m):
    m.into("Road")
    for x in (4.0, 10.4, 18.0, 32.0, 37.2):
        m.put("road_grass_" + m.r.choice("ab"), x, ROAD + 0.5, m.r.uniform(-0.1, 0.1), 0.9)
    for x, k in [(7, "a"), (14.4, "b"), (21.0, "a"), (34.8, "b")]:
        m.put("ruts_" + k, x, ROAD + 0.5, 0.0, y=0.015)
    for z in (8.4, 12.0):
        m.put("road_grass_" + m.r.choice("ab"), NORTH + 0.5, z, ACROSS, 0.7)
    for z in (21.4, 25.6):
        m.put("road_grass_" + m.r.choice("ab"), SOUTH + 0.5, z, ACROSS, 0.7)
    m.put("puddle_b", 12.4, 17.2, 0.4, 0.8)


def meadow(m):
    """Bare gaps, thick clumps, drifts of flowers, and undergrowth where the wood begins."""
    m.into("MeadowGaps")
    for y in range(2, H - 2):
        x = 2
        while x < W - 2:
            start = x
            while x < W - 2 and m.g[y][x] in ".*" and (noise(x, y, 3.6, 92) > 0.56 or (x, y) in ALL):
                x += 1
            if x > start:
                m.bare("ground", start, y, x - start, 1)
            x += 1
    m.into("Meadow")
    ruin = lambda px, pz: inside(px, pz, RUIN) or inside(px, pz, HERBS)
    for _ in range(64):
        x, z = m.r.uniform(2, W - 2), m.r.uniform(2, H - 3)
        if m.at(x, z) not in ".*" or ruin(x, z):
            continue
        n = 4 if inside(x, z, HUT) else 7
        kinds = m.r.choice([TALL, TALL + LOW, TALL + ["*fireweed"], MEADOW + LOW, MEADOW, MEADOW + ["*flowers_mixed"], FERN[:2] + LOW])
        m.bed(kinds, x, z, n, 1.2, 0.8, (0.7, 1.15), off=ruin)
    for cx, cz, rx, rz in CLEARINGS:
        m.bed(MEADOW + ["*flowers_mixed", "*flowers_red"] + LOW, cx, cz, 18, rx, rz, (0.75, 1.1), off=ruin)
    for x, z in SPOTS["tree"]:
        m.bed(FERN + LOW + TALL[:1], x + 0.5, z + 0.6, 3, 1.5, 0.8, (0.5, 0.85))
    for y in range(1, H - 3):
        for x in range(1, W - 1):
            if m.g[y][x] not in ".*" or by_spot(x + 0.5, y + 0.5, 1.0) or ruin(x, y):
                continue
            near = sum(m.at(x + dx, y + dy) == "#" for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if near >= 2 and noise(x, y, 5, 15) > 0.4 and m.r.random() < 0.45:
                k = m.r.choice(["*bush", "*bush_low", "*bush_low", "fern_a", "fern_b", "fern_c", "bramble_a", "*grass_tall_a", "*grass_tall_b", "*mushroom", "sapling_a", "*rock"])
                m.put(k, x + m.r.uniform(0.2, 0.8), y + m.r.uniform(0.2, 0.8), size=m.r.uniform(0.75, 1.1))


def life(m):
    m.into("Animals")
    drake = m.animal("duck", 28.4, 24.0, 1, [(27.4, 3), (20, 38)])
    m.animal("duck_hen", 27.9, 25.6, -1, [(27.0, 2), (21, 38)], frame=9, follows=drake)
    m.animal("frog", 29.4, 9.4, -1, [(27.6, 9.6), (27.2, 10.4)])
    m.animal("heron", 26.8, 5.2, 1, [(12, -6), (44, -6)])
    a = m.animal("rabbit", 9.8, 22.8, 1, [(1.0, 27.0), (2.0, 31.0)])
    m.animal("rabbit", 10.8, 23.3, -1, [(1.0, 28.0), (3.0, 31.0)], frame=7, follows=a)
    m.animal("doe", 41.6, 7.4, -1, [(45.4, 2.0), (45.6, 11.0)])
    a = m.animal("crow", 37.2, 23.6, 1, [(46, 12), (30, 38)], frame=5)
    m.animal("crow", 38.4, 23.2, -1, [(47, 13), (31, 38)], frame=14, follows=a)
    for kind, x, z in [("butterflies", 8.0, 25.0), ("butterflies", 15.6, 27.4), ("butterflies", 41.0, 8.6), ("butterflies", 37.0, 28.0), ("bees", 13.0, 22.4), ("dragonflies", 27.4, 9.6), ("dragonflies", 28.6, 22.6)]:
        m.scene(f"res://scenes/world/wildlife/{kind}.tscn", kind, x, z)
    m.into("Air")
    m.scene("res://scenes/homestead/drifting_leaves.tscn", "drifting_leaves", 23, 16, 5.0)


def hedge(m):
    """Low growth along the south edge, with a gap where the path goes on to the lake."""
    m.into("SouthHedge")
    x = 0.6
    while x < W - 0.4:
        for z, kinds, q in [(H - 2.4, ["*bush_low", "*bush_low", "fern_a", "bramble_a"], (0.8, 1.05)), (H - 1.6, ["*bush", "*bush_low", "bramble_b", "nettle_b"], (0.85, 1.1)), (H - 0.6, ["*bush", "*bush", "sapling_b"], (0.95, 1.2))]:
            if m.at(x, z) != "~" and not 21 < x < 26:
                m.put(m.r.choice(kinds), x + m.r.uniform(-0.25, 0.25), z + m.r.uniform(-0.2, 0.2), size=m.r.uniform(*q))
        x += 0.95
    for a, b in [(0, 21.0), (29.2, W)]:
        m.solid("hedge", (a + b) / 2, H - 1.6, b - a, 0.8, 1.0)


def bushes(m):
    """The berry bushes stand all year. The gathering spot over one is the same bush in fruit."""
    m.into("BerryBushes")
    for x, z in SPOTS["wild_berries"]:
        m.put("wild_berries_bare", x + 0.5, z + 0.5, size=0.9)
        m.solid("bush", x + 0.5, z + 0.5, 0.42, 0, 0.7)


def spots():
    """The trees and the wild food as gathering spots, for homestead.tscn. A spot's name is its id in the save, so its square is in it."""
    o = ["[gd_scene format=3]\n",
         "; What can be gathered in the riverside wood. Written by tools/world/homestead/draw_riverside.py; change that and run it again.\n",
         '[ext_resource type="Script" path="res://scripts/homestead/HomesteadMap.cs" id="map"]',
         '[ext_resource type="Script" path="res://scripts/gathering/GatherSpots.cs" id="spots"]',
         '[ext_resource type="PackedScene" path="res://scenes/gathering/gather_spot.tscn" id="spot"]\n',
         '[node name="Riverside" type="Node3D" node_paths=PackedStringArray("Spots")]\nscript = ExtResource("map")\nScreen = "r1_riverside"\nSpots = NodePath("Spots")\n',
         '[node name="Spots" type="Node3D" parent="."]\nscript = ExtResource("spots")\nMap = "r1_riverside"\n']
    for name, places in SPOTS.items():
        kind = {"tree": "wood_tree", "wild_herb": "herbs"}.get(name, name)
        o += [f'[node name="{name}_{x}_{z}" parent="Spots" instance=ExtResource("spot")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + 0.5}, 0, {z + 0.5})\nKind = "{kind}"\n' for x, z in places]
    o += [f'[node name="rockfall_{i + 1}" parent="Spots" instance=ExtResource("spot")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})\nKind = "rockfall"\n' for i, (x, z) in enumerate(ROCKFALL)]
    o += [f'[node name="brambles_{i + 1}" parent="Spots" instance=ExtResource("spot")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})\nKind = "path_bramble"\n' for i, (x, z) in enumerate(OVERGROWTH)]
    with open(os.path.join(home.ROOT, "scenes", "homestead", "r1_map.tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(o))


def reach(g, solids):
    """What the party can get to from the camp's road, on a grid of 0.25 m with 0.3 m of body."""
    n, body = 4, 0.3
    def shut(i, j):
        x, z = (i + 0.5) / n, (j + 0.5) / n
        if not (0 <= x < W and 0 <= z < H) or g[int(z)][int(x)] in "#~":
            return True
        return any(a - body < x < c + body and b - body < z < d + body for a, b, c, d in solids)
    start = (6, ROAD * n + 2)
    seen, todo = {start}, [start]
    while todo:
        i, j = todo.pop()
        for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if (a, b) not in seen and not shut(a, b):
                seen.add((a, b))
                todo.append((a, b))
    tiles = {(i // n, j // n) for i, j in seen}
    near = lambda x, y: any((x + i, y + j) in tiles for i in (-1, 0, 1) for j in (-1, 0, 1))
    print("quarry", any(y < 2 and abs(x - NORTH) < 3 for x, y in tiles), "lake", any(y > 31 and 19 < x < 27 for x, y in tiles), "far country", any(x > 43 and 12 < y < 20 for x, y in tiles), "(all three should be False)")
    print("out of reach", [s for s in ALL if not near(*s)], "hut", (41, 8) in tiles, "site", (37, 23) in tiles, "herbs", (37, 28) in tiles)


def main():
    g = ground()
    print("\n".join("".join(r) for r in g))
    m = Wood(g, 37)
    for part in (bridge, rockfall, washout, overgrowth, site, finds, trees, water, road, meadow, life, hedge, bushes):
        part(m)
    m.write("r1_day_one", "RiversideDayOne", "The riverside wood on day one. Written by tools/world/homestead/draw_riverside.py", "r1_sounds")
    spots()
    posts = [(x + 0.22, y + 0.22, x + 0.78, y + 0.78) for x, y in SPOTS["tree"]]
    fallen = [(x - 0.88, z - 0.88, x + 0.88, z + 0.88) for x, z in ROCKFALL]
    grown = [(x - 0.7, z - 0.7, x + 0.7, z + 0.7) for x, z in OVERGROWTH]
    reach(g, m.solids + posts + fallen + grown)
    print("with one front heap and the back one broken:")
    reach(g, m.solids + posts + fallen[1:2] + grown)
    for i in range(len(grown)):
        print("with one of the brambles cut:", i + 1)
        reach(g, m.solids + posts + fallen + grown[:i] + grown[i + 1:])


if __name__ == "__main__":
    main()
