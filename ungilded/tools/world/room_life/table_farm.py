"""The overgrown farms: a farmyard, its barn, the mill, the orchard and the root cellar."""
import math, random
import dress as tool
from dress import Room, many, p
from marks import LAYOUTS, scatter

SUN, WARM, DAY = (1.0, 0.9, 0.68), (1.0, 0.72, 0.42), (0.85, 0.92, 1.0)
FLOWERS = ["r/life_meadow_a", "r/life_meadow_b", "r/life_meadow_c", "r/life_meadow_d"]
STRAW = ["r/life_yard_straw_a", "r/life_yard_straw_b"]


def dress(key, *pieces, **o):
    """Every object square of these rooms has its own piece."""
    rows = LAYOUTS[key]["rows"][::-1]
    tool.dress(key, *pieces, own=[(x, z) for z, row in enumerate(rows) for x, c in enumerate(row) if c in "oI"], **o)


TALL, LOW = ["r/grass_tall_a", "r/grass_tall_b"], ["r/grass_low_a", "r/grass_low_b"]
NETTLE, BRAMBLE, FERN = ["r/life_nettle_a", "r/life_nettle_b"], ["r/life_bramble_a", "r/life_bramble_b"], ["r/life_fern_a", "r/life_fern_b", "r/life_fern_c"]
FURROW = {"a": 4.2, "b": 3.0, "c": 2.0}


def _piece(key, rnd, model, x, z, size, on):
    """A plant if the ground there takes it. Past the room's edge it always does."""
    rows = LAYOUTS[key]["rows"][::-1]
    out = not (0 <= x < len(rows[0]) and 0 <= z < len(rows))
    if not out and rows[int(z)][int(x)] not in on: return None
    return p(model, x, z, rnd.randrange(360), rnd.uniform(*size), **(dict(outside=True) if out else {}))


def beds(key, models, *places, size=(0.75, 1.15), on='."T', room=None):
    """Clumps, thick in their middle. places: (x, z, count, width, depth)."""
    rnd, out = random.Random(f"bed{key}{models[0]}"), []
    for x, z, n, w, d in places:
        out += [_piece(room or key, rnd, rnd.choice(models), x + rnd.gauss(0, w * .5), z + rnd.gauss(0, d * .5), size, on) for _ in range(n)]
    return [piece for piece in out if piece]


def flowers(key, *places):
    """Small patches, each red and white or blue and yellow. places as in beds."""
    rnd = random.Random(f"flowers{key}")
    return [piece for place in places for piece in beds(f"{key}{place[0]}{place[1]}", rnd.choice([FLOWERS[:2], FLOWERS[2:]]), place, size=(0.7, 0.95), room=key)]


def along(key, models, *lines, size=(0.7, 1.1), on='."T:,'):
    """Growth at the foot of a wall or a fence. lines: (x, z, x, z, count)."""
    rnd, out = random.Random(f"line{key}{models[0]}"), []
    for x0, z0, x1, z1, n in lines:
        for _ in range(n):
            t = rnd.random()
            out.append(_piece(key, rnd, rnd.choice(models), x0 + (x1 - x0) * t + rnd.gauss(0, .14), z0 + (z1 - z0) * t + rnd.gauss(0, .14), size, on))
    return [piece for piece in out if piece]


def field(key, x, z, w, rows, gone=0.28):
    """Old plough lines, broken where something grew through."""
    rnd, out = random.Random(f"field{key}{x}{z}"), []
    for k in range(rows):
        at = x + rnd.uniform(0, .6)
        while at < x + w - 2:
            kind = rnd.choice([c for c, long in FURROW.items() if at + long <= x + w])
            if rnd.random() > gone: out.append(p(f"r/life_yard_furrow_{kind}", at + FURROW[kind] / 2, z + k * .97 + rnd.uniform(-.06, .06), rnd.choice([0, 180]), outside=True))
            at += FURROW[kind] + rnd.uniform(0, .5)
    return out


def rough(key, model, size):
    """A low heap on every rough square, for the themes that grow nothing there."""
    rnd, room = random.Random(f"rough{key}"), Room(LAYOUTS[key], False)
    return [p(model, x + rnd.uniform(.42, .58), z + rnd.uniform(.42, .58), rnd.randrange(360), tuple(v * rnd.uniform(.94, 1.06) for v in size)) for z in range(room.h) for x in range(room.w) if room.at(x, z) == ","]


def fence(*places): return [p("r/life_fence_" + kind, x, z, turn, 1.0, outside=True) for x, z, turn, kind in places]


def wall(*places): return many("r/life_field_wall_a", places)


