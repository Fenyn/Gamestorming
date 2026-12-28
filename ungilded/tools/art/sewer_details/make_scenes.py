"""Write the room detail scenes (scenes/props/sewer/*.tscn) and list them in the field look's dressing.

    python tools/art/sewer_details/make_scenes.py

Each piece is a RoomDetail: origin at the foot of the wall it stands on (+Z into the room, +X along the wall), or at the
tile's centre. A part is (model, x, y, z, turn, tip, roll, size) in metres and degrees, or a group with a movement.
"""
import math
import re
from pathlib import Path

ROOT = Path(__file__).parents[3]
OUT = ROOT / "scenes/props/sewer"
WARD = {"rakes": "street", "bucket": "street", "refuse_heap": "street", "bottles_a": "street", "iron_scrap": "rooms", "crate_c": "rooms",
        "junk_pile_a": "street", "loft_stool": "rooms", "herb_bundle_a": "dried"}
SEWER = "sieve rubbish_wad scrap_straw scrap_bark scrap_rag branch gilt_corner cask_half lime_wall lime_floor rat_hole rag_crumbs lye_stain".split()

# Models of build_deep.gd: solid ones, and thin marks that let the stone show.
DEEP = ("weed depth_post rail_stumps silt_heap silt_bar brick_fall shoring shovel punt scoops stop_boards old_barrow old_wall old_wall_b loose_bricks brick_stack lime_tub "
        "drag_shreds nest nest_shirt vault_roots root_strand pier_chunk drift_branch").split()
FILM = "tally foam foam_line web_corner web_strand grease worn_path".split()
FLAT = "lye_stain rat_hole rag_crumbs lime_wall lime_floor old_wall old_wall_b drag_shreds".split() + FILM


def move(parts, at=(0, 0, 0), turn=0, **how):
    return dict(move=how, parts=parts, at=at, turn=turn)


def wall(*parts):
    return dict(wall=True, parts=list(parts))


def hang(x, y, z, turn=0, size=1.0, phase=0.0):
    """A tuft of weed that standing water lifts."""
    return dict(hang=(x, y, z, turn), parts=[move([("weed", 0, 0, 0, 0, 0, 0, size)], sway=(7, 5, 9), sway_s=4.6, phase=phase),
                                             move([("weed", .05, .02, .02, 40, 0, 0, size * .8)], sway=(8, 6, 8), sway_s=3.8, phase=phase + .4)])


def trail(x, y, z, turn=0, size=1.0, phase=0.0):
    """Weed that lies on running water and trails to +Z."""
    return move([("weed", 0, 0, 0, 0, -88, 0, size), ("weed", .06, .012, .03, 14, -86, 0, size * .8)], at=(x, y, z), turn=turn, sway=(1.5, 11, 0), sway_s=3.4, phase=phase)


