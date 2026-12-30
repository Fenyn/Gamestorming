"""Writes the farm as it is on day one: the text picture assets/world/screens/f1_farm.txt, what stands on it for good
(scenes/homestead/f1_day_one.tscn), and what the player clears away (assets/homestead/farm_ground.txt). Run it, then paint the picture:
  python tools/world/homestead/draw_farm.py
  tools/world/screens.ps1 paint f1_farm
1 square is 1 m, x from the west, y (world z) from the north."""
import collections
import math
import os
import random

import draw_homestead as home
from draw_homestead import BRAMBLE, FERN, IRIS, LOW, MEADOW, NETTLE, REED, RUSH, TALL, ACROSS, inside, noise

W, H = 80, 65
# Three heaps across the road to the lake. Cutting one opens it.
LAKE_BRAMBLES = [(73, 17), (73, 18), (73, 19)]
LOGS = [(24, 28), (57, 24), (6, 34), (60, 58)]  # mossy logs to chop
# Trees in the open, to chop like the others: metres.
SHADE = [(57.6, 5.6), (43.2, 4.4), (26.0, 6.4), (24.6, 18.6), (8.4, 29.8), (17.6, 19.8), (5.6, 13.4), (8.0, 12.0), (69.6, 12.6), (73.2, 24.4), (20.8, 43.6), (60.4, 50.0),
         (32.4, 56.8), (52.6, 55.4), (48.8, 50.2), (74.6, 48.4), (9.0, 57.8)]
LANE, EAST = 39, 18  # the middles of the road to the camp and of the road to the lake
HOUSE = (45, 6, 9, 6)
HOUSE_GROUND = (42, 6, 13, 9)  # the house with its wing and the way to its door, which stay clear
# Metres from the camp's ruin and orchard, whose shapes the farm shares, to where they stand here.
HOUSE_SHIFT, ORCHARD_SHIFT = (23, -2), (54, -4)
FIELD = (28, 10, 8, 6)
YARD = (43, 12, 14, 5)
ORCHARD = (59, 26, 13, 9)
PONDS = [(13.0, 47.0, 7.2, 5.2), (66.0, 54.0, 5.4, 4.2)]
TOWER = (13.0, 24.0)
RING = (41.0, 54.5)
OLD_WALLS = (33, 25, 15, 9)
FOOTINGS = (20, 53, 9, 6)
# Open ground with nothing to clear on it: middle, half width, half depth.
CLEARINGS = [(13, 24, 4.6, 3.8), (31, 21, 5.0, 2.6), (41, 54.5, 4.6, 3.8), (62, 11, 4.0, 2.6), (54, 38, 3.6, 2.2)]
SOUTH_HEDGE = 61
COUNTS = {"t": (65, 30), "r": (40, 20), "b": (30, 15), "w": (105, 45)}


def belt(x):
    """The middle of the old thicket at x."""
    return 41.6 + 2.6 * math.sin(x / 7.0 + 1.0) + 1.5 * math.sin(x / 3.1)


def in_pond(x, y, grow=1.0):
    return any(math.hypot((x - a) / (rx * grow), (y - b) / (ry * grow)) < 1 + 0.10 * math.sin(3 * math.atan2(y - b, x - a) + a) + 0.45 * (noise(x, y, 2.6, 61) - 0.5) for a, b, rx, ry in PONDS)


def on_road(x, y):
    return abs(x - LANE) <= 1 and y <= EAST + 1 or abs(y - EAST) <= 1 and x >= LANE - 1


def in_belt(x, y):
    return abs(y + 0.5 - belt(x + 0.5)) <= 1.6