dress("farmyard",
      # The barn: the back stands, the west side leans, and the front has gone.
      p("r/life_barn_back", 9.5, 1.5), p("r/life_barn_side", 4.5, 4.0, -90), p("r/life_barn_stub", 14.5, 2.9, -90), p("r/life_barn_stub", 5.05, 6.5), p("r/life_barn_post", 13.5, 6.5, 0, 0.95),
      p("r/life_barn_rafters", 7.6, 3.35, 0, 0.95), p("r/life_barn_door_flat", 9.9, 6.6, 12, 1.0),
      p("r/life_barn_hay_a", 13.45, 2.6, 0, 0.62), p("r/life_barn_hay_c", 12.2, 2.3, 40, 1.0), p("r/life_barn_hay_c", 6.0, 2.4, 120, 0.9), many("r/life_ivy_a", [(12.6, 1.9, 0, 1.0, 1.2), (5.7, 1.9, 0, 0.9, 2.0)]),
      many(STRAW[0], [(7.4, 4.7, 20, 1.0, 0.01), (10.6, 3.2, 90, 1.1, 0.01), (12.3, 4.4, 160, 1.0, 0.01), (6.4, 5.6, 60, 0.9, 0.01)]), many(STRAW[1], [(9.2, 5.6, 0, 1.0, 0.01), (11.4, 7.3, 50, 1.0, 0.01)]),
      many("w/rakes", [(12.6, 1.95, 0, 0.8)]), p("r/life_tile_heap", 15.9, 5.6, 40, 0.9), many("r/life_yard_footing_b", [(10.4, 7.0), (12.0, 6.6, 8)]), p("r/life_yard_footing_a", 14.5, 5.2, 90),
      # The yard: a cart that never left, and the well.
      p("r/life_cart", 21.0, 4.85), p("w/sack_a", 19.35, 6.2, 20, 1.2), p("w/sack_b", 22.7, 6.15, 70, 1.2), p("r/life_yard_straw_a", 21.2, 6.6, 40, 1.0, 0.01),
      p("r/life_well", 17.9, 8.95), p("r/life_yard_damp_a", 18.2, 10.5, 0, 1.1), p("w/bucket", 19.4, 9.75, 30, 1.2), p("w/rope_coil", 16.6, 9.9, 0, 1.1),
      many("r/life_ruts_a", [(22.3, 9.5, 90, 1.0, 0.012), (13.6, 9.9, 88, 1.0, 0.012), (5.0, 9.6, 92, 1.0, 0.012)]),
      p("r/life_trough", 18.9, 13.4, 0, 0.95), p("r/life_puddle_b", 20.4, 12.6, 0, 1.0, 0.012), p("w/junk_pile_a", 23.6, 14.6, 25, 1.05), p("w/barrel_a", 25.3, 15.4, 0, 1.0), p("w/barrel_b", 25.8, 15.75, 40, 0.8),
      # The kitchen field, gone to weeds.
      wall((2.2, 13.5, 0, (0.95, 1.0, 0.5)), (4.1, 13.5, 0, (0.75, 0.9, 0.5)), (7.2, 13.5, 0, (0.95, 1.0, 0.5)), (9.0, 13.5, 0, (0.8, 0.8, 0.5))),
      many("r/life_yard_furrow_a", [(4.0, 14.6), (4.6, 15.4), (3.7, 16.2)]), many("r/life_yard_furrow_b", [(7.8, 14.7), (8.0, 15.5)]), p("r/life_yard_scarecrow", 5.6, 15.0, 25, 0.95),
      many("r/life_crop_turnip_3", [(2.6, 14.6, 0, 0.8), (6.4, 15.4, 40, 0.8), (3.4, 16.2, 100, 0.8)]), p("r/life_crop_turnip_4", 8.0, 14.7, 20, 0.9, find="seeds"), p("r/life_nettle_b", 2.0, 11.9, 0, 0.9, find="herbs"), p("r/life_nettle_a", 1.2, 11.5, 80, 0.9),
      many("r/life_bramble_a", [(3.2, 1.9, 0, 0.9), (15.8, 1.7, 70, 0.9), (24.4, 13.4, 140, 0.8)]), many("r/life_fence_a", [(26.0, 18.3, 5)], outside=True),
      # Growth at the walls, the well, the trough and the cart, drifts in the open, and the old fields outside.
      along("farmyard", TALL, (4.0, 1.2, 4.0, 6.2, 9), (5.0, 7.3, 6.4, 7.3, 5), (15.2, 1.6, 15.2, 5.0, 7), (1.2, 12.7, 10.2, 12.7, 14), (19.4, 3.8, 23.0, 3.8, 7), (17.6, 14.3, 20.2, 14.3, 7), (16.6, 8.0, 16.6, 10.0, 4), (4.2, 0.6, 15.0, 0.6, 12)),
      along("farmyard", NETTLE, (3.7, 2.0, 3.7, 5.6, 4), (15.5, 2.0, 15.5, 3.6, 2)), along("farmyard", LOW, (4.6, 14.1, 9.6, 14.1, 6), (16.4, 7.8, 19.4, 7.8, 5)),
      beds("farmyard", TALL, (18.0, 1.2, 8, 2.2, 0.6), (25.0, 6.2, 8, 1.8, 0.9), (2.4, 7.0, 6, 1.4, 0.7), (18.4, 16.6, 8, 1.8, 0.9), (24.6, 12.6, 6, 1.2, 0.7), (6.0, 16.2, 9, 3.4, 0.8), (13.0, -2.4, 9, 2.4, 1.2), (30.0, 5.0, 8, 1.2, 2.0), (-2.4, 5.0, 8, 1.0, 2.2), (22.5, 19.4, 9, 2.6, 1.0)),
      flowers("farmyard", (20.2, 1.6, 3, 1.2, 0.46), (25.4, 3.6, 2, 0.79, 0.53), (15.6, 16.4, 3, 0.92, 0.46), (-1.6, 14.6, 3, 0.59, 1.1), (17.6, -1.8, 3, 1.3, 0.53), (26, 19.6, 3, 1.1, 0.53)),
      beds("farmyard", BRAMBLE, (12.4, 20.0, 3, 1.6, 0.6), (30.2, 1.0, 3, 0.7, 1.2)),
      field("farmyard", 0.5, 18.6, 10.5, 4), field("farmyard", 17.0, -4.4, 11.0, 3), fence((1.8, 22.2, 4, "a"), (6.6, 22.3, -3, "b"), (24.0, -1.1, 2, "a"), (-1.2, 18.8, 88, "b"), (30.6, 15.0, 86, "a")), along("farmyard", TALL, (0.0, 22.2, 9.0, 22.2, 12), (17.0, -1.1, 28.0, -1.1, 12), (30.5, 13.0, 30.5, 17.0, 6)), scatter("farmyard", ["r/pebble", "s/scrap_straw"], 26, ":", 3, (1.0, 1.5)),
      lamps=[], finds=dict(look=(17.9, 9.9), hay=(12.2, 2.6), cart=(20.9, 6.2), seeds=(8.0, 15.0), herbs=(2.0, 11.9)))