DETAILS = {
    # S1
    "rakes": (2, [wall(("rakes", -0.2, 0, 0.0, 0, 0, 0, .82))]),
    "raked_muck": (1, [("refuse_heap", 0, 0, .4, 20, 0, 0, .72)]),
    "raker_pegs": (1, [wall(("wall_pegs", 0, 1.25, 0, 0, 0, 0, 1), ("pegs_apron", -.1, 1.25, .03, 0, 0, 0, 1)),
                       ("boot_left", -.22, 0, .67, 190, 0, 0, 1.5), ("boot_left", -.01, 0, .69, 176, 0, 0, 1.5), ("boot_left", .2, 0, .66, 186, 0, 0, 1.5),
                       ("boot_left", .4, 0, .69, 178, 0, 0, 1.5), ("candle_stub", -.41, 0, .42, 0, 0, 0, 1.2)]),
    "street_gully": (1, [wall(("lye_stain", 0, 0, .008, 0, 0, 0, 1), dict(gully=True))]),
    "channel_snag": (1, [
        ("branch", -.02, .16, 0, 14, 0, 24, .92),
        move([("rubbish_wad", 0, 0, 0, 0, 0, 0, 1.15)], at=(-.2, .03, .24), turn=20, bob=.018, bob_s=2.6, sway=(3, 5, 4), sway_s=3.7),
        move([("basket_b", 0, -.05, 0, 40, 30, 20, 1.05)], at=(-.26, .02, .58), bob=.02, bob_s=3.1, sway=(4, 7, 4), sway_s=4.1, phase=.3),
    ] + [move([(m, 0, 0, 0, t, 0, 0, 1.6)], at=(x - .16, .012, -.5), drift=(0, 0, -4.4), drift_s=34, bob=.006, bob_s=2.1, sway=(0, 24, 3), sway_s=9, phase=p)
         for m, x, t, p in (("scrap_straw", .1, 20, 0), ("scrap_bark", -.16, 75, .27), ("scrap_rag", .02, 0, .52), ("scrap_straw", -.05, 100, .77))]
      + [move([(m, 0, 0, 0, t, 0, 0, 1.6)], at=(x - .16, 1.012, 11.6), drift=(0, 0, -8.3), drift_s=50, bob=.006, bob_s=2.3, sway=(0, 24, 3), sway_s=8, phase=p)
         for m, x, t, p in (("scrap_bark", .08, 60, .1), ("scrap_straw", -.12, 10, .35), ("scrap_straw", .02, 80, .6), ("scrap_rag", -.04, 30, .85))]),
    # S2
    "sorting_place": (2, [("crate_c", .75, 0, .32, 4, 0, 0, .8), ("rag_heap", .75, 0, .32, 4, 0, 0, .8), ("bucket", -.22, 0, .3, 10, 0, 0, .9),
                          ("iron_scrap", 1.24, 0, .08, -8, 0, 0, .5), ("sieve", .16, 0, .5, 30, 0, 0, 1.05)]),
    "old_bed": (2, [("straw_bed_b", .5, 0, .4, 0, 0, 0, 1.05), ("blanket_thrown", .72, .19, .42, 14, 0, 0, .85),
                    ("candle_stub", -.32, 0, .22, 0, 0, 0, 1.1), ("bottles_a", 1.3, 0, .24, 30, 0, 0, .8)]),
    "caught_rubbish": (1, [
        move([("cask_half", 0, 0, 0, 0, 0, 0, 1)], at=(-.12, .07, -.2), turn=62, bob=.014, bob_s=3.1, sway=(5, 2, 3), sway_s=4.3),
        move([("branch", 0, 0, 0, 0, 0, 0, .8)], at=(-.24, .04, 0), turn=97, bob=.01, bob_s=2.7, sway=(2, 1, 2), sway_s=5.1, phase=.4),
        move([("gilt_corner", 0, 0, 0, 0, 0, 0, 1.15)], at=(.02, .34, -.3), turn=-12, tip=(52, -28), bob=.016, bob_s=2.9, sway=(3, 2, 4), sway_s=3.9, phase=.7),
        move([("rubbish_wad", 0, 0, 0, 0, 0, 0, .75)], at=(.3, .02, -.12), turn=20, bob=.012, bob_s=2.4, sway=(3, 4, 3), sway_s=3.3, phase=.2)]),
    "lime_drip": (1, [wall(("lime_wall", 0, 0, 0, 0, 0, 0, 1), dict(drip=(0, 1.15, .05))), ("lime_floor", 0, 0, 0, 0, 0, 0, 1)]),
    "rat_hole": (1, [wall(("rat_hole", 0, 0, 0, 0, 0, 0, 1)), ("rag_crumbs", .06, 0, .42, 0, 0, 0, 1)]),
    # S3
    "depth_post_high": (1, [("depth_post", 0, 0, -.36, 0, 0, 0, 1)]),
    "depth_post_low": (1, [("depth_post", 0, .5, -.36, 0, 0, 0, 1)]),
    "spare_boards": (2, [wall(("stop_boards", .3, 0, 0, 0, 0, 0, 1))]),
    "keepers_corner": (1, [wall(("wall_shelf", 0, 1.2, 0, 0, 0, 0, 1.1), ("jar_a", -.18, 1.135, .09, 0, 0, 0, 1.2), ("mug_a", .16, 1.135, .09, 40, 0, 0, 1.2)),
                           ("loft_stool", .05, 0, .36, 20, 0, 0, 1.15)]),
    "bar_weed": (1, [trail(-.3, .025, .5, 6, 1.1, 0), trail(.1, .025, .46, -8, 1.3, .3), trail(.4, .025, .54, 4, 1.0, .6)]),
    # S4
    "drowned_barrow": (1, [("old_barrow", .35, -.06, .12, 200, 10, 9, 1.1), ("silt_heap", .35, 0, .12, 25, 0, 0, 1.1)]),
    "pillar_weed": (1, [wall(hang(-.32, 1.55, .02, 0, 1.0, 0), hang(.02, 1.7, .02, 0, 1.1, .3), hang(.33, 1.45, .02, 0, .95, .65))]),
    "rail_stumps": (1, [("rail_stumps", 0, 0, .4, 0, 0, 0, 1.3)]),
    "tally": (1, [wall(("tally", 0, 0, 0, 0, 0, 0, 1))]),
    "turning_scum": (1, [dict(afloat=(0, .02, 0), parts=[("foam", 0, 0, 0, 0, 0, 0, 1.25)]), ("foam_line", 1.1, 0, 1.38, 0, 0, 0, .7)]),
    # S5
    "cave_in": (1, [("brick_fall", 0, 0, .37, 0, 0, 0, 1)]),
    "shoring": (1, [wall(("shoring", 0, 0, 0, 0, 0, 0, 1))]),
    "crew_tools": (1, [("shovel", -.2, 0, .04, 0, 0, 0, 1), ("bucket", .2, 0, .3, 35, 0, 0, .9)]),
    "trickle": (1, [wall(dict(trickle=(0, 1.65, .2)))]),
    # S6
    "seeker_candles": (1, [("candle_stub", -.15, 0, .3, 0, 0, 0, 1.2), ("candle_stub", .1, 0, .24, 130, 0, 0, 1), ("candle_stub", .02, 0, .44, 60, 0, 0, .85)]),
    "corner_webs": (1, [wall(("web_corner", .49, 1.8, .01, 0, 0, 0, 1), move([("web_strand", 0, 0, 0, 0, 0, 0, .9)], at=(.12, 1.8, .06), sway=(5, 3, 4), sway_s=5.2))]),
    "pipe_lime": (1, [wall(("lime_wall", -.24, -.3, 0, 0, 0, 0, 1), ("lime_wall", .26, -.38, 0, 0, 0, 0, .95)), ("lime_floor", -.42, 0, 0, 0, 0, 0, 1.3), ("lime_floor", .5, 0, 0, 0, 0, 0, 1.1)]),
    # S7
    "sunk_punt": (1, [move([("punt", .8, 0, 0, 0, 0, 0, 1)], at=(-.8, -.2, 0), turn=0, tip=(4, 11), sway=(1, 0, 1.6), sway_s=5.5)]),
    "long_scoops": (1, [wall(("scoops", 0, 0, 0, 0, 0, 0, 1))]),
    "silt_bar": (1, [("silt_bar", -1.0, 0, -1.5, 0, 0, 0, 1)]),
    "old_offerings": (1, [("bowl_a", 0, 0, .1, 0, 0, 0, 1.6), ("candle_stub", -.3, 0, .06, 0, 0, 0, 1.4), ("candle_stub", .36, 0, .02, 100, 0, 0, 1.25),
                          ("herb_bundle_a", .12, .06, .38, 60, 90, 0, 1.3)]),
    "outfall_weed": (1, [move([("drift_branch", 0, 0, 0, 8, 0, 0, .92)], at=(0, 0, .3), bob=.012, bob_s=2.8, sway=(3, 2, 2), sway_s=4.4),
                         trail(-.28, .03, -.3, 4, 1.15, .1), trail(.05, .03, -.36, -5, 1.25, .45), trail(.33, .03, -.26, 3, 1.05, .8)]),
    # S8
    "old_stone": (1, [wall(("old_wall", 0, 0, 0, 0, 0, 0, 1)), ("loose_bricks", 0, 0, 0, 0, 0, 0, 1)]),
    "masons_leavings": (1, [("brick_stack", .18, 0, .34, 4, 0, 0, 1), ("lime_tub", -.28, 0, .3, 0, 0, 0, .95)]),
    "drag_trail": (1, [("drag_shreds", 0, 0, 0, 0, 0, 0, 1), ("rooms_sewer_skulls", .22, 0, .75, 40, 0, 0, .5), ("rooms_sewer_skulls", -.25, 0, -.8, 200, 0, 0, .38)]),
    "stair_webs": (1, [wall(("old_wall_b", 0, -.47, 0, 0, 0, 0, 1), ("web_corner", .49, 1.75, .01, 0, 0, 0, .95), move([("web_strand", 0, 0, 0, 0, 0, 0, 1)], at=(.1, 1.75, .05), sway=(9, 3, 3), sway_s=3.1),
                              move([("web_strand", 0, 0, 0, 0, 0, 0, .8)], at=(-.24, 1.8, .05), sway=(11, 4, 3), sway_s=2.7, phase=.4))]),
    # S9
    "tyrant_nest": (2, [("nest", .5, 0, .2, 0, 0, 0, 1), ("nest_shirt", .72, .085, .3, 118, 0, 0, 1)]),
    "rubbed_brick": (1, [wall(("grease", 0, 0, 0, 0, 0, 0, 1))]),
    "worn_path": (1, [("worn_path", 0, 0, 0, 0, 0, 0, 1)]),
    "vault_roots": (1, [wall(("vault_roots", 0, 0, 0, 0, 0, 0, 1), move([("root_strand", 0, 0, 0, 0, 0, 0, 1.2)], at=(.2, 1.3, .05), sway=(4, 2, 4), sway_s=5.5),
                               move([("root_strand", 0, 0, 0, 0, 0, 0, 1)], at=(-.05, 1.6, .05), sway=(5, 2, 4), sway_s=4.7, phase=.4))]),
    "pier_stone": (1, [("pier_chunk", -.6, 0, .35, 15, 0, 0, 1)]),
}


