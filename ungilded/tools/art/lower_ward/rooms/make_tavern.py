"""Write the tavern room and its store as walking maps, from the models of the tavern cutscene:
scenes/world/landmarks/tavern_room.tscn and store_room.tscn, and the pictures assets/world/screens/w2_tavern.txt and w5_store.txt.
The maps' own landmark scenes, w2_tavern.tscn and w5_store.tscn, hold a room each and the people beside it. This script leaves those two alone.
The places come from scenes/story/cutscene/rooms/tavern_room.tscn and back_room.tscn, which this script only copies by hand. split_story_rooms.gd cuts the walls.

    python tools/art/lower_ward/rooms/make_tavern.py
"""
import re

import make_scenes as m
from make_scenes import N, W, E, T, ROOT

DAY, LAMP, FIRE = (0.80, 0.84, 0.90), (1, 0.773, 0.549), (1, 0.545, 0.275)
CUT = "../room_cuts/rooms_rooms_"
TAVERN = {
    "root": "Tavern", "size": (10, 8), "ambient": (0.68, 0.63, 0.58, 1.05), "not_on_people": ["DoorBeam", "WindowBeam"],
    "rows": [" A,,      ",
             ",,,,,,,,, ",
             "C,,,      ",
             ",,,,,,,,  ",
             "B,,,,,    ",
             ",,,,,,    ",
             "   ,,,,,,,",
             "   ,,,   ,"],
    "things": [
        ("tavern_in_floor", ".", (0, 0, 0)), ("tavern_in_north", N, (0, 0, 0)), ("tavern_in_west", W, (0, 0, 0)), ("tavern_in_east", E, (0, 0, 0)), ("tavern_in_beams", N, (0, 0, 0)),
        ("story/tavern_door_frame", N, (1.7, 0, 0)), ("story/tavern_door_arch", N, (1.0, 0, -0.02), 100), ("story/tavern_door_arch", N, (2.4, 0, -0.02), 180), ("story/tavern_door", W, (-0.02, 0, 5.3), 90),
        ("story/tavern_window", N, (3.5, 0.84375, 0)), ("story/tavern_bar", T, (6.8, 0, 2.3)), ("story/tavern_shelf", N, (5.6, 0, 0.02)), ("story/tavern_shelf", N, (7.75, 0, 0.02)), ("story/tavern_hearth", E, (10, 0, 4.6)),
        ("story/tavern_table", T, (7.9, 0, 4.8), -3), ("story/tavern_bench", T, (7.9, 0, 4.2), 2), ("story/tavern_bench", T, (7.95, 0, 5.42), -5), ("story/tavern_table", T, (1.55, 0, 6.9), 7), ("story/tavern_bench", T, (1.5, 0, 6.3), 4),
        ("story/tavern_stool", T, (1.95, 0, 7.62)), ("story/tavern_stool", T, (6.81, 0, 4.8)), ("story/tavern_stool", T, (8.99, 0, 4.85)), ("story/tavern_barrel_table", T, (7.5, 0, 7.2)), ("story/tavern_stool", T, (6.85, 0, 7.35)), ("story/tavern_stool", T, (8.1, 0, 7.0)),
        ("story/tavern_stool", T, (8, 0, 2.98)), ("story/tavern_stool", T, (8.6, 0, 3)), (CUT + "barrel_stack", T, (9.4, 0, 1)), (CUT + "crate", T, (0.45, 0, 7.55), 12), (CUT + "barrel", T, (5.2, 0, 0.45)),
        ("story/tavern_lantern", N, (3.7, 2.55, 2.55)), ("story/tavern_lantern", N, (7.2, 2.55, 2.55)), ("story/tavern_lantern_short", N, (4.5, 2.51, 4.7)),
        ("story/candle", T, (4.95, 0.68, 2.45)), ("story/candle", T, (7.62, 0.5, 7.24)), ("story/bottle", T, (5.99, 0.68, 2.04)), ("story/tankard", T, (6.05, 0.68, 2.19), 90), ("story/tankard", T, (1.6, 0.5, 6.72)),
    ],
    # By day the household's things lie about.
    "items": [
        ("loaf", "Bread", T, (5.42, 0.68, 2.5), 10), ("bowl_set", "Bowls", T, (8.1, 0.5, 4.75), 20), ("basket_a", "Basket", T, (8.5, 0.68, 2.25), 15), ("mug_a", "Mug", T, (7.5, 0.5, 4.9), 40), ("broom", "Broom", W, (0.12, 0, 3.6), 90, 9),
        ("onion_string", "Onions", N, (9.0, 2.0, 0.12)), ("herb_bundle_a", "Herbs", N, (6.65, 2.0, 0.12)), ("sack_a", "Sack1", T, (0.4, 0, 6.0), 20), ("wood_stack", "Wood", T, (9.55, 0, 6.35), -90), ("ladle_bucket", "Bucket", T, (9.0, 0, 0.35), 30),
        ("rope_coil", "Rope", W, (0.02, 1.5, 6.6), 90), ("pegs_clothes", "Pegs", W, (0.02, 1.5, 3.7), 90), ("kettle", "Kettle", T, (5.2, 0.62, 0.45), 40),
    ],
    "ladder": (0.03, 0, 2.5),
    "lights": [
        ("DoorBeam", ".", (1.7, 2.3, -1.7), DAY, 24, 9, True, (1.75, 0, 2.6), 34), ("DoorGlow", ".", (1.7, 1.3, 1.0), DAY, 2.4, 5.5, False), ("WindowBeam", ".", (3.5, 2.4, -1.4), DAY, 16, 8, False, (3.7, 0, 2.4), 24), ("WindowGlow", ".", (3.5, 1.2, 0.7), DAY, 1.6, 4.0, False),
        ("Lamp1", ".", (2.9, 2.0, 2.85), LAMP, 0.6, 6, False), ("Lamp2", ".", (7.2, 2.0, 2.85), LAMP, 0.9, 6, True), ("Lamp3", ".", (4.5, 1.98, 4.7), LAMP, 1.3, 5.5, True), ("Fire", ".", (9, 0.6, 4.6), FIRE, 2.4, 5.5, True), ("BarrelCandle", ".", (7.62, 0.95, 7.2), LAMP, 1.0, 3.4, False),
    ],
}
STORE = {
    "root": "Store", "size": (6.5, 7), "ambient": (0.55, 0.55, 0.6, 0.85),
    "rows": [" A,   ",
             ",,,   ",
             ",,,,, ",
             ",,,,, ",
             "  ,,, ",
             "  ,,  "],
    "things": [
        ("store_in_floor", ".", (0, 0, 0)), ("store_in_north", N, (0, 0, 0)), ("store_in_west", W, (0, 0, 0)), ("store_in_east", E, (0, 0, 0)), ("store_in_beams", N, (0, 0, 0)),
        ("story/store_shelf", N, (5.55, 0, 0.12)), ("story/tavern_barrel_table", T, (4.6, 0, 1.6)), ("story/candle", T, (4.72, 0.51, 1.8)), (CUT + "barrel_stack", T, (0.7, 0, 4.7), 90), (CUT + "sacks", T, (5.7, 0, 3.3), -70), (CUT + "crate", T, (3, 0, 0.6), 6), (CUT + "barrel", T, (5.9, 0, 2.2)),
        ("crate_a", T, (5.6, 0, 5.2), -80), ("crate_b", T, (5.6, 0.42, 5.2), -96), ("crate_c", T, (4.7, 0, 6.3), 4), ("barrel", T, (1.0, 0, 6.2), 20), ("barrel", T, (1.7, 0, 6.35), 50),
    ],
    "items": [
        ("sack_a", "Sack1", T, (2.6, 0, 6.4), 10), ("sack_b", "Sack2", T, (3.3, 0, 6.35), -30), ("onion_string", "Onions", N, (2.6, 1.9, 0.12)), ("onion_string", "Onions2", N, (2.95, 1.9, 0.12), 30), ("herb_bundle_b", "Herbs", N, (3.4, 1.9, 0.12)), ("basket_b", "Basket", T, (4.7, 0.36, 6.3), 10),
        ("rope_coil", "Rope", W, (0.02, 1.4, 2.6), 90), ("broom", "Broom", W, (0.12, 0, 3.3), 90, 9), ("jar_a", "Jar", T, (4.35, 0.51, 1.5)),
    ],
    "lights": [("Candle", ".", (4.7, 1.05, 1.85), (1, 0.69, 0.369), 2.4, 6.5, True), ("Doorway", ".", (1.35, 1.5, 0.3), (1, 0.70, 0.42), 1.6, 4.0, False), ("Bounce", ".", (3.2, 0.6, 3.6), (0.851, 0.565, 0.345), 0.6, 3.0, False)],
}