dress("barn_interior", rough("barn_interior", "r/life_barn_hay_c", (0.78, 0.5, 0.78)),
      many("r/life_barn_post", [(5.5, 5.5), (10.5, 5.5), (15.5, 5.5), (20.5, 5.5), (5.5, 13.5), (10.5, 13.5), (16.5, 13.5), (21.5, 13.5)]),
      p("r/life_barn_stall_a", 4.5, 15.5, 90), p("r/life_barn_stall_b", 8.5, 15.5, 90), p("r/life_barn_stall_a", 17.5, 15.5, 90), p("r/life_barn_stall_b", 21.5, 15.5, 90),
      # The loft and its hay.
      many("r/life_barn_loft_front", [(2.42 + 2.83 * i, 4.02) for i in range(6)]),
      many("r/life_barn_rail", [(2.6, 3.92), (5.7, 3.92), (8.8, 3.92), (15.6, 3.92)]), p("w/ladder", 12.05, 4.05, 0, 0.62),
      p("r/life_barn_hay_a", 2.6, 1.5, 0, 0.95), p("r/life_barn_hay_b", 4.6, 1.7, 70, 1.0), p("r/life_barn_hay_b", 8.4, 1.6, 200, 0.9), many("stook", [(6.5, 1.5, 0, 0.9), (7.5, 1.6, 40, 0.85), (13.5, 1.5, 90, 0.9)]),
      many("w/sack_a", [(15.65, 1.8, 0, 1.2), (16.2, 1.7, 60, 1.2)]), p("w/crate_c", 10.6, 1.5, 0, 1.1),
      many(STRAW[0], [(3.6, 3.2, 0, 1.0, 0.01), (6.8, 2.8, 90, 1.0, 0.01), (10.5, 2.6, 30, 1.0, 0.01), (14.0, 3.0, 140, 1.0, 0.01), (6.4, 5.0, 60, 1.1, 0.01), (12.8, 5.0, 20, 0.9, 0.01)]),
      # Straw in the stalls, and hay in two of them.
      many("r/life_barn_hay_c", [(2.2, 15.6, 0, 1.1), (6.4, 16.2, 60, 1.0), (19.4, 15.9, 130, 1.1), (23.3, 15.4, 200, 1.0)]), scatter("barn_interior", STRAW, 16, ",", 1, (0.8, 1.1), 0.01), scatter("barn_interior", STRAW, 12, ".", 2, (0.7, 1.0), 0.01),
      p("w/handcart", 16.9, 4.4, 0, 0.9), p("w/crate_a", 23.4, 1.5, 10, 1.4), p("w/barrel_a", 23.5, 2.5, 0, 1.05), p("w/crate_b", 23.5, 1.5, 40, 1.2, 0.6),
      p("harness_rail", 1.22, 5.9, 90), p("w/tool_rack", 18.7, 1.06, 0, 0.9, 0.1), p("r/life_barn_door", 24.6, 6.4, -78, 1.0), p("r/life_barn_door_flat", 9.6, 15.2, 8, 0.95),
      p("r/life_yard_plough", 23.45, 13.2, 20, 0.95), p("w/bucket", 12.35, 13.05, 0, 1.2), p("w/rope_coil", 7.2, 12.8, 0, 1.2),
      p("r/life_barn_hay_b", 7.0, 9.6, 0, 0.75, find="heap"), p("r/life_yard_straw_a", 7.0, 9.6, 0, 1.2, 0.012, find="heap", after=True),
      many("w/mud_track", [(3.6, 9.6, 90, 1.0, 0.012), (18.0, 9.8, 95, 1.0, 0.012)]), scatter("barn_interior", ["s/scrap_straw", "r/pebble"], 22, ".", 3, (0.9, 1.4)),
      p("w/horseshoe_heap", 19.5, 1.4, 0, 1.15, find="ironwork", trip=True),
      lamps=[(1.6, 9.5, 1.8, SUN, 2.2, 7.0), (24.0, 9.5, 1.8, SUN, 2.0, 7.0), (13.4, 16.4, 1.8, SUN, 1.8, 6.0), (12.5, 7.5, 3.2, SUN, 1.6, 7.5), (6.0, 2.6, 2.6, SUN, 1.2, 5.5)],
      finds=dict(look=(6.4, 15.3), heap=(7.0, 9.9), sacks=(15.8, 2.3), ironwork=(19.5, 1.8)), tidy=True)