def ground():
    rng = random.Random(812)
    g = [["."] * W for _ in range(H)]
    keep = [HOUSE, FIELD, YARD, ORCHARD, OLD_WALLS, FOOTINGS, (LANE - 2, 0, 5, 20), (LANE - 2, EAST - 2, W, 5)]
    for y in range(H):
        for x in range(W):
            rim = min(y, H - 1 - y, x, W - 1 - x)
            deep = rim - 6.0 * noise(x, y, 6.0, 13) + 1.0
            thick = 0.85 if deep < -1.2 else 0.55 if deep < 0 else 0.1 if deep < 1.2 else 0
            if (rng.random() < thick or rim == 0) and y < SOUTH_HEDGE and not any(inside(x, y, r, 1) for r in keep) and not in_pond(x + 0.5, y + 0.5, 1.35):
                g[y][x] = "#"
            if on_road(x, y):
                g[y][x] = ","
            elif g[y][x] == "." and noise(x, y, 5.0, 78) > 0.70 and rng.random() < 0.6 and not in_belt(x, y) and not inside(x, y, FIELD, 1):
                g[y][x] = "*"
    # Feet kept the way from the road to the house bare, and grass has crept back over its edges.
    for y in range(YARD[1] - 1, YARD[1] + YARD[3] + 1):
        for x in range(YARD[0] - 3, YARD[0] + YARD[2]):
            off = min(home.to_path(x + 0.5, y + 0.5, w) for w in [(1.0, (40, 13.6), (45, 14.0), (49.4, 13.2)), (1.6, (49.4, 13.4)), (0.8, (49.4, 13.4), (52, 17))])
            if off < 1.4 * noise(x, y, 2.3, 8) - 0.35:
                g[y][x] = ","
    for y in range(FIELD[1], FIELD[1] + FIELD[3]):
        g[y][FIELD[0]:FIELD[0] + FIELD[2]] = "," * FIELD[2]
    for x in range(LANE + 3, W - 6):
        for edge, out in [(EAST - 1, EAST - 2), (EAST + 1, EAST + 2)]:
            v = noise(x, edge * 5, 2.4, 33)
            if v > 0.70:
                g[edge][x] = "."
            elif v < 0.24:
                g[out][x] = ","
    # Old ploughland shows between the fallen walls.
    ox, oy, ow, od = OLD_WALLS
    for y in range(oy + 1, oy + od - 1):
        for x in range(ox + 1, ox + ow - 1):
            if noise(x * 0.5, y * 1.6, 2.2, 61) > 0.64:
                g[y][x] = ","
    for y in range(HOUSE[1], HOUSE[1] + HOUSE[3]):
        for x in range(HOUSE[0], HOUSE[0] + HOUSE[2]):
            g[y][x] = "." if rng.random() < 0.12 else ":"
    for y in range(H):
        for x in range(W):
            if in_pond(x + 0.5, y + 0.5):
                g[y][x] = "~"
            elif in_pond(x + 0.5, y + 0.5, 1.16) and g[y][x] in ".*" and rng.random() < 0.5:
                g[y][x] = "%"
    g[0][LANE], g[EAST][W - 1] = "A", "B"
    head = ["screen: f1_farm", "biome: forest", "seed: 73002", "start: A", "yaw: 0", "floor: 1", "exit: A -> h1_homestead:D", "exit: B -> f2_lake:A"]
    with open(os.path.join(home.ROOT, "assets", "world", "screens", "f1_farm.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(head) + "\n\n" + "\n".join("".join(r) for r in g) + "\n")
    return g


# ---------------------------------------------------------------- what stands there for good

def shifted(m, by, build):
    (m.dx, m.dz) = by
    build(m)
    m.dx = m.dz = 0.0


def field_edge(m):
    x, y, w, d = FIELD
    m.into("FirstField")
    m.bare("field", x, y, w, d)
    for k, fx, fz, a in [("a", x + 1.3, y - 0.6, 0.04), ("b", x + 4.0, y - 0.55, -0.05), ("a", x - 0.6, y + 1.6, ACROSS), ("b", x + 2.4, y + d + 0.6, 0.03)]:
        m.put("fence_" + k, fx, fz, a)
        m.solid("fence", fx, fz, 2.1, 0.25, 1.0, a)
        m.bed(TALL + NETTLE[:1], fx, fz - 0.25, 4, 1.6 if a < 1 else 0.3, 0.2 if a < 1 else 1.5, (0.6, 0.95), avoid=",~=:")
    m.put("yard_scarecrow", x - 1.4, y + 4.4, 0.5, 1.05)
    m.solid("scarecrow", x - 1.4, y + 4.4, 0.25, 0)
    m.put("*sewer/shovel", x + 8.6, y + 0.6, 0.6, tilt=(0.0, 0.28))
    m.put("*ward/bucket", x + 8.7, y + 1.6, 0.4)


def orchard(m):
    m.into("Orchard")
    for i, (x, z) in enumerate(home.ORCHARD):
        if i == home.DEAD:
            m.tree("oak_dead", x, z, 0, 0.8, 0.62)
            m.solid("dead", x, z, 0.3, 0)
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
        m.bed(TALL + LOW, x, z, 8, 1.5, 0.8, (0.7, 1.1))
        m.bed(MEADOW + ["*flowers_mixed"], x + 0.9, z + 0.4, 3, 1.2, 0.8)


def tower(m):
    """What is left of a round tower in the west wood."""
    x, z = TOWER
    m.into("OldTower")
    m.put("tower_foot", x, z, 0.4)
    m.solid("tower", x, z, 1.85, 0, 1.2)
    m.put("tower_stair", x + 2.5, z + 0.6, 1.3)
    m.solid("stair", x + 2.5, z + 0.6, 1.0, 1.2, 0.9, 1.3)
    for dx, dz, a, q in [(-2.6, 1.6, 0.7, 1.0), (1.4, 2.8, 2.0, 0.8), (3.2, -1.8, 1.1, 0.7)]:
        m.put("tower_blocks", x + dx, z + dz, a, q)
        m.solid("blocks", x + dx, z + dz, 1.5 * q, 1.0 * q, 0.7, a)
    for dx, dz in [(-3.2, -0.6), (2.6, 2.4), (-0.4, 3.2)]:
        m.put("*outer_rubble", x + dx, z + dz, size=0.8)
    m.bed(FERN, x - 1.6, z + 1.9, 6, 1.6, 0.6, (0.7, 1.0))
    m.bed(FERN, x + 0.6, z - 2.0, 6, 2.4, 0.4, (0.7, 1.1))
    m.bed(["*mushroom"], x + 2.0, z + 1.8, 4, 0.8, 0.4)
    m.put("ivy_a", x - 0.6, z + 1.75, 0, y=0.8)
    m.put("sapling_a", x + 0.3, z - 0.3, 0.4, 1.1, y=0.1)


def old_walls(m):
    """Low walls round a field nobody has worked for years, with the plough still in it."""
    x, y, w, d = OLD_WALLS
    m.into("OldField")
    for k, wx, wz, a in [("a", x + 1.4, y, 0.05), ("b", x + 4.0, y + 0.1, -0.06), ("c", x + 7.4, y - 0.1, 0.1), ("a", x + 12.0, y, 0.0), ("b", x + 0.1, y + 2.4, ACROSS), ("c", x, y + 6.2, ACROSS),
                         ("a", x + w, y + 2.0, ACROSS), ("b", x + w - 0.1, y + 6.0, ACROSS), ("b", x + 2.4, y + d, 0.04), ("a", x + 8.6, y + d - 0.1, -0.04), ("c", x + 12.6, y + d, 0.1)]:
        m.put("field_wall_" + k, wx, wz, a)
        m.solid("field_wall", wx, wz, {"a": 2.0, "b": 1.6, "c": 1.0}[k], 0.7, 0.8, a)
        m.bed(TALL + LOW + MEADOW[:1], wx, wz - 0.6, 3, 1.4, 0.2, (0.6, 0.95))
        m.bed(["*rock", "*pebble"], wx + 1.2, wz + 0.3, 3, 0.9, 0.5, (0.8, 1.5))
    for k in range(3):
        z, fx = y + 2.2 + k * 2.1, x + 1.6
        while fx < x + w - 4:
            kind, long = m.r.choice([("a", 4.2), ("b", 3.0), ("c", 2.0)])
            if m.r.random() < 0.6:
                m.put("yard_furrow_" + kind, fx + long / 2, z + m.r.uniform(-0.2, 0.2), m.r.choice([0, math.pi]))
            fx += long + m.r.uniform(0.3, 1.4)
    m.put("yard_plough", x + 9.4, y + 4.2, 0.35)
    m.solid("plough", x + 9.4, y + 4.2, 1.9, 0.5, 0.7, 0.35)
    m.bed(TALL, x + 9.3, y + 3.7, 6, 1.6, 0.3, (0.8, 1.1))


def stones(m):
    """The ring in the south, which nobody sees until the thicket is open."""
    x, z = RING
    m.into("StoneRing")
    for i in range(7):
        t = math.tau * i / 7 + 0.35
        px, pz = x + 3.4 * math.cos(t), z + 2.7 * math.sin(t)
        if i == 2:
            m.put("stone_fallen", px, pz, 0.5)
            m.solid("fallen", px, pz, 2.3, 0.9, 0.6, 0.5)
            continue
        m.put("*standing_stone", px, pz, -t + ACROSS + m.r.uniform(-0.15, 0.15), m.r.uniform(0.8, 1.1), tilt=(m.r.uniform(-0.08, 0.08), m.r.uniform(-0.08, 0.08)))
        m.solid("stone", px, pz, 0.4, 0, 1.6)
        m.bed(LOW + MEADOW, px, pz + 0.3, 4, 0.8, 0.3, (0.7, 1.0))
    m.put("shrine", x, z - 0.4, 0.0)
    m.solid("shrine", x, z - 0.4, 1.1, 0.6, 1.8)
    m.bed(["*flowers_mixed", "*flowers_red"], x, z + 0.4, 9, 1.4, 0.4, (0.9, 1.3))
    m.bed(["*mushroom"], x - 1.6, z + 1.0, 4, 0.8, 0.5)


def grounds(m):
    m.into("Yard")
    m.put("trough", 56.6, 12.8, 0.06, 1.0)
    m.solid("trough", 56.6, 12.8, 1.9, 0.8, 0.6, 0.06)
    m.put("yard_damp_a", 56.6, 13.5, size=(0.8, 1, 0.7), y=0.03)
    m.put("log_pile", 55.8, 8.4, 0.2, 0.8)
    m.solid("logs", 55.8, 8.4, 1.4, 1.5, 0.9, 0.2)
    m.put("*ward/cart_wheel", 57.6, 9.8, 0.4, 1.2, y=0.08, tilt=(1.25, 0))
    m.put("*rooms/broken_axle", 58.2, 10.9, 0.9, y=0.05)
    for x, z in [(47.0, 14.6), (52.4, 13.2), (44.0, 15.4)]:
        m.bed(["*pebble", "*rock"], x, z, 4, 1.4, 0.7, (0.6, 1.0), avoid="~")
        m.bed(LOW + TALL[:1], x + 0.6, z + 0.5, 6, 1.6, 0.8, (0.55, 0.95), avoid=",~:")
    m.bed(MEADOW, 54.6, 14.4, 6, 1.6, 0.9, (0.8, 1.05), avoid=",~:")

    # The old gate over the lane, one leaf left.
    m.into("LaneGate")
    m.put("gate_pier_a", 36.9, 4.6, 0.0)
    m.solid("pier", 36.9, 4.6, 0.7, 0.7, 2.0)
    m.put("gate_pier_b", 41.5, 4.6, 0.3)
    m.solid("pier", 41.5, 4.6, 1.1, 1.1, 1.2)
    m.put("gate_leaf", 35.4, 5.6, 0.4, y=0.1)
    m.bed(TALL + NETTLE, 41.9, 5.4, 6, 0.9, 0.5, (0.7, 1.0))
    m.bed(TALL + FERN, 36.2, 5.2, 6, 0.9, 0.5, (0.7, 1.0))
    for z in (7.0, 12.0):
        m.put("road_grass_" + m.r.choice("ab"), LANE + 0.5, z, ACROSS, 0.8)
    for x in (45.0, 52.4, 60.0, 67.0):
        m.put("road_grass_" + m.r.choice("ab"), x, EAST + 0.5, m.r.uniform(-0.1, 0.1), 0.9)
    for x, k in [(48.6, "a"), (56.4, "b"), (63.6, "a")]:
        m.put("ruts_" + k, x, EAST + 0.5, 0.0, y=0.015)

    # The road to the lake, grown shut.
    m.into("LakeRoadGrowth")
    for x in (71.0, 72.1, 73.2, 74.3, 75.4):
        for z in (15.4, 16.5, 17.5, 18.5, 19.5, 20.6):
            m.put(m.r.choice(["bramble_b", "bramble_a", "den_bramble", "*bush"]), x + m.r.uniform(-0.3, 0.3), z + m.r.uniform(-0.25, 0.25), size=m.r.uniform(0.85, 1.15))
            # The brambles on the road itself are spots, so the scythe opens it.
            if abs(z - EAST - 0.5) < 1.6:
                m.nodes.pop()
    m.bed(TALL + NETTLE + FERN, 70.2, 18.4, 14, 0.6, 3.6, (0.7, 1.1), avoid="~")
    m.solid("brambles", 73.2, 15.9, 5.4, 2.0, 1.2)
    m.solid("brambles", 73.2, 20.6, 5.4, 1.2, 1.2)

    m.into("ShadeTrees")
    for x, z in SHADE:
        m.r.random()  # keeps the rest of the farm where it was
        m.bed(TALL + LOW, x, z + 0.2, 5, 0.8, 0.6, (0.6, 1.0))
        m.r.random()
    m.scene("res://scenes/world/wildlife/bees.tscn", "bees", 53.4, 52.6)

    m.into("Fallen")
    for x, z in LOGS:
        m.bed(["*mushroom"] + FERN, x - 0.1, z + 1.0, 7, 1.6, 0.6, (0.6, 0.9))
    for x, z, k, q in [(19.6, 14.4, "a", 1.1), (20.4, 15.0, "b", 0.8), (52.4, 23.2, "b", 1.0), (30.0, 34.6, "a", 1.0), (74.0, 33.6, "b", 1.1), (46.8, 47.4, "a", 1.0), (28.2, 47.8, "b", 1.1), (72.8, 59.6, "a", 0.9)]:
        m.put("*boulder_" + k, x, z, size=q, y=-0.08)
        m.solid("boulder", x, z, 0.42 * q, 0, 0.8)
        m.bed(LOW + MEADOW, x, z + 0.4, 4, 0.7, 0.4, (0.7, 1.0))


def shore(m, px, pz, rx, rz):
    """Mud, stones and growth over the edge of a pond, thick in some places and missing in others. The near bank stays low."""
    for y in range(int(pz - rz) - 3, int(pz + rz) + 4):
        for x in range(int(px - rx) - 3, int(px + rx) + 4):
            if not in_pond(x + 0.5, y + 0.5, 1.6) or m.at(x + 0.5, y + 0.5) == "~":
                continue
            sides = [(dx, dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if m.at(x + 0.5 + dx, y + 0.5 + dy) == "~"]
            if not sides:
                continue
            dx, dy = m.r.choice(sides)
            ex, ez = x + 0.5 + 0.5 * dx, y + 0.5 + 0.5 * dy
            near = dy < 0
            v = noise(x, y, 2.2, 62)
            if m.r.random() < 0.7:
                m.put("yard_damp_" + m.r.choice("ab"), ex - 0.45 * dx, ez - 0.45 * dy, m.r.uniform(0, 6), (m.r.uniform(0.7, 1.15), 1, m.r.uniform(0.7, 1.15)), y=0.02 + 0.004 * m.r.randrange(5))
            if v > 0.45:
                m.bed(["*rock", "*rock", "*pebble"], ex, ez, 5, 0.6, 0.45, (0.9, 2.3), avoid="")
            if v < 0.55 or m.r.random() < 0.3:
                for _ in range(m.r.choice((1, 2, 3))):
                    m.put(m.r.choice(RUSH[:1] + LOW + LOW if near else RUSH + REED + IRIS + LOW), ex + m.r.uniform(-0.5, 0.5), ez + m.r.uniform(-0.35, 0.35), size=m.r.uniform(0.55, 0.85) if near else m.r.uniform(0.75, 1.1), y=-0.06)
            if v > 0.68 and m.r.random() < 0.5:
                q = m.r.uniform(0.4, 0.65)
                m.put("*boulder_" + m.r.choice("ab"), ex, ez, m.r.uniform(0, 6), q, y=-0.1)
                m.solid("boulder", ex, ez, 0.4 * q, 0, 0.6)


def water(m):
    m.into("Water")
    for px, pz, rx, rz in PONDS:
        for i in range(26):
            t = math.tau * i / 26 + m.r.uniform(-0.1, 0.1)
            # The near bank stays low, and gaps let someone reach the water.
            if i % 5 == 0:
                continue
            q = m.r.uniform(0.90, 1.08)
            x, z = px + rx * q * math.cos(t), pz + rz * q * math.sin(t)
            for _ in range(2):
                m.put(m.r.choice(REED + RUSH + IRIS if math.sin(t) < 0.3 else RUSH + LOW + IRIS), x + m.r.uniform(-0.4, 0.4), z + m.r.uniform(-0.3, 0.3), size=m.r.uniform(0.7, 1.0), y=-0.1)
            if i % 4 == 1:
                m.bed(["*rock", "*pebble"], x, z, 5, 0.9, 0.5, (0.9, 2.0), avoid="")
        shore(m, px, pz, rx, rz)
        for k, dx, dz in [("a", 0.45, 0.35), ("b", 0.6, 0.1), ("c", -0.55, -0.3), ("a", -0.35, 0.5), ("c", 0.3, -0.55)]:
            m.put("lily_" + k, px + dx * rx, pz + dz * rz, y=0.01)
        for dx, dz, k in [(-1.12, 0.3, "a"), (1.02, -0.62, "b")]:
            m.put("*boulder_" + k, px + dx * rx, pz + dz * rz, size=0.8, y=-0.1)
            m.solid("boulder", px + dx * rx, pz + dz * rz, 0.36, 0, 0.7)
    m.put("driftwood", 18.2, 43.6, 1.2, 0.75, y=-0.05)
    m.put("driftwood", 61.6, 56.2, 0.3, 0.7, y=-0.05)


def busy(x, z):
    return any(inside(x, z, r) for r in (FIELD, HOUSE)) or in_belt(math.floor(x), math.floor(z))


def meadow(m):
    m.into("MeadowGaps")
    for y in range(3, H - 3):
        x = 2
        while x < W - 2:
            start = x
            while x < W - 2 and m.g[y][x] in ".*" and noise(x, y, 4.2, 92) > 0.55:
                x += 1
            if x > start:
                m.bare("ground", start, y, x - start, 1)
            x += 1
    m.into("Meadow")
    for _ in range(170):
        x, z = m.r.uniform(3, W - 3), m.r.uniform(3, H - 4)
        if m.at(x, z) not in ".*" or busy(x, z):
            continue
        kinds, n = m.r.choice([(TALL, 8), (TALL + LOW, 8), (TALL + ["*fireweed"], 8), (MEADOW + LOW, 8), (MEADOW, 7), (MEADOW + ["*flowers_mixed"], 6), (FERN[:2] + LOW, 6)])
        m.bed(kinds, x, z, n, 1.3, 0.9, (0.75, 1.2), off=busy)
    # The clearings are the flower meadows.
    for cx, cz, rx, rz in CLEARINGS:
        m.bed(MEADOW + ["*flowers_mixed", "*flowers_red"] + LOW, cx, cz, 26, rx, rz, (0.75, 1.15), off=busy)
    for y in range(2, H - 3):
        for x in range(1, W - 1):
            if m.g[y][x] not in ".*" or busy(x, y):
                continue
            near = sum(m.at(x + dx, y + dy) == "#" for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if near >= 2 and noise(x, y, 5, 15) > 0.42 and m.r.random() < 0.42:
                k = m.r.choice(["*bush", "*bush_low", "*bush_low", "fern_a", "fern_b", "fern_c", "bramble_a", "*grass_tall_a", "*grass_tall_b", "*mushroom", "sapling_a", "*rock"])
                m.put(k, x + m.r.uniform(0.2, 0.8), y + m.r.uniform(0.2, 0.8), size=m.r.uniform(0.75, 1.15))


def life(m):
    m.into("Animals")
    drake = m.animal("duck", 11.6, 46.0, 1, [(4, 36), (24, 52)])
    m.animal("duck_hen", 13.0, 47.2, -1, [(5, 35), (25, 52)], frame=9, follows=drake)
    m.animal("duck_hen", 10.4, 48.0, 1, [(6, 36), (24, 53)], frame=18, follows=drake)
    m.animal("frog", 16.6, 41.6, 1, [(15.4, 43.6), (14.6, 43.4)])
    m.animal("frog", 62.6, 50.2, 1, [(64.4, 52.0), (65.0, 51.8)], frame=6)
    a = m.animal("rabbit", 32.6, 21.6, -1, [(20.5, 30.5), (52.0, 36.0)])
    m.animal("rabbit", 33.6, 22.1, -1, [(21.5, 30.5), (53.0, 36.0)], frame=7, follows=a)
    m.animal("rabbit", 63.4, 11.4, 1, [(70.0, 6.0), (74.0, 13.0)], frame=3)
    m.animal("rabbit", 44.6, 58.0, 1, [(55.0, 59.0), (34.0, 60.0)], frame=5)
    a = m.animal("crow", 30.4, 9.35, 1, [(20.0, 3.0), (12.0, 20.0)], y=0.98)
    m.animal("crow", 38.4, 28.6, -1, [(20, 30), (54, 22)], frame=5)
    m.animal("crow", 39.6, 29.0, 1, [(21, 31), (55, 23)], frame=14)
    m.animal("doe", 14.0, 15.4, 1, [(3.0, 8.0), (5.0, 20.0)])
    m.animal("doe", 57.0, 46.6, -1, [(74.0, 42.0), (76.0, 58.0)], frame=8)
    m.animal("heron", 63.4, 56.6, 1, [(78.0, 60.0), (50.0, 62.0)])
    for kind, x, z in [("butterflies", 31.0, 20.6), ("butterflies", 62.0, 11.0), ("butterflies", 48.0, 15.0), ("butterflies", 13.6, 27.0), ("butterflies", 54.0, 37.6), ("butterflies", 41.0, 56.0), ("bees", 66.0, 29.0),
                       ("dragonflies", 9.0, 44.0), ("dragonflies", 17.0, 49.0), ("dragonflies", 67.0, 52.0)]:
        m.scene(f"res://scenes/world/wildlife/{kind}.tscn", kind, x, z)
    m.into("Air")
    m.scene("res://scenes/homestead/drifting_leaves.tscn", "drifting_leaves", 24, 22, 5.0)
    m.scene("res://scenes/homestead/drifting_leaves.tscn", "drifting_leaves", 58, 34, 5.0)


def hedge(m):
    m.into("SouthHedge")
    x = 0.6
    while x < W - 0.4:
        for z, kinds, q in [(SOUTH_HEDGE + 1.0, ["*bush_low", "*bush_low", "fern_a", "bramble_a"], (0.8, 1.05)), (SOUTH_HEDGE + 1.9, ["*bush", "*bush_low", "bramble_b", "nettle_b"], (0.85, 1.1)), (SOUTH_HEDGE + 3.0, ["*bush", "*bush", "sapling_b"], (0.95, 1.2))]:
            m.put(m.r.choice(kinds), x + m.r.uniform(-0.25, 0.25), z + m.r.uniform(-0.25, 0.25), size=m.r.uniform(*q))
        x += 0.95
    m.solid("hedge", W / 2, SOUTH_HEDGE + 2.0, W, 0.8, 1.0)


# ---------------------------------------------------------------- what the player clears

def squares(g, solids):
    """One letter for each square: # shut for good, ~ water, . open, comma open with nothing ever growing back, t tree, r rock,
    b branch, w weeds, s shade tree, T old tree and x brambles of the thicket, v brambles on the lake road, l a mossy log."""
    trunks = [(x - 0.34, z - 0.34, x + 0.34, z + 0.34) for x, z in SHADE]
    s = [["#" if c in "#ABo" else "~" if c == "~" else "." for c in row] for row in g]
    for y in range(H):
        for x in range(W):
            if on_road(x, y) or y >= SOUTH_HEDGE or inside(x, y, HOUSE_GROUND):
                s[y][x] = "#"
            elif s[y][x] == "." and (inside(x, y, FIELD) or inside(x, y, YARD)):
                s[y][x] = ","

    def under(boxes):
        return [(x, y) for x0, y0, x1, y1 in boxes for y in range(max(0, math.floor(y0 + 0.06)), min(H, math.ceil(y1 - 0.06)))
                for x in range(max(0, math.floor(x0 + 0.06)), min(W, math.ceil(x1 - 0.06))) if s[y][x] != "~"]

    for x, y in under(solids):
        s[y][x] = "#"
    # The ground round a shade tree stays shut until the rest stands, so nothing moves.
    shaded = [(x, y) for x, y in under(trunks) if s[y][x] != "#"]
    for x, y in shaded:
        s[y][x] = "#"
    for x, y in LOGS:
        s[y][x - 1:x + 2] = "###"
    rng = random.Random(4242)
    # The thicket comes first, so nothing makes a hole in it.
    old = []
    for x in range(W):
        for y in range(H):
            if s[y][x] not in ".," or not in_belt(x, y):
                continue
            s[y][x] = "x"
            if all(math.hypot(x - a, y - b) > 2.0 for a, b in old) and rng.random() < 0.8:
                old.append((x, y))
                s[y][x] = "T"
    thicket = lambda x: belt(x + 0.5)

    def free(x, y, room=0):
        return 1 <= x < W - 1 and 1 <= y < SOUTH_HEDGE and all(s[y + j][x + i] == "." for i in range(-room, room + 1) for j in range(-room, room + 1) if 0 <= y + j < H and 0 <= x + i < W)

    def clear(x, y, grow=1.0):
        return any(math.hypot((x + 0.5 - a) / (rx * grow), (y + 0.5 - b) / (rz * grow)) < 1 for a, b, rx, rz in CLEARINGS)

    where = {"t": [], "r": [], "b": [], "w": []}

    def add(c, x, y):
        s[y][x] = c
        where[c].append((x, y))

    for part in (0, 1):
        side = lambda x, y: (y > thicket(x)) == bool(part)
        want = {c: n[part] for c, n in COUNTS.items()}
        have = lambda c: sum(side(x, y) for x, y in where[c])
        tries = 0
        # Trees in stands, thickest in the west.
        while have("t") < want["t"] and tries < 60000:
            tries += 1
            x, y = rng.randrange(W), rng.randrange(H)
            weight = max(0.0, noise(x, y, 8.0, 5) - 0.42) * 2.6 + (0.25 if x < 26 else 0.0)
            if not side(x, y) or clear(x, y) or rng.random() > weight or not free(x, y, 0) or inside(x, y, ORCHARD, 1):
                continue
            if all(math.hypot(x - a, y - b) >= 2.0 for a, b in where["t"]) and all(not on_road(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
                add("t", x, y)
        tries = 0
        # Branches lie under trees.
        while have("b") < want["b"] and tries < 60000:
            tries += 1
            a, b = rng.choice([t for t in where["t"] if side(*t)])
            x, y = a + rng.randint(-2, 2), b + rng.randint(-1, 2)
            if free(x, y) and side(x, y) and all(math.hypot(x - i, y - j) >= 2.0 for i, j in where["b"]):
                add("b", x, y)
        tries = 0
        while have("r") < want["r"] and tries < 60000:
            tries += 1
            x, y = rng.randrange(W), rng.randrange(H)
            if side(x, y) and free(x, y) and not clear(x, y, 0.7) and rng.random() < max(0.03, noise(x, y, 6.0, 44) - 0.5) * 2:
                add("r", x, y)
        tries = 0
        # Weeds in patches of three to seven.
        while have("w") < want["w"] and tries < 60000:
            tries += 1
            x, y = rng.randrange(W), rng.randrange(H)
            if not side(x, y) or not free(x, y) or clear(x, y, 0.8) or noise(x, y, 5.0, 71) < 0.45:
                continue
            for _ in range(rng.randint(3, 7)):
                if have("w") < want["w"] and free(x, y) and side(x, y):
                    add("w", x, y)
                x, y = x + rng.randint(-1, 1), y + rng.randint(-1, 1)
                if not (0 <= x < W and 0 <= y < H):
                    break
        print("south" if part else "north", {c: have(c) for c in COUNTS})
    print("thicket", len(old), "trees", sum(row.count("x") for row in s), "brambles")
    check(s)
    for x, y in LAKE_BRAMBLES:
        s[y][x] = "v"
    for x, y in LOGS:
        s[y][x - 1:x + 2] = ".l."
    for x, y in shaded:
        s[y][x] = "."
    for x, z in SHADE:
        # A pond's stones lie at the foot of one, so it stands on the free square beside them.
        x, y = next(at for at in [(int(x), int(z)), (int(x + 0.34), int(z))] if at in shaded)
        s[y][x] = "s"
    path = os.path.join(home.ROOT, "assets", "homestead", "farm_ground.txt")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join("".join(r) for r in s) + "\n")
    return s


def check(s):
    """The thicket shuts the south, and everything north of it can be reached. A road or a yard square is walked on too."""
    start, seen = (49, 15), {(49, 15)}
    todo = collections.deque([start])
    road = lambda x, y: s[y][x] in ".,wb" or on_road(x, y) and x < 70 or inside(x, y, HOUSE_GROUND) and y > 12
    beside = set()
    while todo:
        x, y = todo.popleft()
        for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = x + i, y + j
            if not (0 <= a < W and 0 <= b < H) or (a, b) in seen:
                continue
            beside.add((a, b))
            if road(a, b):
                seen.add((a, b))
                todo.append((a, b))
    leaks = [(x, y) for x, y in seen if y > belt(x + 0.5) + 2]
    lost = [(x, y) for y in range(H) for x in range(W) if s[y][x] in "trbw" and y < belt(x + 0.5) - 2 and (x, y) not in seen | beside]
    print("walked", len(seen), "leaks", leaks[:5], "out of reach", lost)


def main():
    m = home.Yard(ground(), 31)
    shifted(m, HOUSE_SHIFT, home.farmhouse)
    shifted(m, ORCHARD_SHIFT, orchard)
    field_edge(m)
    tower(m)
    old_walls(m)
    stones(m)
    grounds(m)
    water(m)
    # A barn stood in the south once.
    home.PLOTS["old_barn"] = FOOTINGS
    home.footings(m, "old_barn", 47)
    meadow(m)
    life(m)
    hedge(m)
    s = squares(m.g, m.solids)
    m.write("f1_day_one", "FarmDayOne", "The farm on day one, without what the player clears. Written by tools/world/homestead/draw_farm.py", "f1_sounds")
    print("\n".join("".join(r) for r in s))


if __name__ == "__main__":
    main()
