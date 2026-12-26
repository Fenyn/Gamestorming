"""DRAFT of the lower ward's second pass, for pictures only. It runs the ward's own scripts with other tables and other output files:
  scenes/dev/ward/draft/w1_ward.txt, w1_ward_mark.tscn, ward_field_draft.tscn and the view scenes; ground pictures in G:/ug_ward_flood/draft.
The ward itself (w1_ward.txt, w1_ward.tscn, w1_dirt.png) is not touched. Run draft_ground.gd after this for the ground pictures."""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
DRAFT = os.path.join(ROOT, "scenes", "dev", "ward", "draft")
WORK = "G:/ug_ward_flood/draft"


def swap(text, old, new, count=1):
    if text.count(old) < 1: raise SystemExit("not found: " + old[:70])
    return text.replace(old, new, count)


# ---------------------------------------------------------------- the map
file = os.path.join(ROOT, "tools/art/lower_ward/blocks/build_blocks.py")
src = open(file, encoding="utf-8").read()
src = src[:src.index("\nfor path, text in ((")]
src = swap(src, "(8, 12, 3), ", "")
src = swap(src, 'path="res://assets/textures/terrain/ward/w1_reach.png" id="reach"', 'path="res://scenes/dev/ward/draft/w1_reach.res" id="reach"')
src = swap(src, '[ext_resource type="Texture2D" path="res://scenes', '[ext_resource type="Script" path="res://scenes/dev/ward/draft/age_skins.gd" id="skins"]\n[ext_resource type="Texture2D" path="res://scenes')
src = swap(src, """'[node name="Ward" type="Node3D"]\\n\\n'""", """'[node name="Ward" type="Node3D"]\\nscript = ExtResource("skins")\\n\\n'""")
open(WORK + "/_map_source.py", "w", encoding="utf-8").write(src)
g = {"__file__": file, "__name__": "draft"}
exec(compile(src, file, "exec"), g)

# What the model workers build, as blocks: K's shop, U's oven, the chapel (here on house M, because F's door side never shows), W's gate and stacks, Q's loft.
g["PIECES"] += [("oven", 23, 30.5, 3), ("cooper", 8, 10.4, 3), ("porch_small", 33.55, 14, 0), ("foundry_gate", 38, 5.02, 0), ("hoops", 8.35, 12.0, 0)]
g["PIECES"] = [p for p in g["PIECES"] if p != ("straw_bed_b", 34, 14.5, 0)] + [("straw_bed_b", 37.2, 18.9, 1)]
g["PEOPLE"] = [("waiting4", "ward_beggar", "work", 36.4, 18.2, 1) if p[0] == "waiting4" else p for p in g["PEOPLE"]]
g["FRONTS"] = [f for f in g["FRONTS"] if f[0] != "awning_a"] + [("slats", 38, 5.0, 30, 0, "Q"), ("stack", 36, 13, 2.4, 0, "W"), ("stack", 40.6, 13, 2.4, 0, "W")]
g["SMOKE"] += [(36, 26.5, 2.4, "W"), (40.6, 26.5, 2.4, "W")]
g["GLOWS"] += [("Oven", 23.9, 0.9, 30.5, 3.2, 1.6, 0.55), ("CooperShop", 8.7, 1.4, 10.0, 2.8, 1.0, 0.6), ("Porch", 33.55, 2.0, 15.2, 4.2, 1.8, 0.72)]
g["ALL"] = g["HOUSES"] + g["rim"]()
os.makedirs(DRAFT, exist_ok=True)


def write(name, text):
    with open(os.path.join(DRAFT, name), "w", encoding="utf-8", newline="\n") as f: f.write(text)
    print(name, len(text))