dress("mill_stream",
      p("r/life_mill_house", 6.0, 2.95, 0, 1.0), p("r/life_mill_wheel", 9.95, 3.5, 0, 1.0, 0.72), p("r/life_mill_stones", 7.8, 5.45), many("w/sack_a", [(3.3, 5.5, 0, 1.2), (3.7, 5.35, 60, 1.2)]), p("w/sack_b", 3.55, 5.8, 20, 1.2), p("w/basket_a", 6.4, 5.4, 0, 1.4),
      p("r/life_ivy_a", 3.4, 4.95, 0, 0.9, 1.4), p("w/barrel_a", 2.45, 4.4, 0, 1.0), p("r/life_nettle_a", 2.2, 2.6),
      # The stream, the bridge and the ford.
      many("r/life_reed_b", [(9.6, 5.8, 0, 0.9), (14.6, 1.7, 60, 0.95), (9.4, 12.6, 120, 0.9)]), many("r/life_reed_a", [(14.7, 5.8, 40, 0.9), (13.9, 12.8, 90, 0.9), (8.3, 16.4, 0, 0.9)]), many("r/life_rush_a", [(10.3, 6.4), (14.4, 6.8, 80), (13.5, 16.6, 30), (9.2, 13.9, 200)]), many("r/life_iris_a", [(14.6, 3.6), (9.6, 11.8, 70)]), many("r/life_iris_b", [(13.6, 14.8, 0), (8.0, 15.4, 50)]),
      many("r/life_lily_b", [(12.4, 2.4, 0, 0.9, 0.012), (11.6, 12.1, 80, 0.9, 0.012)]), p("r/life_lily_a", 12.3, 6.2, 40, 0.9, 0.012), many("r/rock", [(9.7, 14.6, 0, 0.8), (11.3, 14.4, 60, 0.7), (12.6, 15.0, 120, 0.8), (8.8, 15.8, 20, 0.8)]), many("r/life_barn_rail", [(12.5, 8.1), (12.5, 10.92)]), p("r/life_fence_a", 24.6, -0.9, 4, 0.7, outside=True), p("r/life_fence_a", 15.5, 11.5, 90, 0.6),
      many("r/life_ruts_a", [(19.4, 9.7, 90, 1.0, 0.012), (4.2, 9.3, 88, 1.0, 0.012)]), p("r/life_ruts_b", 18.2, 13.6, 4, 1.0, 0.012),
      p("r/life_log_old", 22.0, 4.5, 0, 0.78), p("r/life_yard_chop", 22.6, 13.5, 0, 0.6), p("w/junk_pile_b", 4.5, 16.5, 20, 0.95), p("r/life_willow", 16.4, 0.9, 0, 0.8),
      p("r/life_fern_c", 20.4, 2.6, 0, 1.0, find="herbs"), p("r/life_nettle_b", 21.0, 2.3, 50, 0.8, find="herbs"),
      p("w/basket_b", 5.2, 6.2, 0, 1.3, find="grain"), p("r/life_eel_trap", 14.4, 11.7, 30, find="trap"),
      # Growth along the banks and the mill, drifts in the open, and a field behind a fence.
      along("mill_stream", TALL, (9.2, 5.6, 9.2, 7.6, 7), (15.4, 0.6, 15.4, 6.6, 12), (15.0, 11.2, 14.4, 17.0, 12), (7.6, 12.6, 7.2, 17.0, 10), (2.8, 1.4, 2.8, 5.4, 9), (3.0, 5.4, 6.0, 5.4, 6)), along("mill_stream", NETTLE, (2.6, 1.8, 2.6, 4.6, 5)), along("mill_stream", LOW, (6.8, 6.4, 9.0, 7.2, 5)),
      beds("mill_stream", TALL, (19.6, 3.2, 9, 1.8, 1.0), (25.2, 4.6, 8, 1.2, 1.2), (2.2, 13.8, 8, 1.8, 0.8), (22.6, 15.2, 9, 2.0, 0.9), (24.0, -2.0, 9, 2.4, 1.0), (-2.2, 4.0, 8, 1.0, 2.0), (30.2, 7.0, 8, 1.0, 2.0)),
      flowers("mill_stream", (18.2, 1.8, 3, 0.92, 0.53), (24.6, 2.4, 3, 0.92, 0.53), (3.4, 15.4, 3, 1.1, 0.46), (19.6, 16.6, 2, 0.66, 0.4), (-1.8, 12.8, 3, 0.59, 1.1), (20, 12.2, 2, 0.79, 0.26)),
      beds("mill_stream", FERN, (17.4, 4.4, 4, 0.8, 0.6), (4.6, 0.6, 5, 1.8, 0.4)),
      field("mill_stream", 17.6, 19.2, 10.5, 3), fence((18.6, 18.4, 3, "a"), (25.6, 18.3, -4, "b"), (28.8, 14.6, 88, "a"), (1.6, 18.4, 5, "a"), (-1.0, 14.6, 92, "b")), along("mill_stream", TALL, (17.0, 18.5, 27.6, 18.5, 12), (0.0, 18.6, 4.0, 18.6, 5), (28.8, 12.4, 28.8, 17.0, 6)), scatter("mill_stream", ["r/pebble"], 14, ":", 3),
      p("w/iron_bars", 5.6, 16.4, 12, 1.0, find="ironwork", trip=True),
      lamps=[], finds=dict(look=(8.8, 5.6), trap=(14.7, 11.9), stones=(7.4, 6.2), herbs=(20.6, 2.8), grain=(5.2, 6.4), ironwork=(5.6, 16.4)))

