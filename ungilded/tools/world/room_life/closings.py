"""Writes assets/rooms/closing_<biome>.tres, what fills an exit nobody can use in an open-air room (scripts/terrain/rooms/ClosedExits.cs).

    python tools/world/room_life/closings.py

x runs along the exit from its middle, z from the middle of its squares into the room. A piece farther along than half the exit is left out, so
each set is laid for an exit five squares wide and has its largest piece in the middle."""
import dress
from dress import p

SETS = {
    # A fallen trunk in a thicket.
    "forest": [p("r/life_log_old", 0, .12, 9, (1.35, 1.5, 1.6)), p("r/life_bramble_b", -.75, -.2, 40, 1.05), p("r/life_bramble_b", .85, -.25, 200, 1.1), p("r/bush", .1, -.75, 70, .95),
               p("r/bush", -1.55, -.15, 10, .9), p("r/bush", 1.6, -.2, 140, .95), p("r/life_bramble_a", -1.3, .2, 300, .9), p("r/life_bramble_a", 1.25, .22, 80, .85), p("r/bush", -1.0, -1.15, 220, 1.0),
               p("r/bush", .98, -1.2, 300, 1.05), p("r/bush", 2.3, -.3, 30, .85), p("r/bush", -2.3, -.25, 160, .85), p("r/life_fern_a", .45, .42, 20, .8), p("r/life_fern_b", -.5, .45, 110, .9)],
    "desert": [p("r/rooms_desert_rock_a", 0, -.05, 15, (1.75, 1.9, 1.5)), p("r/rooms_desert_rock_b", -.95, .02, 80, (1.5, 1.9, 1.5)), p("r/rooms_desert_rock_a", .98, -.08, 200, (1.45, 1.45, 1.4)),
               p("r/rooms_desert_rock_a", -.5, -.85, 120, (1.7, 2.1, 1.6)), p("r/rooms_desert_rock_b", .6, -.8, 250, (1.8, 2.2, 1.6)), p("r/rooms_desert_rock_a", -1.75, -.1, 310, (1.6, 1.7, 1.5)),
               p("r/rooms_desert_rock_b", 1.85, -.02, 20, (1.7, 2.0, 1.6)), p("r/rooms_desert_rock_a", 1.5, -.9, 60, 1.6), p("r/rooms_desert_rock_b", -1.45, -.95, 170, 1.9), p("r/rooms_desert_rock_b", 2.45, -.1, 100, 1.5),
               p("r/rooms_desert_rock_b", -2.45, -.1, 220, 1.5), p("r/rooms_desert_stone_a", .5, .5, 30, 1.2), p("r/rooms_desert_stone_a", -.45, .52, 130, 1.0), p("r/rooms_desert_stone_b", .9, .55, 0, 1.3),
               p("r/rooms_desert_stone_b", -.9, .58, 200, 1.2)],
    # Boulders under snow, with a drift along their foot.
    "snow": [p("r/rooms_snow_rock_b", 0, -.1, 10, (1.7, 1.25, 1.35)), p("r/rooms_snow_rock_a", -.92, 0, 70, (1.4, 1.6, 1.35)), p("r/rooms_snow_rock_c", .95, .02, 200, (1.45, 1.6, 1.4)), p("r/rooms_snow_rock_c", -.5, -.8, 120, (1.7, 1.9, 1.6)),
             p("r/rooms_snow_rock_a", .6, -.85, 290, (1.8, 2.0, 1.6)), p("r/rooms_snow_rock_b", 1.8, -.1, 150, (1.4, 1.2, 1.35)), p("r/rooms_snow_rock_b", -1.8, -.1, 240, (1.5, 1.15, 1.35)), p("r/rooms_snow_rock_a", -1.5, -.85, 30, 1.6),
             p("r/rooms_snow_rock_c", 1.6, -.85, 80, 1.6), p("r/rooms_snow_rock_a", 2.45, 0, 300, 1.2), p("r/rooms_snow_rock_c", -2.45, 0, 20, 1.2),
             p("r/rooms_drift_b", .1, .3, 0, (2.6, 3.2, .9)), p("r/rooms_drift_b", -.95, .32, 10, (2.2, 2.8, .8)), p("r/rooms_drift_b", .98, .32, 350, (2.2, 3, .8)), p("r/rooms_drift_b", 1.9, .3, 0, (2, 2.6, .8)), p("r/rooms_drift_b", -1.9, .3, 0, (2, 2.8, .8))],
    "swamp": [p("r/life_reed_c", 0, -.05, 20, .95), p("r/life_reed_c", -.9, -.1, 140, .9), p("r/life_reed_c", .92, -.08, 250, .95), p("r/life_reed_a", -.45, -.6, 60, 1.05), p("r/life_reed_a", .5, -.65, 200, 1.1),
              p("r/life_reed_b", -.45, .15, 300, .95), p("r/life_reed_b", .48, .18, 80, .9), p("r/rooms_swamp_rock", -.98, .12, 40, .75), p("r/life_rush_a", .1, .42, 0, .9), p("r/life_rush_b", .95, .42, 130, 1.0),
              p("r/life_reed_c", -1.8, -.1, 40, .95), p("r/life_reed_c", 1.8, -.1, 170, .95), p("r/life_reed_a", -1.4, -.6, 230, 1.0), p("r/life_reed_a", 1.45, -.6, 320, 1.0), p("r/life_reed_b", 1.4, .15, 210, .9),
              p("r/life_reed_b", -1.42, .16, 10, .95), p("r/life_reed_a", 2.42, -.05, 100, .95), p("r/life_reed_a", -2.42, -.05, 280, .95)],
}

# The farm's hedges are the wood's.
SETS["farm"] = SETS["forest"]


def write(biome, pieces):
    groups = {}
    for piece in pieces: groups.setdefault(piece["model"], []).append(piece)
    ext = ['[ext_resource type="Script" path="res://scripts/terrain/rooms/RoomDressing.cs" id="d"]', '[ext_resource type="Script" path="res://scripts/terrain/rooms/RoomPieces.cs" id="p"]']
    ext += [f'[ext_resource type="ArrayMesh" path="res://{dress.path(model)}" id="m{i}"]' for i, model in enumerate(groups)]
    subs = []
    for i, (model, of) in enumerate(groups.items()):
        places = ", ".join("Transform3D(" + ", ".join(dress.num(v) for v in dress.basis(o["turn"], dress.scale(o), 0) + [o["x"], o["y"], o["z"]]) + ")" for o in of)
        subs += [f'[sub_resource type="Resource" id="s{i}"]', 'script = ExtResource("p")', f'Mesh = ExtResource("m{i}")', f"Places = Array[Transform3D]([{places}])", ""]
    text = ['[gd_resource type="Resource" script_class="RoomDressing" format=3]', "", *ext, "", *subs, "[resource]", 'script = ExtResource("d")',
            'Pieces = Array[ExtResource("p")]([' + ", ".join(f'SubResource("s{i}")' for i in range(len(groups))) + "])", ""]
    (dress.OUT / f"closing_{biome}.tres").write_text("\n".join(text), encoding="utf-8", newline="\n")
    print(f"closing_{biome}: {len(pieces)} pieces of {len(groups)} models")


if __name__ == "__main__":
    for biome, pieces in SETS.items(): write(biome, pieces)