write("w1_ward.txt", g["picture"]())
write("w1_ward_mark.tscn", g["landmark"]().replace("written by tools/art/lower_ward/blocks/build_blocks.py", "DRAFT, written by tools/art/lower_ward/draft/build_draft.py"))
write("age_skins.gd", '''extends Node3D
## DRAFT. Four ages of building, told apart by a tint over the walls. The finished pass would repaint the atlases.

const TINTS := {"old_stone": Color(1.24, 1.14, 1.08), "old_timber": Color(1.08, 1.0, 0.91), "guild_brick": Color(0.82, 0.72, 0.69), "late_boards": Color(0.8, 0.84, 0.88)}
const AGES := {"D": "old_stone", "F": "old_stone", "R": "old_stone", "B": "old_timber", "C": "old_timber", "T": "old_timber", "U": "old_timber", "N": "old_timber", "M": "old_timber", "O": "old_timber", "K": "old_timber", "Q": "old_timber",
	"E": "guild_brick", "P": "guild_brick", "W": "guild_brick", "X": "guild_brick", "J": "late_boards", "G": "late_boards", "S": "late_boards", "V": "late_boards", "L": "late_boards", "Y": "late_boards", "Z": "late_boards"}
var made := {}


func _ready() -> void:
	for house in $Houses.get_children():
		var letter := house.name.trim_prefix("House")
		if not AGES.has(letter) or not house.has_node("Model"): continue
		for part in house.get_node("Model").get_children():
			if not part is MeshInstance3D or not part.mesh: continue
			for i in part.mesh.get_surface_count():
				var skin: Material = part.mesh.surface_get_material(i)
				if not skin is StandardMaterial3D or skin.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
				var key := [skin, AGES[letter]]
				if not made.has(key):
					made[key] = skin.duplicate()
					made[key].albedo_color = TINTS[AGES[letter]]
				part.set_surface_override_material(i, made[key])
''')
field = open(os.path.join(ROOT, "scenes/world/ward_field.tscn"), encoding="utf-8").read()
field = swap(swap(field, "res://scenes/world/screens/w1_ward.tscn", "res://scenes/dev/ward/draft/w1_ward_screen.tscn"), "res://scenes/world/landmarks/w1_ward.tscn", "res://scenes/dev/ward/draft/w1_ward_mark.tscn")
write("ward_field_draft.tscn", field)
VIEWS = {"stair_street": (23.4, 11.6, 45), "square_market_washhouse": (23.6, 26.9, 45), "cartlane_store": (30.2, 23.2, 45), "court_chapel_foundry": (36.4, 17.8, 45), "drain_tannery": (34.6, 31.4, 45), "cooper_forge_alley": (10.2, 13.85, 45), "coalyard_wallfoot": (6.6, 25.6, 45), "court_foundry_turned": (37.4, 17.6, 0), "court_chapel_turned": (36.4, 18.0, -45), "street": (23.3, 12.9, 0)}
view = open(os.path.join(ROOT, "scenes/dev/ward/ward_view_spike.tscn"), encoding="utf-8").read()
view = re.sub(r"Views = .*", "Views = PackedStringArray(" + ", ".join(f'"{v}"' for v in VIEWS) + ")", view)
view = re.sub(r"Leaders = .*", "Leaders = PackedVector2Array(" + ", ".join(f"{a}, {b}" for a, b, _ in VIEWS.values()) + ")", view)
view = re.sub(r"Yaws = .*", "Yaws = PackedFloat32Array(" + ", ".join(str(c) for *_, c in VIEWS.values()) + ")", view)
view = re.sub(r"ShotDirectory = .*", 'ShotDirectory = "%s/now"' % WORK, view)
write("view_now.tscn", view)
write("view_draft.tscn", swap(swap(view, "res://scenes/world/ward_field.tscn", "res://scenes/dev/ward/draft/ward_field_draft.tscn"), WORK + "/now", WORK + "/plan"))
write("draft_views.gd", '''extends Node
## DRAFT. Puts the draft's ground picture in the place of the ward's for this run only, then takes the pictures.

var ground: Texture2D


func _ready() -> void:
	ground = load("res://scenes/dev/ward/draft/w1_dirt.res")
	ground.take_over_path("res://assets/textures/terrain/ward/w1_dirt.png")
	add_child(load("res://scenes/dev/ward/draft/view_draft.tscn").instantiate())
''')
write("draft_views.tscn", '[gd_scene format=3]\n\n[ext_resource type="Script" path="res://scenes/dev/ward/draft/draft_views.gd" id="1"]\n\n[node name="DraftViews" type="Node"]\nscript = ExtResource("1")\n')

# ---------------------------------------------------------------- the ground
src = open(os.path.join(ROOT, "tools/art/lower_ward/ground/paint_ground.py"), encoding="utf-8").read()
src = swap(src, '"assets/world/screens/w1_ward.txt"), encoding', '"scenes/dev/ward/draft/w1_ward.txt"), encoding')
src = swap(src, 'OUT = os.path.join(ROOT, "assets", "textures", "terrain", "ward")', 'OUT = "%s"' % WORK)
# Carts come in from the east, stop at the store and go on west with coal. Feet go from the stair to the square and down to the drain.
src = swap(src, "\ndirt(); small()", """
dirt()
near = reach(8, lambda c: c not in "# ", 6) / 6
Image.fromarray((near * 255).astype(np.uint8)).save(os.path.join(OUT, "w1_reach.png"))""")
if "noground" not in sys.argv: exec(compile(src, "paint_ground", "exec"), {"__file__": os.path.join(ROOT, "tools/art/lower_ward/ground/paint_ground.py"), "__name__": "draft"})