dress("old_orchard",
      wall(*[(x, 5.5, t, (0.95, 0.9, 0.5)) for x, t in ((1.3, 0), (3.6, 180), (5.8, 0), (11.3, 180), (13.7, 0), (20.3, 0), (22.6, 180), (24.0, 0), (28.6, 180))]),
      p("r/life_oak_fallen", 14.1, 12.65, 3, 0.58), p("r/life_bramble_b", 12.0, 13.6, 0, 0.9), p("r/life_bramble_a", 15.7, 13.4, 60, 0.9), p("r/life_ivy_b", 13.4, 13.3, 0, 0.7, 0.5),
      many("r/life_windfalls", [(5.6, 9.6, 0, 1.0, 0.01), (13.4, 9.5, 40, 1.0, 0.01), (22.4, 9.6, 80, 1.0, 0.01), (6.2, 14.6, 130, 1.0, 0.01), (20.4, 14.5, 200, 1.0, 0.01), (28.0, 14.2, 20, 0.9, 0.01), (10.6, 3.2, 60, 1.0, 0.01), (23.2, 3.3, 160, 0.9, 0.01)]),
      p("w/ladder", 21.6, 8.7, 60, 0.95), many("w/basket_a", [(23.0, 9.5, 0, 1.5), (6.6, 9.2, 60, 1.4)]), p("w/basket_b", 23.5, 9.9, 40, 1.4), p("w/handcart", 27.4, 7.6, 20, 0.85), p("w/crate_a", 26.5, 8.5, 60, 1.2), p("w/rakes", 11.2, 6.1, 0, 0.7),
      p("r/life_yard_leanto", 7.6, 2.6, 0, 0.85), p("w/crate_c", 7.4, 2.6, 0, 1.0),
      p("r/life_nettle_b", 16.4, 7.4, 0, 0.9, find="herbs"), p("r/life_fern_c", 15.9, 7.7, 60, 0.9, find="herbs"), p("w/basket_b", 2.4, 13.4, 0, 1.4, find="seeds"), p("w/rag_heap", 7.6, 3.0, 0, 0.6, find="shelter"),
      # Growth along the wall and the fallen tree, long grass between the rows, and the fence round it all.
      along("old_orchard", TALL, (0.0, 6.4, 7.0, 6.4, 13), (10.0, 6.4, 15.0, 6.4, 9), (19.0, 6.4, 25.0, 6.4, 11), (27.0, 6.4, 30.0, 6.4, 6), (0.0, 4.7, 7.0, 4.7, 9), (10.0, 4.7, 15.0, 4.7, 7), (19.0, 4.7, 25.0, 4.7, 8), (11.6, 13.7, 16.4, 13.7, 9)), along("old_orchard", NETTLE, (4.0, 6.3, 6.6, 6.3, 3), (22.0, 4.8, 24.6, 4.8, 3)), along("old_orchard", FERN, (12.0, 12.0, 15.6, 12.0, 4)),
      beds("old_orchard", TALL, (5.8, 1.6, 9, 2.0, 0.8), (17.0, 2.0, 9, 1.8, 0.8), (13.0, 8.6, 9, 1.8, 0.8), (26.0, 11.8, 9, 1.4, 1.0), (6.8, 12.0, 8, 1.4, 0.8), (12.0, 16.2, 9, 1.8, 0.7), (24.2, 14.4, 9, 1.6, 0.8), (4.0, 15.4, 8, 1.6, 0.7), (-2.2, 4.0, 8, 1.0, 2.0), (32.0, 14.0, 8, 1.0, 1.8), (20.0, -2.2, 9, 2.6, 0.9)),
      flowers("old_orchard", (12.4, 1.6, 3, 0.92, 0.46), (25, 3.4, 3, 0.92, 0.46), (4, 8.2, 3, 0.92, 0.46), (16.4, 9.6, 3, 0.59, 0.66), (23.6, 7.6, 3, 0.79, 0.4), (9.8, 14.4, 3, 0.79, 0.4), (17.8, 15.8, 3, 1.1, 0.46), (8, 20, 3, 1.3, 0.53)), scatter("old_orchard", ["r/mushroom"], 7, ".", 3),
      fence((3.0, 19.0, 3, "a"), (9.4, 19.1, -4, "b"), (20.4, 19.0, 2, "a"), (27.4, 19.2, -6, "a"), (31.6, 4.0, 88, "b"), (7.0, -1.2, 3, "a"), (15.6, -1.3, -3, "b"), (25.0, -1.2, 5, "a")), along("old_orchard", TALL, (1.0, 19.1, 12.0, 19.1, 13), (18.0, 19.1, 29.0, 19.1, 12), (5.0, -1.2, 27.0, -1.2, 16)), scatter("old_orchard", ["r/life_road_grass_a"], 8, ".", 4, (0.8, 1.0), 0.01),
      p("r/life_yard_plough", 7.05, 15.95, 8, 0.85, find="ironwork", trip=True),
      lamps=[], finds=dict(look=(22.4, 9.8), shelter=(7.6, 3.5), basket=(23.6, 10.2), herbs=(16.2, 7.8), seeds=(2.4, 13.7), ironwork=(7.3, 16.2)))


def shelves(z, *runs): return many("t/store_shelf", [(x + 1 + 2 * i, z, 0, (1.04, 0.95, 1.7)) for x, count in runs for i in range(count)])


dress("root_cellar", rough("root_cellar", "spoil", (0.68, 0.5, 0.82)),
      shelves(1.1, (1, 3), (14, 3)), shelves(4.25, (4, 3), (12, 3)), shelves(11.25, (4, 3)), many("t/store_shelf", [(15.0, 11.25, 0, (1.04, 0.95, 1.7)), (17.45, 11.25, 0, (1.3, 0.95, 1.7))]),
      many("w/barrel_a", [(9.5, 1.5, 0, 1.1), (1.5, 13.5, 30, 1.1), (20.5, 13.5, 70, 1.1)]), many("w/barrel_b", [(10.45, 1.55, 0, 1.1), (21.5, 13.5, 0, 1.1)]), p("w/crate_a", 2.5, 13.5, 0, 1.4), p("w/crate_b", 2.5, 13.5, 30, 1.3, 0.6), p("w/barrel_a", 22.5, 13.5, 10, 1.05),
      # Potatoes that nobody ate, sorted on the floor.
      p("w/crate_c", 12.5, 8.5, 90, 1.1), p("w/sack_a", 12.5, 9.5, 0, 1.4), p("w/sack_b", 13.4, 9.5, 40, 1.4), p("w/basket_a", 11.4, 9.7, 0, 1.4), p("w/basket_b", 14.4, 9.0, 20, 1.4), many("w/sack_a", [(10.4, 13.5, 0, 1.3), (11.1, 13.6, 60, 1.35)]), p("w/crate_a", 12.4, 13.5, 0, 1.4), p("w/low_stool", 14.6, 8.2, 0, 1.1),
      # Roots through the wall and over the floor.
      many("s/vault_roots", [(11.7, 1.06, 0, 1.05), (13.2, 1.06, 0, 0.95), (20.4, 1.06, 0, 1.1), (22.6, 1.06, 0, 1.0)]), many("r/life_den_roots", [(19.9, 2.9, 20, (0.6, 0.16, 0.6)), (8.4, 7.9, 110, (0.55, 0.16, 0.55)), (21.0, 11.2, 200, (0.5, 0.16, 0.5))]), many("s/branch", [(7.4, 8.4, 40, 1.1), (21.4, 3.2, 90, 1.1), (5.6, 13.4, 10, 1.0)]),
      p("r/life_tunnel_shut", 21.6, 1.02, find="tunnel"), p("r/life_tunnel_open", 21.6, 1.02, find="tunnel", after=True), p("s/loose_bricks", 20.7, 1.9, 30, 1.0, find="tunnel", after=True),
      p("w/ladder", 10.6, 13.95, 180, 0.5), p("w/hand_lantern", 12.5, 8.5, 0, 1.3, 0.4), p("s/shovel", 18.9, 12.4, 40),
      many("w/herb_bundle_b", [(16.4, 13.6, 0, 1.6, 0.35), (16.8, 13.6, 60, 1.5, 0.33)], find="herbs"), p("w/basket_b", 16.6, 13.5, 0, 1.5), p("w/sack_b", 3.4, 9.9, 0, 1.3, find="seeds"),
      scatter("root_cellar", ["moss_patch_0", "moss_patch_1"], 8, ".", y=0.012), scatter("root_cellar", ["r/pebble", "s/scrap_straw"], 26, ".", 2, (0.8, 1.2)), scatter("root_cellar", ["r/mushroom"], 7, ",", 3, (0.9, 1.4)), scatter("root_cellar", STRAW, 7, ".", 4, (0.7, 0.9), 0.012),
      p("r/life_yard_plough", 11.9, 1.42, 0, 0.85, find="ironwork", trip=True),
      lamps=[(12.6, 8.4, 1.2, WARM, 2.6, 6.5), (3.0, 6.5, 2.0, DAY, 1.0, 5.0), (21.5, 6.5, 2.0, DAY, 1.6, 6.0), (17.0, 2.6, 2.0, WARM, 0.9, 5.0), (6.0, 12.6, 2.0, WARM, 0.8, 5.0)],
      finds=dict(look=(6.8, 5.3), jars=(16.0, 2.0), sacks=(13.0, 10.3), tunnel=(21.6, 1.7), herbs=(16.6, 13.0), seeds=(3.4, 10.2), ironwork=(12.5, 1.6)), tidy=True)


