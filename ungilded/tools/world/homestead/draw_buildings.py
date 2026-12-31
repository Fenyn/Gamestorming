"""Writes the steps of the homestead's buildings into scenes/homestead/buildings/, one scene for each. A scene lies on the map as it
is: its origin is the map's north-west corner, 1 m a tile, +X east, +Z south. The models come from tools/art/homestead/build_houses.gd.
  python tools/world/homestead/draw_buildings.py"""
import math
import os

import draw_farm as farm
import draw_homestead as home

OUT = os.path.join(home.ROOT, "scenes", "homestead", "buildings")
HOUSE = "*homestead/"
ACROSS = math.pi / 2


class Stage(home.Yard):
    def __init__(self):
        super().__init__([["."] * home.W for _ in range(home.H)])
        self.group, self.lists, self.opens = ".", {"Places": [], "Beds": [], "Night": [], "Ready": []}, []

    def last(self):
        return self.nodes[-1].split('"')[1]

    def house(self, k, x, z, lit=False, yaw=0.0):
        """A building that opens round whoever stands behind it."""
        self.put(HOUSE + k, x, z, yaw)
        self.nodes[-1] = self.nodes[-1].replace(' parent="."]', ' parent="." groups=["overhead_part"]]', 1)
        name = self.last()
        if lit:
            self.put(HOUSE + k + "_lit", x, z, yaw)
            self.lists["Night"].append(self.last())
        return name

    def lamp(self, x, y, z, energy=1.6, reach=5.0):
        """Light that falls out of a door or a window after dark."""
        n = self.name("glow")
        self.nodes.append(f'[node name="{n}" type="OmniLight3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {y}, {z})\n'
                          f"light_color = Color(1, 0.74, 0.42, 1)\nlight_energy = {energy}\nomni_range = {reach}\nomni_attenuation = 1.4\n")
        self.lists["Night"].append(n)

    def place(self, name, use, verb, x, z, reach, height, thing, project=""):
        self.ext["res://scripts/homestead/FarmPlace.cs"] = ("Script", "place")
        links = ' node_paths=PackedStringArray("Things")' if thing else ""
        self.nodes.append(f'[node name="{name}" type="Node3D" parent="."{links}]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})\nscript = ExtResource("place")\n'
                          f'Use = {["fill", "sleep", "plan", "cook", "trade", "collect", "forge", "fell", "gate", "chest", "store"].index(use)}\nVerb = "{verb}"\nReach = {reach}\nWordHeight = {height}\n'
                          + (f'Project = "{project}"\n' if project else "") + (f'Things = [NodePath("../{thing}")]\n' if thing else ""))
        self.lists["Places"].append(name)

    def wake(self, spots):
        for i, (x, z) in enumerate(spots):
            self.nodes.append(f'[node name="Wake{i + 1}" type="Marker3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})\n')
            self.lists["Beds"].append(f"Wake{i + 1}")

    def ready(self, first):
        """Everything put since the node with this number shows only while there is something to take."""
        self.lists["Ready"] += [n.split('"')[1] for n in self.nodes[first:] if 'type="MeshInstance3D"' in n]

    def keep(self, name, what):
        lists = {k: v for k, v in self.lists.items() if v}
        o = ["[gd_scene format=3]\n", f"; {what} Written by tools/world/homestead/draw_buildings.py; change that and run it again.\n",
             '[ext_resource type="Script" path="res://scripts/homestead/BuildingStage.cs" id="stage"]']
        o += [f'[ext_resource type="{t}" path="{p}" id="{i}"]' for p, (t, i) in self.ext.items()] + [""]
        for k, i in self.sub.items():
            o.append(f'[sub_resource type="BoxShape3D" id="{i}"]\nsize = Vector3({k[1]}, {k[2]}, {k[3]})\n' if k[0] == "box"
                     else f'[sub_resource type="CylinderShape3D" id="{i}"]\nradius = {k[1]}\nheight = {k[2]}\n')
        links = f' node_paths=PackedStringArray({", ".join(chr(34) + k + chr(34) for k in lists)})' if lists else ""
        o.append(f'[node name="{"".join(w.capitalize() for w in name.split("_"))}" type="Node3D"{links}]\nscript = ExtResource("stage")\n'
                 + "".join(f'{k} = [{", ".join(f"NodePath({chr(34)}{n}{chr(34)})" for n in v)}]\n' for k, v in lists.items()))
        with open(os.path.join(OUT, name + ".tscn"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(o + self.nodes).replace('parent="./', 'parent="'))
        print(name, len(self.nodes))


LOW, TALL, FERN, MEADOW = home.LOW, home.TALL, home.FERN, home.MEADOW


def frame_solids(s, x, z, w, d):
    """The foot walls of a half-built house. The way in is in the middle of the south side."""
    s.solid("north", x + w / 2, z, w, 0.4, 1.4)
    s.solid("west", x, z + d / 2, 0.4, d, 1.4)
    s.solid("east", x + w, z + d / 2, 0.4, d, 1.4)
    s.solid("south", x + w / 2, z + d + 0.5, w + 0.6, 1.3, 1.4)


def site(name, kind, x, z, w, d, heap, what):
    s = Stage()
    s.house("frame_" + kind, x, z)
    frame_solids(s, x, z, w, d)
    a, b = heap
    s.put(HOUSE + "lumber", a, b, 0.12)
    s.solid("lumber", a + 1.3, b + 0.5, 2.7, 1.1, 0.8, 0.12)
    s.put(HOUSE + "cut_stones", a + 3.2, b + 0.3, -0.2)
    s.solid("stones", a + 4.1, b + 0.6, 2.0, 0.9, 0.9, -0.2)
    s.put("*ward/ladder", x + w * 0.86, z + d + 1.25, math.pi, 1.15)
    s.put("*ward/bucket", a + 2.9, b + 1.2, 0.4)
    s.put("yard_straw_a", a + 1.6, b + 1.5, 0.4)
    s.keep(name, what)


# The farmhouse stands on the farm, the smithy in the quarry, the others in the camp.
BUNKHOUSE = (22.3, 8.3)
FARM = (BUNKHOUSE[0] + farm.HOUSE_SHIFT[0], BUNKHOUSE[1] + farm.HOUSE_SHIFT[1])
KITCHEN, SMITHY, POST = (36.4, 8.3), (29.5, 8.5), (5.7, 18.4)


def farmhouse(step, bunk=False):
    """The bunkhouse is the same house, with no bed of the player's."""
    s = Stage()
    x, z = BUNKHOUSE if bunk else FARM
    house = s.house(f"farmhouse_{step}", x, z, True)
    s.solid("house", x + 4.2, z + 2.7, 8.5, 5.5, 3.0)
    for px in (3.23, 5.17):
        s.solid("porch", x + px, z + 6.65, 0.12, 0, 2.0)
    s.scene("res://scenes/props/ward_smoke.tscn", "smoke", x + 6.9, z + 1.9, 7.4)
    s.lamp(x + 4.2, 1.7, z + 6.3)
    s.put("*ward/hand_lantern", x + 3.0, z + 6.1, 0.3, y=0.12)
    if not bunk:
        s.place("Door", "sleep", "Sleep", round(x + 4.2, 2), round(z + 5.9, 2), 1.3, 2.1, "")
        s.wake([(round(x + dx, 2), round(z + dz, 2)) for dx, dz in [(4.2, 6.6), (5.8, 6.9), (2.6, 6.9), (6.9, 6.5)]])
    s.put("*ward/barrel_a", x + 7.8, z + 5.95, 0.4)
    s.solid("barrel", x + 7.8, z + 5.95, 0.36, 0, 0.9)
    s.put("*ward/wood_stack", x + 9.0, z + 3.2, ACROSS)
    s.solid("wood", x + 9.0, z + 3.2, 0.6, 1.3, 0.9)
    for px in (1.4, 6.95):
        s.bed(["*flowers_mixed", "*flowers_red"], x + px, z + 5.85, 5, 1.3, 0.2, (0.9, 1.25))
        s.bed(LOW, x + px, z + 5.8, 4, 1.4, 0.2, (0.5, 0.7))
    s.bed(FERN, x + 8.8, z + 0.8, 3, 0.3, 0.8, (0.6, 0.8))
    if step == 2:
        s.solid("wing", x - 1.2, z + 3.05, 2.7, 4.4, 2.4)
        s.put("*ward/home_bench", x - 1.2, z + 5.6, 0.0)
        s.lamp(x - 1.6, 1.6, z + 5.8, 0.9, 3.0)
        s.bed(["*flowers_mixed"], x - 2.6, z + 5.7, 3, 0.4, 0.2, (0.9, 1.2))
    else:
        s.bed(TALL + FERN, x - 0.5, z + 3, 7, 0.3, 2.4, (0.6, 0.9))
    s.keep("bunkhouse_1" if bunk else f"farmhouse_{step}", "The bunkhouse." if bunk else f"The farmhouse, step {step}.")


def kitchen(step):
    s = Stage()
    x, z = KITCHEN
    s.house("kitchen", x, z, True)
    s.solid("house", x + 3.1, z + 2.7, 6.3, 5.5, 3.0)
    s.solid("chimney", x + 6.5, z + 2.55, 0.9, 1.7, 3.0)
    for px in (1.13, 2.67):
        s.solid("porch", x + px, z + 6.35, 0.12, 0, 2.0)
    s.scene("res://scenes/props/ward_smoke.tscn", "smoke", x + 6.4, z + 2.55, 6.7)
    s.lamp(x + 1.9, 1.6, z + 6.1)
    s.lamp(x + 4.35, 1.4, z + 6.0, 0.8, 3.0)
    s.place("Door", "cook", "Cook", round(x + 1.9, 2), round(z + 5.8, 2), 1.3, 2.0, "")
    s.put("*ward/barrel_b", x + 3.35, z + 5.85, 1.2)
    s.solid("barrel", x + 3.35, z + 5.85, 0.36, 0, 0.9)
    s.put("*ward/basket_a", x + 5.4, z + 5.8, 0.3)
    s.put("*ward/sack_a", x + 5.9, z + 5.75, 1.2)
    s.put("*ward/onion_string", x + 0.45, z + 5.52, 0.0, y=1.9)
    s.bed(["*flowers_mixed", "fern_a"], x - 0.3, z + 4.4, 5, 0.3, 1.5, (0.8, 1.1))
    s.bed(LOW, x + 4.4, z + 5.8, 4, 1.0, 0.2, (0.5, 0.7))
    if step == 2:
        # South of the chimney, its mouth to the yard.
        s.house("bread_oven", x + 6.5, z + 3.9)
        s.solid("oven", x + 7.6, z + 4.75, 2.3, 1.9, 2.0)
        s.lamp(x + 7.6, 1.3, z + 6.2, 1.1, 3.0)
        s.put("*ward/wood_stack", x + 9.3, z + 5.2, 0.1, 0.8)
        s.put("*ward/bread_board", x + 6.75, z + 5.35, 0.2, y=0.86)
    s.keep(f"kitchen_{step}", f"The kitchen, step {step}.")


def smithy():
    s = Stage()
    x, z = SMITHY
    s.house("smithy", x, z, True)
    s.solid("house", x + 3, z + 1.7, 6.1, 3.5, 3.0)
    # The whole of the lean-to: people work at its edge.
    s.solid("forge", x + 2.1, z + 4.55, 4.3, 2.4, 1.4)
    s.scene("res://scenes/props/ward_smoke.tscn", "smoke", x + 2.0, z + 1.5, 7.2)
    floor = 0.12
    s.put("*ward/small_forge", x + 2.0, z + 3.72, 0.0, y=floor)
    s.put("*ward/bellows", x + 3.45, z + 4.3, 0.2, y=floor)
    s.put("*ward/anvil", x + 2.1, z + 5.2, 0.5, 1.25, y=floor)
    s.put("*ward/quench_tub", x + 1.1, z + 5.1, 0.2, 1.15, y=floor)
    s.put("*ward/iron_plates", x + 0.45, z + 3.6, 0.0, y=floor)
    s.put("*ward/horseshoe_heap", x + 3.3, z + 5.3, 0.4, y=floor)
    s.put("*ward/tool_rack", x + 3.55, z + 3.43, 0.0, y=0.5)
    s.put("*ward/coal_bin", x - 0.75, z + 3.6, 0.0, 1.1)
    s.solid("coal", x - 0.75, z + 3.95, 1.1, 0.8, 0.6)
    s.put("*ward/grindstone", x + 4.9, z + 5.0, 0.4, 1.2)
    s.solid("grindstone", x + 4.9, z + 5.0, 0.8, 0.7, 0.8, 0.4)
    s.put("*ward/barrel_a", x + 6.0, z + 3.95, 0.7)
    s.solid("barrel", x + 6.0, z + 3.95, 0.36, 0, 0.9)
    s.put("*ward/wood_stack", x - 0.7, z + 1.6, ACROSS, 0.9)
    s.solid("wood", x - 0.7, z + 1.6, 0.6, 1.3, 0.9)
    s.lamp(x + 2.0, 1.4, z + 5.0, 1.8, 5.0)
    s.place("Anvil", "forge", "Forge", round(x + 2.1, 2), round(z + 6.1, 2), 1.5, 2.0, "")
    s.bed(FERN + LOW, x + 6.5, z + 1.6, 5, 0.25, 1.5, (0.6, 0.9))
    s.keep("smithy_1", "The smithy.")


def trading_post():
    s = Stage()
    x, z = POST
    s.house("trading_post", x, z, True)
    s.solid("house", x + 3.8, z + 2.2, 7.7, 4.5, 3.0)
    s.solid("counter", x + 2.85, z + 4.75, 3.4, 0.7, 1.1)
    for px in (1.06, 4.64):
        s.solid("awning", x + px, z + 5.7, 0.1, 0, 2.0)
    s.scene("res://scenes/props/ward_smoke.tscn", "smoke", x + 6.6, z + 1.5, 7.1)
    board = 0.95
    for k, px, a, q in [("sack_a", 1.65, 0.4, 0.7), ("jar_a", 2.2, 0.0, 1.0), ("basket_a", 2.8, 0.3, 0.9), ("jar_b", 3.35, 0.9, 1.0), ("crate_b", 3.95, 0.1, 0.9)]:
        s.put("*ward/" + k, x + px, z + 4.75, a, q, board)
    for i in range(4):
        s.put(HOUSE + "apple", x + 2.72 + 0.12 * (i % 2), z + 4.7 + 0.12 * (i // 2), 0.7 * i, y=board + 0.2)
    for px, y in ((2.05, 1.41), (3.55, 1.41), (2.8, 1.79)):
        s.put("*ward/shelf_goods_" + ("a" if px > 3 else "b"), x + px, z + 4.5, 0.0, y=y)
    s.put("*ward/post_sack", x + 7.9, z + 5.2, 0.0)
    s.solid("sign", x + 7.9, z + 5.2, 0.14, 0, 2.0)
    for k, px, pz, a in [("crate_a", 0.35, 4.9, 0.2), ("sack_b", 0.35, 5.45, 1.0), ("sack_a", 6.75, 4.85, 2.2)]:
        s.put("*ward/" + k, x + px, z + pz, a)
    s.solid("goods", x + 0.35, z + 5.1, 0.7, 1.0, 0.6)
    s.put("*ward/barrel_b", x + 7.25, z + 4.85, 1.2)
    s.solid("barrel", x + 7.25, z + 4.85, 0.36, 0, 0.9)
    s.put("*ward/handcart", x + 9.6, z + 3.2, 0.4)
    s.solid("handcart", x + 9.6, z + 3.2, 1.5, 1.0, 1.0, 0.4)
    s.lamp(x + 2.85, 1.6, z + 5.6, 1.4, 4.5)
    s.lamp(x + 5.45, 1.6, z + 5.3, 0.8, 3.0)
    s.place("Counter", "trade", "Trade", round(x + 2.85, 2), round(z + 5.5, 2), 1.5, 2.2, "")
    s.bed(["*flowers_mixed", "*flowers_red"], x - 0.3, z + 2.6, 5, 0.2, 1.6, (0.9, 1.2))
    s.keep("trading_post_1", "The trading post.")


def rails(s, ax, az, bx, bz):
    """Fence from one corner to another."""
    long, a = math.hypot(bx - ax, bz - az), 0 if az == bz else ACROSS
    n = max(1, round(long / 1.6))
    for i in range(n):
        t = (i + 0.5) / n
        s.put(HOUSE + "hen_fence", ax + (bx - ax) * t, az + (bz - az) * t, a, (long / n / 1.6, 1, 1))
    s.solid("fence", (ax + bx) / 2, (az + bz) / 2, long, 0.2, 1.1, a)


def coop():
    """The henhouse in its run, 7 squares by 6, round its own middle. The player puts it anywhere and turns it."""
    s = Stage()
    x, z, west, north, east, south, gate = -2.9, -2.5, -3.4, -2.9, 3.4, 2.9, (-0.7, 0.7)
    s.put(HOUSE + "coop", x, z, 0.0)
    s.put(HOUSE + "coop_lit", x, z, 0.0)
    s.lists["Night"].append(s.last())
    s.solid("coop", x + 0.95, z + 0.6, 2.1, 1.3, 1.5)
    rails(s, west, north, east, north)
    rails(s, west, north, west, south)
    rails(s, east, north, east, south)
    rails(s, west, south, gate[0], south)
    rails(s, gate[1], south, east, south)
    for px, pz in [(west, north), (east, north), (west, south), (east, south), (gate[0], south), (gate[1], south)]:
        s.put(HOUSE + "hen_post", px, pz, 0.0)
    s.put(HOUSE + "hen_gate", gate[1], south, 1.75)
    s.put("trough", 2.4, 2.2, 0.05, 0.7)
    s.solid("trough", 2.4, 2.2, 1.3, 0.5, 0.5)
    for k, px, pz, a in [("a", 0.6, 0.6, 0.3), ("b", 2.2, 1.2, 1.4), ("a", -1.6, 1.2, 2.0), ("b", 1.7, -1.3, 0.8)]:
        s.put("yard_straw_" + k, px, pz, a)
    for hen, px, pz, face, frame in [("hen_brown", 0.2, 0.4, 1, 0), ("hen_white", 1.9, 1.0, -1, 5), ("hen_brown", 2.3, -0.7, -1, 9), ("hen_dark", -1.6, 1.4, 1, 13)]:
        s.scene(f"res://scenes/world/wildlife/{hen}.tscn", hen, px, pz, Facing=f"Vector2({face}, 0)", StartFrame=frame)
    first = len(s.nodes)
    s.put("*ward/basket_b", 0.3, -1.6, 0.4)
    for i, (dx, dz) in enumerate([(-0.08, 0.02), (0.07, 0.05), (0.0, -0.07)]):
        s.put(HOUSE + "egg", 0.3 + dx, -1.6 + dz, 0.5 * i, y=0.2)
    basket = s.nodes[first].split('"')[1]
    s.ready(first)
    s.place("Nest", "collect", "Take eggs", 0.3, -1.5, 1.4, 0.9, basket, "coop")
    s.keep("coop_1", "The henhouse and its run, round its own middle.")


def coop_works():
    s = Stage()
    for px in (-3.4, 0.0, 3.4):
        for pz in (-2.9, 2.9):
            s.put(HOUSE + "hen_post", px, pz, 0.0)
    s.put(HOUSE + "scaffold", -1.9, -1.4, 0.0, 0.8)
    s.solid("poles", -1.9, -1.4, 2.0, 1.4, 1.4)
    s.put(HOUSE + "lumber", 1.5, -0.9, 0.2, 0.75)
    s.solid("lumber", 1.5, -0.9, 2.2, 0.9, 0.6, 0.2)
    s.put(HOUSE + "cut_stones", -0.4, 1.4, 0.4)
    s.solid("stones", -0.4, 1.4, 0.9, 0.7, 0.5)
    s.keep("coop_works", "The henhouse and its run on the day they are being built.")


def storehouse():
    """The barn, 6 squares by 6, round its own middle. The player puts it anywhere and turns it."""
    s = Stage()
    x, z = -2.6, -2.95
    s.house("barn", x, z, True)
    s.solid("barn", x + 2.6, z + 2.3, 5.3, 4.7, 3.0)
    s.lamp(0, 1.8, z + 5.2)
    s.put("*ward/barrel_a", -2.3, 2.15, 0.4)
    s.solid("barrel", -2.3, 2.15, 0.36, 0, 0.9)
    s.put("*ward/crate_a", 2.15, 2.1, 0.1, 1.2)
    s.put("*ward/crate_b", 2.1, 2.1, 0.5, 1.1, 0.5)
    s.solid("crates", 2.15, 2.1, 0.8, 0.6, 0.9, 0.1)
    s.put("*ward/sack_a", -1.65, 2.2, 1.0)
    s.put("yard_straw_a", 0.4, 2.4, 0.4)
    s.place("Door", "store", "Storage", 0, 2.2, 1.4, 2.0, "")
    s.keep("storehouse_1", "The storehouse, round its own middle.")


def storehouse_works():
    s = Stage()
    x, z = -2.6, -2.95
    s.house("frame_barn", x, z)
    frame_solids(s, x, z, 5.2, 4.6)
    s.put(HOUSE + "lumber", -2.7, 2.35, 0.0, 0.7)
    s.put(HOUSE + "cut_stones", 1.2, 2.4, 0.0, 0.7)
    s.keep("storehouse_works", "The storehouse on the day it is being built.")


def workshop():
    """Two open sheds with the tools before them, 5 squares by 4, round their own middle."""
    s = Stage()
    for px in (-1.12, 1.12):
        s.put("*ward/lean_shed", px, -1.3, 0.0, 1.0)
        s.put("*ward/tool_rack", px, -1.68, 0.0, 1.0, 0.35)
    s.solid("sheds", 0, -1.25, 4.5, 1.2, 2.0)
    s.put("*ward/home_bench", -1.1, -1.1, ACROSS, (1.6, 1.8, 1.6))
    s.put("*ward/tool_roll", -1.1, -1.1, 0.2, 1.2, 0.52)
    s.put("*ward/crate_a", 1.5, -1.15, 0.2, 1.2)
    s.put("*ward/crate_b", 0.75, -1.1, 0.6, 1.2)
    s.put("*ward/shave_horse", -1.3, 0.75, 0.2)
    s.solid("horse", -1.3, 0.75, 1.5, 0.7, 0.9, 0.2)
    s.put("*ward/grindstone", 1.5, 0.7, 0.4, 1.2)
    s.solid("grindstone", 1.5, 0.7, 0.8, 0.7, 0.8, 0.4)
    s.put("yard_straw_a", 0.2, 0.9, 0.4)
    s.lamp(0, 1.5, -0.6, 1.2, 4.0)
    s.keep("workshop_1", "The workshop, round its own middle.")


def workshop_works():
    s = Stage()
    s.put(HOUSE + "scaffold", -1.4, -1.4, 0.0, 0.8)
    s.solid("poles", -0.4, -0.8, 2.8, 1.5, 1.4)
    s.put(HOUSE + "lumber", -1.6, 0.8, 0.1, 0.8)
    s.solid("lumber", -0.5, 1.2, 2.2, 0.9, 0.6, 0.1)
    s.keep("workshop_works", "The workshop on the day it is being built.")


def orchard():
    s = Stage()
    s.dx, s.dz = farm.ORCHARD_SHIFT
    s.put("*ward/ladder", 10.35, 34.55, -0.5, 1.2)
    s.put("log_pile", 17.9, 34.9, ACROSS, 0.6)
    s.solid("logs", 17.9, 34.9, 1.1, 1.0, 0.7)
    s.put("*ward/crate_b", 12.0, 35.9, 0.2)
    s.solid("crate", 12.0, 35.9, 0.8, 0.6, 0.7, 0.2)
    first = len(s.nodes)
    s.put("*ward/basket_a", 11.2, 36.2, 0.6, 1.2)
    for i, (dx, dz, y) in enumerate([(-0.12, 0.02, 0.24), (0.1, 0.06, 0.24), (0.0, -0.1, 0.25), (0.02, 0.03, 0.33), (-0.03, 0.14, 0.24)]):
        s.put(HOUSE + "apple", 11.2 + dx, 36.2 + dz, 0.7 * i, y=y)
    basket = s.nodes[first].split('"')[1]
    s.ready(first)
    s.place("Basket", "collect", "Take apples", round(11.2 + s.dx, 2), round(36.3 + s.dz, 2), 1.4, 0.9, basket, "orchard")
    s.keep("orchard_1", "The orchard once it is pruned.")


def orchard_works():
    s = Stage()
    s.dx, s.dz = farm.ORCHARD_SHIFT
    s.put("*ward/ladder", 10.35, 34.55, -0.5, 1.2)
    for x, z, a, q in [(11.6, 35.4, 0.4, 0.7), (8.6, 36.0, 1.9, 0.6), (14.4, 34.4, 2.8, 0.7)]:
        s.put("driftwood", x, z, a, q)
    s.put("*ward/crate_b", 12.0, 36.1, 0.2)
    s.solid("crate", 12.0, 36.1, 0.8, 0.6, 0.7, 0.2)
    s.keep("orchard_works", "The orchard while it is being pruned.")


def bridge(done):
    """The camp's bridge on the east road. The deck is the map's own (h1_homestead_bridge.txt)."""
    s = Stage()
    if done:
        for z in (24.88, 28.12):
            s.put("wood_rail", 54.5, z, 0.0)
            s.solid("rail", 54.5, z, 4.2, 0.2, 1.2)
        s.keep("bridge_1", "The rails of the mended bridge.")
        return
    s.put(HOUSE + "lumber", 49.4, 23.2, 0.12)
    s.solid("lumber", 50.7, 23.7, 2.7, 1.1, 0.8, 0.12)
    s.put("*rooms/toolbox", 51.6, 25.2, 0.5)
    s.put("*ward/rope_coil", 51.7, 27.6, 0.0)
    s.keep("bridge_works", "The timber for the bridge.")


def small_works(name, x, z, what):
    s = Stage()
    s.house("scaffold", x, z)
    s.solid("poles", x + 1.3, z + 0.9, 3.0, 1.9, 1.4)
    s.put(HOUSE + "lumber", x - 0.2, z + 2.2, 0.1, 0.8)
    s.solid("lumber", x + 0.9, z + 2.6, 2.2, 0.9, 0.7, 0.1)
    s.keep(name, what)


def cart():
    """The cart is not on the map's origin: its spot is in homestead.tscn."""
    s = Stage()
    s.put(HOUSE + "market_cart", 0, 0, 0.0)
    for z in (-0.74, 0.74):
        s.put(HOUSE + "market_wheel", -0.1, z, 0.0, y=0.55)
    s.solid("cart", 0, 0, 2.6, 1.7, 1.2)
    s.solid("shafts", 1.85, 0, 1.4, 1.0, 0.7)
    for k, x, z, a in [("sack_a", -0.85, 0.15, 0.3), ("crate_a", -0.1, 0.1, 0.1), ("sack_b", 0.8, -0.1, 1.2)]:
        s.put("*ward/" + k, x, z, a, 0.8, 0.72)
    for i in range(5):
        s.put(HOUSE + "apple", 0.45 + 0.14 * (i % 3), 0.42 - 0.15 * (i // 3), 0.7 * i, y=0.72)
    s.put("*ward/basket_a", -1.6, 0.95, 0.4)
    s.put("*ward/crate_a", -1.8, 0.3, 0.2)
    s.ext["res://assets/sprites/npcs/dungeon_merchant/sprite.tres"] = ("Resource", "trader_art")
    s.scene("res://scenes/world/ward_person.tscn", "trader", 0.9, 1.35, PersonId='"homestead_trader"', Definition='ExtResource("trader_art")', Facing="Vector2(0, 1)")
    s.place("Counter", "trade", "Trade", 0.3, 1.6, 1.7, 2.0, "")
    s.keep("passing_cart", "The cart that stops on the road, and who drives it.")


def main():
    os.makedirs(OUT, exist_ok=True)
    site("farmhouse_works", "farmhouse", *FARM, 8.4, 5.4, (47.0, 13.6), "The farmhouse half built.")
    site("bunkhouse_works", "farmhouse", *BUNKHOUSE, 8.4, 5.4, (24.0, 16.0), "The bunkhouse half built.")
    site("kitchen_works", "kitchen", *KITCHEN, 6.2, 5.4, (37.6, 15.9), "The kitchen half built.")
    site("smithy_works", "smithy", *SMITHY, 6.0, 3.4, (30.0, 13.5), "The smithy half built.")
    site("trading_post_works", "trading_post", *POST, 7.6, 4.4, (14.4, 21.2), "The trading post half built.")
    small_works("farmhouse_wing_works", FARM[0] - 2.8, FARM[1] + 3.6, "The poles for the farmhouse's wing.")
    small_works("kitchen_oven_works", KITCHEN[0] + 6.6, KITCHEN[1] + 4.0, "The poles for the kitchen's oven.")
    for step in (1, 2):
        farmhouse(step)
        kitchen(step)
    farmhouse(1, bunk=True)
    smithy()
    trading_post()
    orchard()
    orchard_works()
    coop()
    coop_works()
    storehouse()
    storehouse_works()
    workshop()
    workshop_works()
    bridge(True)
    bridge(False)
    cart()


if __name__ == "__main__":
    main()