def basis(turn, tip=0, roll=0, size=1.0):
    y, x, z = (math.radians(a) for a in (turn, tip, roll))
    cy, sy, cx, sx, cz, sz = math.cos(y), math.sin(y), math.cos(x), math.sin(x), math.cos(z), math.sin(z)
    m = [[cy * cz + sy * sx * sz, -cy * sz + sy * sx * cz, sy * cx], [cx * sz, cx * cz, -sx], [-sy * cz + cy * sx * sz, sy * sz + cy * sx * cz, cy * cx]]
    return ", ".join(f"{v * size:.5g}" for row in m for v in row)


def scene(name, wide, parts, leaves_pipes):
    ext, body, seen, extra, uses_wall = {}, [], {}, [], []

    def res(kind, path):
        if path not in ext:
            ext[path] = (kind, f"{len(ext) + 1}")
        return f'ExtResource("{ext[path][1]}")'

    def called(base):
        seen[base] = seen.get(base, 0) + 1
        return base if seen[base] == 1 else f"{base}{seen[base]}"

    def add(part, parent):
        if isinstance(part, tuple):
            m, x, y, z, turn, tip, roll, size = part
            own, rooms = m in SEWER, m.startswith("rooms_")
            new = m in DEEP or m in FILM
            mesh = res("ArrayMesh", f"res://assets/models/scenery/{'' if rooms else 'sewer/' if own or new else 'ward/'}{m}.res")
            paint = "detail" if own else "deep" if m in DEEP else "film_afloat" if m == "foam" else "film" if m in FILM else "ward_" + WARD.get(m, "household")
            mat = res("Material", "res://assets/models/scenery/" + ("scenery_rooms_sewer" if rooms else "sewer/" + paint) + ".tres")
            flat = m in FLAT or m.startswith("scrap_")
            body.append(f'[node name="{called(m.title().replace("_", ""))}" type="MeshInstance3D" parent="{parent}"]\n'
                        f"transform = Transform3D({basis(turn, tip, roll, size)}, {x:g}, {y:g}, {z:g})\n"
                        + ("cast_shadow = 0\n" if flat else "") + f"mesh = {mesh}\nsurface_material_override/0 = {mat}\n" + ("instance_shader_parameters/fill = 0.35\n" if rooms else ""))
        elif "wall" in part:
            uses_wall.append(True)
            body.append('[node name="OnWall" type="Node3D" parent="."]\n')
            for p in part["parts"]:
                add(p, "OnWall")
        elif "move" in part:
            n, h = called("Afloat"), part["move"]
            here = n if parent == "." else f"{parent}/{n}"
            tip = h.get("tip", (0, 0))
            v = lambda t: "Vector3(" + ", ".join(f"{a:g}" for a in t) + ")"
            lines = [f"transform = Transform3D({basis(part['turn'], *tip)}, " + ", ".join(f"{a:g}" for a in part["at"]) + ")",
                     f'script = {res("Script", "res://scripts/props/PropMotion.cs")}']
            for key, prop in (("bob", "Bob"), ("bob_s", "BobSeconds"), ("sway", "Sway"), ("sway_s", "SwaySeconds"), ("drift", "Drift"), ("drift_s", "DriftSeconds"), ("phase", "Phase")):
                if key in h:
                    lines.append(f"{prop} = {v(h[key]) if isinstance(h[key], tuple) else format(float(h[key]), 'g') if '.' in format(float(h[key]), 'g') else format(float(h[key]), '.1f')}")
            body.append(f'[node name="{n}" type="Node3D" parent="{parent}"]\n' + "\n".join(lines) + "\n")
            for p in part["parts"]:
                add(p, here)
        elif "hang" in part or "afloat" in part:
            n = called("Weed" if "hang" in part else "Scum")
            x, y, z, *turn = part.get("hang") or part["afloat"]
            script = "HangsInWater" if "hang" in part else "FloatsOnWater"
            body.append(f'[node name="{n}" type="Node3D" parent="{parent}"]\ntransform = Transform3D({basis(turn[0] if turn else 0)}, {x:g}, {y:g}, {z:g})\n'
                        f'script = {res("Script", f"res://scripts/props/{script}.cs")}\n')
            for p in part["parts"]:
                add(p, n if parent == "." else f"{parent}/{n}")
        elif "glb" in part:
            x, y, z, *turns = part["at"]
            body.append(f'[node name="{called(part["glb"].title().replace("_", ""))}" parent="{parent}" instance={res("PackedScene", f"res://assets/models/props/{part['glb']}.glb")}]\n'
                        f"transform = Transform3D({basis(*turns)}, {x:g}, {y:g}, {z:g})\n")
        elif "trickle" in part:
            x, y, z = part["trickle"]
            body.append(f'[node name="Trickle" parent="{parent}" instance={res("PackedScene", "res://scenes/props/earth_trickle.tscn")}]\n'
                        f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, {y:g}, {z:g})\n")
        elif "drip" in part:
            x, y, z = part["drip"]
            body.append(f'[node name="Drip" parent="{parent}" instance={res("PackedScene", "res://scenes/props/bucket_drip.tscn")}]\n'
                        f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, {y:g}, {z:g})\n")
        elif "gully" in part:
            body.append(f'[node name="Outlet" parent="{parent}" instance={res("PackedScene", "res://assets/models/props/pipe_outlet.glb")}]\n'
                        "transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, 0, 0.9, 0)\n")
            a, b = (res("Texture2D", f"res://assets/sprites/decor/sewer/pour_water_{k}.png") for k in (0, 1))
            extra.append('[sub_resource type="SpriteFrames" id="frames"]\nanimations = [{\n"frames": [{"duration": 1.0, "texture": ' + a
                         + '}, {"duration": 1.0, "texture": ' + b + '}],\n"loop": true,\n"name": &"pour",\n"speed": 5.0\n}]\n')
            body.append(f'[node name="Weakens" type="Node3D" parent="{parent}"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.51, 0.25)\n'
                        f'script = {res("Script", "res://scripts/props/PropMotion.cs")}\nThin = 0.55\nThinSeconds = 5.0\n')
            body.append(f'[node name="Pour" type="AnimatedSprite3D" parent="{parent}/Weakens"]\ntransform = Transform3D(0.6, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0)\ncast_shadow = 0\n'
                        'pixel_size = 0.0208\nshaded = true\ntexture_filter = 0\nsprite_frames = SubResource("frames")\nanimation = &"pour"\nautoplay = "pour"\n')

    root = res("Script", "res://scripts/props/RoomDetail.cs")
    for p in parts:
        add(p, ".")
    title = "".join(w.title() for w in name.split("_"))
    head = f'[node name="{title}" type="Node3D"' + (' node_paths=PackedStringArray("OnWall")' if uses_wall else "") + f"]\nscript = {root}\n"
    if uses_wall:
        head += 'OnWall = NodePath("OnWall")\n'
    if leaves_pipes:
        head += "LeavesPipes = true\n"
    if wide > 1:
        head += f"TilesWide = {wide}\n"
    out = ["[gd_scene format=3]\n", "; Written by tools/art/sewer_details/make_scenes.py. Change the table there.\n"]
    out.append("".join(f'[ext_resource type="{k}" path="{p}" id="{i}"]\n' for p, (k, i) in ext.items()))
    (OUT / f"{name}.tscn").write_text("\n".join(out + extra + [head] + body), encoding="utf-8", newline="\n")


OUT.mkdir(exist_ok=True)
names = list(DETAILS)
for name, (wide, parts) in DETAILS.items():
    # From S3 on the pipes keep the places they had before the details came.
    scene(name, wide, parts, names.index(name) >= names.index("depth_post_high"))

look = ROOT / "scenes/looks/sewer_field.tscn"
text = look.read_text(encoding="utf-8")
text = re.sub(r'\[ext_resource type="PackedScene" path="res://scenes/props/sewer/.*\n', "", text)
text = re.sub(r"\nDetails = \{.*?\n\}", "", text, flags=re.S)
last = [m for m in re.finditer(r"^\[ext_resource .*\n", text, flags=re.M)][-1]
text = text[:last.end()] + "".join(f'[ext_resource type="PackedScene" path="res://scenes/props/sewer/{n}.tscn" id="d_{n}"]\n' for n in DETAILS) + text[last.end():]
text = text.rstrip("\n") + "\nDetails = {\n" + ",\n".join(f'"{n}": ExtResource("d_{n}")' for n in DETAILS) + "\n}\n"
look.write_text(text, encoding="utf-8", newline="\n")
print(len(DETAILS), "details")