def low_walls(*runs):
    """Field wall over whole squares: (x, z, squares, turn), from the middle of its first square's outer edge."""
    out = []
    for x, z, n, turn in runs:
        while n > 0:
            w = 3 if n == 3 else min(n, 2); mid = w / 2
            out += wall((x + mid, z + .5, 0, (w * .415, .95, .5)) if turn == 0 else (x + .5, z + mid, 90, (w * .415, .95, .5)))
            n -= w; x, z = (x + w, z) if turn == 0 else (x, z + w)
    return out


def stone_wall(*runs):
    """Field wall without a gap over whole squares: (x, z, squares, turn), from the middle of its first square's outer edge."""
    out = []
    for x, z, n, turn in runs:
        w = n / math.ceil(n / 2); size = (w * .43, 1.05, .42)
        for i in range(math.ceil(n / 2)):
            at = (i + .5) * w
            out.append(p("r/life_field_wall_a", x + at, z + .5, 0, size) if turn == 0 else p("r/life_field_wall_a", x + .5, z + at, 90, size))
    return out


dress("farm_lane",
      low_walls((1, 2, 4, 0), (10, 2, 4, 0)), p("r/life_log_pile", 14.0, 10.0, 0, 0.92), p("r/life_gate_leaf", 3.6, 8.9, 24, 1.0, 0.02), p("r/life_yard_chop", 16.0, 11.6, 0, 0.55),
      many("r/life_ruts_a", [(7.4, 4.2, 0, 1.0, 0.012), (6.6, 10.4, 6, 1.0, 0.012), (11.4, 6.5, 90, 1.0, 0.012), (3.6, 6.4, 88, 1.0, 0.012)]), many("s/scrap_bark", [(12.6, 11.6, 0, 2.2), (15.4, 9.2, 60, 2.2)]),
      along("farm_lane", TALL, (1.0, 1.8, 5.0, 1.8, 7), (10.0, 1.8, 14.0, 1.8, 7), (1.0, 3.4, 5.0, 3.4, 6), (10.0, 3.4, 14.0, 3.4, 6), (12.6, 9.0, 12.6, 11.2, 4)), along("farm_lane", NETTLE, (1.2, 3.5, 3.6, 3.5, 2)),
      beds("farm_lane", TALL, (16.0, 3.6, 7, 0.9, 1.0), (2.0, 11.6, 8, 1.2, 0.8), (11.0, 12.0, 6, 1.2, 0.6), (-2.0, 3.0, 8, 0.9, 1.6), (20.0, 10.0, 8, 0.9, 1.8), (12.0, -2.0, 8, 2.0, 0.8)),
      flowers("farm_lane", (3, 10, 3, 0.66, 0.46), (15.6, 1.6, 2, 0.53, 0.33), (10.4, 9.4, 2, 0.53, 0.4)), beds("farm_lane", BRAMBLE, (-1.6, 9.6, 3, 0.6, 0.9)),
      field("farm_lane", 9.5, 16.0, 8.0, 3), fence((-0.8, 1.6, 88, "b"), (18.8, 2.4, 92, "a"), (12.4, 15.0, 3, "a")), scatter("farm_lane", ["r/pebble"], 14, ":", 3),
      lamps=[], finds=dict(look=(3.8, 9.0), wall=(4.8, 3.4), logs=(14.0, 11.2)))