def write(name, room, note):
    m.write(name, room, note)
    p = ROOT / "scenes/world/landmarks" / name
    s = p.read_text(encoding="utf-8").replace("scenery/ward/../room_cuts/", "room_cuts/").replace("scenery/../room_cuts/", "room_cuts/")
    # A model outside the ward's folder brings its path into its node's name.
    s = re.sub(r'\[node name="([^"]*[/.][^"]*)"', lambda n: '[node name="%s"' % re.sub(r"\W|^.*/", "", n[1]), s)
    # The ceiling beams open round whoever of the party they hide.
    s = s.replace('[node name="TavernInBeams" type="MeshInstance3D" parent="wall_n"]', '[node name="TavernInBeams" type="MeshInstance3D" parent="wall_n" groups=["overhead_part"]]')
    if "ladder" in room:
        ext = "".join('[ext_resource type="PackedScene" path="res://assets/models/props/%s.glb" id="%s"]\n' % (l, l) for l in ("ladder", "ladder_top"))
        s = s.replace("[ext_resource", ext + "[ext_resource", 1)
        x, y, z = room["ladder"]
        s += "".join('\n[node name="%s" parent="%s" instance=ExtResource("%s")]\ntransform = %s\n' % (l.title(), W, l, m.place((x, y + up, z), 90)) for l, up in (("ladder", 0), ("ladder_top", 1.7)))
    p.write_text(s, encoding="utf-8", newline="\n")


def picture(name, room, floor, exits):
    (ROOT / "assets/world/screens" / (name + ".txt")).write_text("screen: %s\nbiome: ward\nseed: 72018\nstart: A\nfloor: %d\n%s\n\n%s\n" % (name, floor, "\n".join(exits), "\n".join(room["rows"])), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    write("tavern_room.tscn", TAVERN, "; The Father's tavern by day, as a walking map. Written by tools/art/lower_ward/rooms/make_tavern.py: change the table there.\n")
    write("store_room.tscn", STORE, "; The tavern's back room, as a walking map. Written by tools/art/lower_ward/rooms/make_tavern.py: change the table there.\n")
    picture("w2_tavern", TAVERN, 2, ["exit: A -> w1_ward:A door n", "exit: B -> w5_store:A door w", "exit: C -> w4_loft:A hatch w"])
    picture("w5_store", STORE, 5, ["exit: A -> w2_tavern:B door n"])