dress("pigsty",
      stone_wall((1, 1, 7, 0), (1, 2, 3, 90), (7, 2, 3, 90), (1, 5, 4, 0), (6, 5, 2, 0), (10, 10, 2, 0), (13, 10, 4, 0), (10, 11, 2, 90), (16, 11, 2, 90), (10, 13, 7, 0)), p("r/life_yard_leanto", 3.0, 3.0, 90, 0.78),
      p("r/life_trough", 15.0, 4.5, 0, 0.93), p("w/barrel_a", 14.5, 3.5, 0, 1.05), p("w/barrel_b", 15.45, 3.5, 40, 1.0), p("r/life_barn_hay_b", 2.0, 12.0, 0, 0.98),
      p("r/life_wallow", 5.4, 3.7, 90, 0.78, 0.02), p("r/life_wallow", 13.6, 12.0, 0, 0.86, 0.02), many("r/life_yard_damp_a", [(4.6, 3.6, 40, 1.0, 0.01), (13.4, 11.9, 0, 1.2, 0.01), (5.5, 5.9, 90, 0.7, 0.01), (15.0, 5.6, 90, 0.8, 0.01)]), many("dug", [(4.0, 4.4, 0, 0.8, 0.014), (12.4, 10.6, 90, 0.7, 0.014)]),
      many(STRAW[0], [(3.6, 4.3, 20, 0.8, 0.016), (12.0, 11.8, 90, 0.8, 0.013)]), many(STRAW[1], [(14.9, 12.3, 30, 0.8, 0.013), (9.0, 13.6, 60, 0.7, 0.013)]),
      p("w/bucket", 13.1, 5.2, 20, 1.2), many("w/mud_track", [(3.3, 5.7, 0, 0.8, 0.012), (12.6, 9.4, 0, 0.8, 0.012)]), many("r/life_ruts_a", [(9.9, 4.4, 0, 1.0, 0.012), (6.6, 7.6, 90, 1.0, 0.012)]),
      many("r/life_nettle_b", [(8.2, 1.6, 0, 0.85), (8.0, 2.2, 70, 0.75)], find="herbs"), p("r/life_crop_turnip_4", 3.0, 10.4, 20, 0.9, find="seeds"), p("r/life_crop_turnip_3", 2.2, 11.0, 60, 0.8), p("w/horseshoe_heap", 16.6, 2.2, 0, 1.1, find="ironwork", trip=True),
      along("pigsty", TALL, (1.0, 0.7, 7.0, 0.7, 9), (0.6, 1.4, 0.6, 5.0, 5), (10.0, 14.4, 17.0, 14.4, 9), (17.4, 10.4, 17.4, 13.6, 5)), along("pigsty", NETTLE, (0.5, 1.4, 0.5, 4.6, 3)),
      beds("pigsty", TALL, (4.4, 13.0, 8, 1.2, 0.8), (4.4, 9.6, 6, 1.0, 0.5), (14.0, 1.0, 7, 1.4, 0.5), (-2.0, 4.0, 8, 0.9, 1.8), (20.0, 3.0, 8, 0.9, 1.6), (13.0, 17.0, 8, 2.2, 0.8)), flowers("pigsty", (4.6, 12, 3, 0.66, 0.46), (16, 9.4, 2, 0.4, 0.2)),
      fence((-0.8, 11.6, 88, "a"), (14.6, 16.0, 2, "b"), (18.9, 12.0, 90, "b")), scatter("pigsty", ["r/pebble", "s/scrap_straw"], 18, ":", 3, (0.9, 1.4)),
      lamps=[], finds=dict(look=(14.6, 5.0), straw=(3.4, 4.6), barrel=(15.6, 3.1), herbs=(8.2, 2.0), seeds=(3.0, 10.6), ironwork=(16.6, 2.5)))

dress("hay_meadow",
      many("r/life_barn_hay_a", [(5.0, 4.0, 0, 0.84), (15.0, 4.0, 90, 0.84), (10.0, 8.0, 180, 0.84), (7.0, 12.0, 270, 0.84), (16.0, 13.0, 30, 0.8)]), many("r/life_barn_hay_c", [(12.0, 9.3, 40, 0.7), (4.0, 12.6, 90, 0.7)]), many("stook", [(8.5, 2.5, 0, 0.9), (13.5, 11.5, 60, 0.9), (17.5, 10.5, 20, 0.85)]),
      p("w/handcart", 11.6, 4.4, 24, 0.9), many("w/rakes", [(10.0, 6.95, 0, 0.72), (15.2, 5.15, 180, 0.7)]), p("w/basket_a", 8.6, 9.15, 0, 1.5),
      many(STRAW[0], [(5.6, 5.6, 0, 1.0, 0.01), (10.6, 9.6, 60, 1.0, 0.01), (15.6, 5.8, 130, 1.0, 0.01), (7.2, 13.8, 20, 1.0, 0.01), (14.4, 13.6, 90, 1.0, 0.01)]), many(STRAW[1], [(3.6, 4.4, 40, 0.9, 0.01), (12.0, 7.4, 0, 0.9, 0.01), (5.2, 11.4, 80, 0.9, 0.01)]),
      many("r/life_wild_herb", [(3.2, 13.6, 0, 1.0), (3.6, 13.9, 80, 0.9)], find="herbs"), p("w/basket_b", 17.6, 3.0, 0, 1.4, find="seeds"), p("broken_axle", 12.7, 13.3, 20, 1.0, find="ironwork", trip=True),
      along("hay_meadow", TALL, (3.8, 5.3, 6.2, 5.3, 4), (13.8, 2.7, 16.2, 2.7, 5), (5.8, 13.3, 8.2, 13.3, 4)),
      beds("hay_meadow", TALL, (2.0, 2.0, 9, 1.2, 0.9), (8.6, 5.0, 8, 1.2, 0.7), (18.4, 5.0, 8, 0.8, 1.2), (12.4, 1.4, 6, 1.0, 0.5), (2.4, 11.0, 8, 1.2, 0.8), (11.0, 11.4, 9, 1.4, 0.8), (18.6, 13.4, 6, 0.7, 1.0), (-2.2, 6.0, 8, 0.9, 2.2), (22.0, 9.0, 8, 0.9, 2.2), (6.0, 18.0, 8, 2.4, 0.8)),
      flowers("hay_meadow", (6.4, 7.6, 3, 0.79, 0.53), (13.4, 6.4, 3, 0.79, 0.46), (9.6, 13.6, 3, 0.79, 0.46), (17.4, 1.8, 2, 0.59, 0.33), (4.4, 9.4, 2, 0.59, 0.26)),
      fence((4.0, -1.0, 3, "a"), (16.0, -1.1, -3, "b"), (3.4, 17.0, 2, "b"), (16.4, 17.0, -4, "a"), (21.0, 12.8, 88, "a")), along("hay_meadow", TALL, (0.0, -1.0, 7.0, -1.0, 8), (13.0, 17.0, 20.0, 17.0, 8)),
      lamps=[], finds=dict(look=(10.0, 9.2), cart=(11.8, 5.0), stack=(12.0, 9.6), herbs=(3.4, 13.8), seeds=(17.6, 3.2), ironwork=(12.6, 13.6)))

dress("byre", rough("byre", "r/life_barn_hay_c", (0.78, 0.5, 0.78)),
      many("r/life_barn_post", [(4.5, 4.5), (13.5, 4.5), (4.5, 9.5), (13.5, 9.5)]), many("r/life_barn_stall_a", [(3.5, 2.5, 90), (14.5, 11.0, 90, (0.66, 1, 1))]), many("r/life_barn_stall_b", [(14.5, 2.5, 90), (3.5, 11.5, 90)]),
      p("r/life_barn_hay_b", 8.0, 7.0, 0, 0.98), p("r/life_barn_hay_c", 1.9, 2.0, 40, 0.85), p("r/life_barn_hay_c", 16.0, 1.9, 120, 0.85), p("stook", 5.5, 1.5, 0, 0.9), p("w/sack_a", 12.85, 1.7, 20, 1.2), p("w/sack_b", 13.2, 1.7, 80, 1.2),
      p("harness_rail", 1.22, 10.2, 90), p("w/tool_rack", 5.4, 1.06, 0, 0.8, 0.2), p("w/rakes", 11.6, 1.0, 0, 0.75), p("w/crate_a", 5.5, 12.4, 10, 1.2), many("w/low_stool", [(6.2, 11.0, 0, 1.2), (12.3, 3.4, 40, 1.2)]), p("w/bucket", 6.95, 11.4, 0, 1.2), p("w/bucket", 11.9, 4.0, 60, 1.1),
      scatter("byre", STRAW, 14, ",", 1, (0.8, 1.1), 0.01), scatter("byre", STRAW, 9, ".", 2, (0.7, 1.0), 0.01), scatter("byre", ["s/scrap_straw", "r/pebble"], 18, ".", 3, (0.9, 1.4)), many("w/mud_track", [(4.4, 6.4, 90, 0.9, 0.012), (11.0, 7.4, 88, 0.9, 0.012)]),
      many("w/herb_bundle_b", [(16.2, 11.6, 0, 1.5, 0.06), (16.5, 11.9, 60, 1.4, 0.06)], find="herbs"), p("w/sack_b", 2.0, 11.9, 20, 1.3, find="seeds"), p("w/iron_bars", 10.6, 11.9, 8, 0.9, find="ironwork", trip=True),
      lamps=[(8.5, 1.6, 2.0, SUN, 1.8, 6.5), (8.5, 12.4, 2.0, SUN, 1.6, 6.0), (1.6, 6.5, 1.8, SUN, 1.8, 6.0), (16.4, 6.5, 1.8, SUN, 1.8, 6.0), (8.6, 6.6, 2.8, SUN, 1.2, 7.0)],
      finds=dict(look=(3.9, 3.6), hay=(8.0, 8.2), crate=(5.8, 12.2), herbs=(16.2, 11.8), seeds=(2.2, 11.9), ironwork=(10.6, 12.1)), tidy=True)

dress("walled_garden",
      stone_wall((3, 3, 10, 0), (3, 4, 2, 90), (3, 8, 2, 90), (12, 4, 6, 90), (3, 10, 4, 0), (9, 10, 4, 0)), many("r/rock", [(3.4, 6.3, 20, 0.8), (3.7, 7.7, 80, 0.7), (7.3, 10.4, 40, 0.7)]),
      p("r/life_apple_a", 6.0, 8.0, 0, 0.9), p("r/life_bench", 10.6, 4.6, 0, 0.85), many("r/life_windfalls", [(7.6, 8.8, 0, 0.9, 0.01), (4.8, 9.2, 80, 0.8, 0.01)]),
      many("r/life_wild_herb", [(4.7, 4.6, 0, 1.0), (5.7, 4.7, 70, 0.95), (6.8, 4.5, 140, 1.0), (7.9, 4.6, 30, 0.9), (11.4, 6.2, 200, 1.0), (11.5, 7.3, 60, 0.9), (11.4, 8.4, 110, 1.0), (10.2, 9.4, 10, 0.9)]), many("r/life_wild_leek", [(4.5, 5.5, 0, 1.0), (9.3, 9.4, 60, 1.0)]), p("w/basket_a", 9.2, 7.6, 20, 1.4), p("w/bucket", 4.6, 6.0, 40, 1.1),
      beds("walled_garden", TALL, (8.0, 2.4, 7, 2.6, 0.3), (1.8, 9.6, 6, 0.6, 1.2), (13.8, 4.2, 6, 0.6, 1.0), (11.0, 11.8, 7, 1.6, 0.4)), flowers("walled_garden", (8.8, 5.6, 3, 0.59, 0.26), (10.2, 8.4, 2, 0.46, 0.26), (4.8, 1.6, 2, 0.53, 0.2)), beds("walled_garden", BRAMBLE, (-1.4, 2.0, 5, 0.6, 1.2), (17.4, 3.0, 5, 0.6, 1.2), (2.6, -1.4, 5, 1.2, 0.5), (12.6, -1.4, 5, 1.2, 0.5), (-1.4, 11.8, 4, 0.6, 1.0)),
      lamps=[], finds=dict(look=(6.4, 9.4), bed=(5.2, 5.0), bench=(10.6, 5.2)))
