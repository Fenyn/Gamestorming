extends RefCounted
## The mix-and-match palette. A spell names a material, a main shape and a second part (looks.txt); each shape
## is one function that takes the material, so a new spell costs one line. Origin is the target's feet, contact is at 0.1 s.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const WHITE: Color = Color(1, 1, 1)
const HIT: float = 0.1
## light: [edge, main, core] of what glows. solid: [dark, mid, bright] of what is hard. mote: the small bits (0 round, 1 star, 2 chip, 3 streak).
## matter: what its cloud is. accent: what flies off it. hard: its pieces are chunks, not lights. A material with no light takes Recipes.PALETTES.
const MATERIALS: Dictionary = {
	"arcane": {"light": [Color(0.05, 0.08, 0.6), Color(0.22, 0.42, 1.0), Color(0.9, 0.95, 1.0)], "solid": [Color(0.05, 0.08, 0.3), Color(0.2, 0.36, 0.85), Color(0.8, 0.92, 1.0)], "mote": 2, "matter": "mist", "accent": "motes", "hard": true},
	"mind": {"light": [Color(0.45, 0.02, 0.3), Color(1.0, 0.3, 0.72), Color(1.0, 0.9, 0.97)], "solid": [Color(0.32, 0.03, 0.24), Color(0.92, 0.25, 0.62), Color(1.0, 0.86, 0.95)], "mote": 0, "matter": "mist", "accent": "motes", "hard": false},
	"illusion": {"light": [Color(0.2, 0.25, 0.7), Color(0.55, 0.8, 1.0), Color(1.0, 0.95, 1.0)], "solid": [Color(0.2, 0.2, 0.5), Color(0.6, 0.6, 0.95), Color(1.0, 0.9, 1.0)], "mote": 2, "matter": "mist", "accent": "prisms", "hard": false},
	"blood": {"light": [Color(0.3, 0.0, 0.02), Color(0.9, 0.05, 0.08), Color(1.0, 0.62, 0.5)], "solid": [Color(0.16, 0.0, 0.02), Color(0.62, 0.03, 0.06), Color(1.0, 0.45, 0.4)], "mote": 0, "matter": "liquid", "accent": "drops", "hard": true},
	"void": {"light": [Color(0.08, 0.02, 0.14), Color(0.42, 0.14, 0.6), Color(0.86, 0.72, 0.95)], "solid": [Color(0.06, 0.03, 0.1), Color(0.3, 0.16, 0.42), Color(0.8, 0.7, 0.9)], "mote": 0, "matter": "smoke", "accent": "motes", "hard": false},
	"bone": {"light": [Color(0.3, 0.22, 0.12), Color(0.85, 0.75, 0.5), Color(1.0, 0.97, 0.85)], "solid": [Color(0.2, 0.14, 0.1), Color(0.66, 0.56, 0.4), Color(0.98, 0.94, 0.8)], "mote": 2, "matter": "smoke", "accent": "bones", "hard": true},
	"earth": {"light": [Color(0.3, 0.16, 0.07), Color(0.85, 0.55, 0.25), Color(1.0, 0.9, 0.65)], "solid": [Color(0.1, 0.07, 0.06), Color(0.36, 0.27, 0.2), Color(0.74, 0.6, 0.44)], "mote": 2, "matter": "smoke", "accent": "rubble", "hard": true},
	"wood": {"light": [Color(0.08, 0.25, 0.04), Color(0.45, 0.8, 0.18), Color(0.95, 1.0, 0.65)], "solid": [Color(0.05, 0.07, 0.03), Color(0.14, 0.26, 0.07), Color(0.45, 0.62, 0.2)], "mote": 2, "matter": "smoke", "accent": "leaves", "hard": true},
	"steel": {"light": [Color(0.16, 0.24, 0.4), Color(0.55, 0.74, 1.0), Color(1.0, 1.0, 1.0)], "solid": [Color(0.14, 0.18, 0.26), Color(0.5, 0.58, 0.7), Color(0.95, 0.98, 1.0)], "mote": 3, "matter": "smoke", "accent": "sparks", "hard": true},
	"metal": {"light": [Color(0.5, 0.28, 0.04), Color(1.0, 0.72, 0.2), Color(1.0, 0.97, 0.75)], "solid": [Color(0.12, 0.13, 0.18), Color(0.36, 0.4, 0.48), Color(0.78, 0.83, 0.92)], "mote": 1, "matter": "smoke", "accent": "sparks", "hard": true},
	"fire": {"solid": [Color(0.3, 0.05, 0.02), Color(0.85, 0.28, 0.05), Color(1.0, 0.8, 0.35)], "mote": 0, "matter": "flame", "accent": "embers", "hard": false},
	"frost": {"solid": [Color(0.03, 0.14, 0.42), Color(0.1, 0.42, 0.85), Color(0.72, 0.95, 1.0)], "mote": 2, "matter": "mist", "accent": "shards", "hard": true},
	"water": {"solid": [Color(0.02, 0.1, 0.32), Color(0.07, 0.34, 0.72), Color(0.7, 0.93, 1.0)], "mote": 0, "matter": "liquid", "accent": "drops", "hard": false},
	"wind": {"solid": [Color(0.12, 0.26, 0.26), Color(0.42, 0.7, 0.66), Color(0.92, 1.0, 0.98)], "mote": 0, "matter": "mist", "accent": "streaks", "hard": false},
	"storm": {"solid": [Color(0.08, 0.09, 0.22), Color(0.28, 0.32, 0.62), Color(0.95, 0.95, 0.7)], "mote": 0, "matter": "smoke", "accent": "bolts", "hard": false},
	"sand": {"solid": [Color(0.26, 0.16, 0.06), Color(0.66, 0.48, 0.24), Color(1.0, 0.88, 0.6)], "mote": 2, "matter": "smoke", "accent": "grains", "hard": true},
	"sound": {"solid": [Color(0.05, 0.2, 0.28), Color(0.18, 0.6, 0.64), Color(0.9, 1.0, 0.9)], "mote": 0, "matter": "mist", "accent": "notes", "hard": false},
	"light": {"solid": [Color(0.45, 0.34, 0.1), Color(0.9, 0.76, 0.36), Color(1.0, 1.0, 0.9)], "mote": 0, "matter": "mist", "accent": "stars", "hard": false},
	"divine": {"solid": [Color(0.4, 0.2, 0.04), Color(0.9, 0.62, 0.2), Color(1.0, 0.96, 0.76)], "mote": 0, "matter": "mist", "accent": "stars", "hard": false},
	"vitality": {"solid": [Color(0.05, 0.25, 0.08), Color(0.28, 0.75, 0.3), Color(0.95, 1.0, 0.75)], "mote": 0, "matter": "mist", "accent": "wisps", "hard": false},
	"shadow": {"solid": [Color(0.02, 0.02, 0.05), Color(0.12, 0.12, 0.26), Color(0.5, 0.54, 0.8)], "mote": 0, "matter": "smoke", "accent": "wisps", "hard": false},
	"spirit": {"solid": [Color(0.08, 0.2, 0.26), Color(0.32, 0.62, 0.68), Color(0.92, 1.0, 1.0)], "mote": 0, "matter": "mist", "accent": "wisps", "hard": false},
	"occult": {"solid": [Color(0.14, 0.0, 0.14), Color(0.5, 0.06, 0.36), Color(1.0, 0.66, 0.88)], "mote": 0, "matter": "smoke", "accent": "motes", "hard": false},
	"primal": {"solid": [Color(0.05, 0.16, 0.03), Color(0.32, 0.6, 0.12), Color(0.92, 1.0, 0.62)], "mote": 0, "matter": "mist", "accent": "leaves", "hard": false},
	"time": {"solid": [Color(0.34, 0.16, 0.04), Color(0.85, 0.56, 0.16), Color(1.0, 0.96, 0.8)], "mote": 0, "matter": "mist", "accent": "ticks", "hard": false},
	"acid": {"solid": [Color(0.1, 0.18, 0.01), Color(0.42, 0.62, 0.05), Color(0.95, 1.0, 0.6)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"force": {"solid": [Color(0.16, 0.08, 0.5), Color(0.46, 0.34, 0.95), Color(0.94, 0.9, 1.0)], "mote": 0, "matter": "mist", "accent": "sparks", "hard": true},
	"mist": {"light": [Color(0.3, 0.38, 0.44), Color(0.66, 0.76, 0.82), Color(0.96, 0.99, 1.0)], "solid": [Color(0.42, 0.5, 0.56), Color(0.68, 0.76, 0.81), Color(0.95, 0.98, 1.0)], "mote": 0, "matter": "smoke", "accent": "wisps", "hard": false},
	"coral": {"light": [Color(0.4, 0.1, 0.12), Color(1.0, 0.45, 0.4), Color(1.0, 0.9, 0.82)], "solid": [Color(0.32, 0.08, 0.12), Color(0.86, 0.32, 0.3), Color(1.0, 0.74, 0.62)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": true},
	"hide": {"light": [Color(0.22, 0.13, 0.05), Color(0.75, 0.5, 0.24), Color(1.0, 0.92, 0.7)], "solid": [Color(0.12, 0.07, 0.05), Color(0.4, 0.25, 0.14), Color(0.78, 0.58, 0.36)], "mote": 2, "matter": "smoke", "accent": "motes", "hard": true},
	"slime": {"light": [Color(0.3, 0.08, 0.26), Color(0.86, 0.42, 0.74), Color(1.0, 0.88, 0.96)], "solid": [Color(0.24, 0.09, 0.2), Color(0.66, 0.34, 0.56), Color(1.0, 0.84, 0.94)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"jelly": {"light": [Color(0.02, 0.22, 0.2), Color(0.24, 0.76, 0.62), Color(0.86, 1.0, 0.94)], "solid": [Color(0.04, 0.2, 0.18), Color(0.2, 0.55, 0.46), Color(0.8, 1.0, 0.92)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"scale": {"light": [Color(0.08, 0.16, 0.04), Color(0.42, 0.62, 0.18), Color(0.94, 1.0, 0.62)], "solid": [Color(0.05, 0.1, 0.04), Color(0.24, 0.4, 0.13), Color(0.72, 0.8, 0.38)], "mote": 2, "matter": "smoke", "accent": "motes", "hard": true},
	"grease": {"light": [Color(0.3, 0.2, 0.05), Color(0.86, 0.66, 0.24), Color(1.0, 0.96, 0.74)], "solid": [Color(0.2, 0.14, 0.05), Color(0.62, 0.48, 0.2), Color(0.98, 0.9, 0.6)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"filth": {"light": [Color(0.16, 0.14, 0.03), Color(0.6, 0.56, 0.16), Color(0.95, 0.94, 0.6)], "solid": [Color(0.1, 0.08, 0.03), Color(0.36, 0.33, 0.1), Color(0.8, 0.8, 0.42)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"venom": {"light": [Color(0.04, 0.2, 0.12), Color(0.42, 0.86, 0.3), Color(0.94, 1.0, 0.76)], "solid": [Color(0.03, 0.12, 0.09), Color(0.24, 0.52, 0.2), Color(0.8, 0.96, 0.52)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"toxin": {"light": [Color(0.2, 0.03, 0.3), Color(0.74, 0.3, 0.95), Color(0.98, 0.86, 1.0)], "solid": [Color(0.13, 0.03, 0.19), Color(0.5, 0.18, 0.66), Color(0.92, 0.7, 1.0)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"amber": {"light": [Color(0.34, 0.12, 0.02), Color(1.0, 0.56, 0.12), Color(1.0, 0.95, 0.66)], "solid": [Color(0.22, 0.08, 0.03), Color(0.74, 0.36, 0.08), Color(1.0, 0.84, 0.42)], "mote": 0, "matter": "liquid", "accent": "drops", "hard": false},
	"wasp": {"light": [Color(0.36, 0.2, 0.0), Color(1.0, 0.8, 0.12), Color(1.0, 1.0, 0.8)], "solid": [Color(0.2, 0.12, 0.02), Color(0.94, 0.7, 0.1), Color(1.0, 0.96, 0.6)], "mote": 3, "matter": "mist", "accent": "streaks", "hard": true},
	"plaque": {"light": [Color(0.42, 0.38, 0.26), Color(0.9, 0.86, 0.66), Color(1.0, 1.0, 0.92)], "solid": [Color(0.5, 0.47, 0.36), Color(0.9, 0.87, 0.7), Color(1.0, 1.0, 0.94)], "mote": 2, "matter": "smoke", "accent": "bones", "hard": false},
	"ant": {"light": [Color(0.3, 0.08, 0.03), Color(0.95, 0.42, 0.16), Color(1.0, 0.92, 0.7)], "solid": [Color(0.18, 0.07, 0.05), Color(0.6, 0.26, 0.12), Color(0.98, 0.76, 0.48)], "mote": 2, "matter": "smoke", "accent": "motes", "hard": true},
	"rock": {"light": [Color(0.26, 0.24, 0.24), Color(0.72, 0.68, 0.64), Color(1, 0.98, 0.92)], "solid": [Color(0.12, 0.12, 0.14), Color(0.42, 0.42, 0.45), Color(0.82, 0.82, 0.82)], "mote": 2, "matter": "smoke", "accent": "rubble", "hard": true},
	"marble": {"light": [Color(0.34, 0.34, 0.36), Color(0.84, 0.84, 0.8), Color(1, 1, 0.96)], "solid": [Color(0.3, 0.33, 0.36), Color(0.7, 0.72, 0.71), Color(1, 0.98, 0.92)], "mote": 2, "matter": "smoke", "accent": "rubble", "hard": true},
	"adamant": {"light": [Color(0.1, 0.18, 0.24), Color(0.45, 0.68, 0.76), Color(0.95, 1, 1)], "solid": [Color(0.07, 0.09, 0.12), Color(0.25, 0.29, 0.35), Color(0.62, 0.72, 0.78)], "mote": 2, "matter": "smoke", "accent": "rubble", "hard": true},
	"clay": {"light": [Color(0.36, 0.1, 0.05), Color(0.95, 0.46, 0.3), Color(1, 0.88, 0.74)], "solid": [Color(0.24, 0.08, 0.06), Color(0.62, 0.28, 0.2), Color(0.94, 0.6, 0.46)], "mote": 2, "matter": "smoke", "accent": "rubble", "hard": true},
	"iron": {"light": [Color(0.14, 0.15, 0.36), Color(0.52, 0.56, 0.95), Color(1, 0.94, 0.74)], "solid": [Color(0.08, 0.08, 0.16), Color(0.27, 0.28, 0.45), Color(0.68, 0.72, 0.9)], "mote": 2, "matter": "smoke", "accent": "sparks", "hard": true},
	"tendril": {"light": [Color(0.3, 0.2, 0.14), Color(0.86, 0.68, 0.52), Color(1, 0.95, 0.86)], "solid": [Color(0.2, 0.14, 0.12), Color(0.52, 0.4, 0.34), Color(0.9, 0.76, 0.68)], "mote": 0, "matter": "liquid", "accent": "drops", "hard": false},
	"flesh": {"light": [Color(0.4, 0.1, 0.2), Color(1, 0.5, 0.6), Color(1, 0.92, 0.9)], "solid": [Color(0.3, 0.1, 0.17), Color(0.76, 0.42, 0.5), Color(1, 0.78, 0.78)], "mote": 0, "matter": "liquid", "accent": "drops", "hard": false},
	"vine": {"light": [Color(0.12, 0.2, 0.04), Color(0.55, 0.74, 0.2), Color(0.98, 1, 0.7)], "solid": [Color(0.13, 0.09, 0.05), Color(0.36, 0.3, 0.12), Color(0.62, 0.68, 0.26)], "mote": 0, "matter": "smoke", "accent": "leaves", "hard": false},
	"chitin": {"light": [Color(0.34, 0.08, 0.14), Color(0.94, 0.46, 0.52), Color(1, 0.92, 0.8)], "solid": [Color(0.2, 0.08, 0.12), Color(0.5, 0.26, 0.31), Color(0.96, 0.8, 0.66)], "mote": 2, "matter": "smoke", "accent": "rubble", "hard": true},
	"mucus": {"light": [Color(0.3, 0.32, 0.14), Color(0.8, 0.84, 0.48), Color(1.0, 1.0, 0.88)], "solid": [Color(0.24, 0.24, 0.12), Color(0.66, 0.68, 0.4), Color(0.98, 1.0, 0.84)], "mote": 0, "matter": "liquid", "accent": "bubbles", "hard": false},
	"silk": {"solid": [Color(0.3, 0.3, 0.36), Color(0.7, 0.72, 0.8), Color(1.0, 1.0, 1.0)], "mote": 0, "matter": "mist", "accent": "threads", "hard": false},
}

static func material(name: String) -> Dictionary:
	var found: Dictionary = (MATERIALS[name] as Dictionary).duplicate()
	if not found.has("light"):
		found["light"] = Recipes.PALETTES[name]
	return found

static func compose(k: Kit, look: Dictionary) -> void:
	var here: Script = load("res://tools/vfx/spells/hd/shapes.gd")
	var forms: Script = load("res://tools/vfx/spells/hd/forms.gd")
	var styles: Script = load("res://tools/vfx/spells/hd/styles.gd")
	var feats: Script = load("res://tools/vfx/spells/hd/feats.gd")
	var moves: Script = load("res://tools/vfx/spells/hd/moves.gd")
	var monsters: Script = load("res://tools/vfx/spells/hd/monsters.gd")
	var tricks: Script = load("res://tools/vfx/spells/hd/tricks.gd")
	var swarms: Script = load("res://tools/vfx/spells/hd/swarms.gd")
	var shouts: Script = load("res://tools/vfx/spells/hd/shouts.gd")
	var breaths: Script = load("res://tools/vfx/spells/hd/breaths.gd")
	var clouds: Script = load("res://tools/vfx/spells/hd/clouds.gd")
	var dins: Script = load("res://tools/vfx/spells/hd/dins.gd")
	var blows: Script = load("res://tools/vfx/spells/hd/blows.gd")
	var rushes: Script = load("res://tools/vfx/spells/hd/rushes.gd")
	var riders: Script = load("res://tools/vfx/spells/hd/riders.gd")
	var hits: Script = load("res://tools/vfx/spells/hd/hits.gd")
	var holds: Script = load("res://tools/vfx/spells/hd/holds.gd")
	var answers: Script = load("res://tools/vfx/spells/hd/answers.gd")
	var helps: Script = load("res://tools/vfx/spells/hd/helps.gd")
	var staples: Script = load("res://tools/vfx/spells/hd/staples.gd")
	var prowls: Script = load("res://tools/vfx/spells/hd/prowls.gd")
	var cantrips: Script = load("res://tools/vfx/spells/hd/cantrips.gd")
	var extras: Script = load("res://tools/vfx/spells/hd/extras.gd")
	var marks: Script = load("res://tools/vfx/spells/hd/marks.gd")
	var scars: Script = load("res://tools/vfx/spells/hd/scars.gd")
	var sins: Script = load("res://tools/vfx/spells/hd/sins.gd")
	var packs: Script = load("res://tools/vfx/spells/hd/packs.gd")
	var prey: Script = load("res://tools/vfx/spells/hd/prey.gd")
	var bodies: Script = load("res://tools/vfx/spells/hd/bodies.gd")
	var gusts: Script = load("res://tools/vfx/spells/hd/gusts.gd")
	var choirs: Script = load("res://tools/vfx/spells/hd/choirs.gd")
	var maws: Script = load("res://tools/vfx/spells/hd/maws.gd")
	var haunts: Script = load("res://tools/vfx/spells/hd/haunts.gd")
	var pranks: Script = load("res://tools/vfx/spells/hd/pranks.gd")
	var rusts: Script = load("res://tools/vfx/spells/hd/rusts.gd")
	var nights: Script = load("res://tools/vfx/spells/hd/nights.gd")
	var lamps: Script = load("res://tools/vfx/spells/hd/lamps.gd")
	var stands: Script = load("res://tools/vfx/spells/hd/stands.gd")
	var carries: Script = load("res://tools/vfx/spells/hd/carries.gd")
	var parts: Script = load("res://tools/vfx/spells/hd/parts.gd")
	var lairs: Script = load("res://tools/vfx/spells/hd/lairs.gd")
	var m: Dictionary = material(look["material"])
	if look.has("hue"):
		recolour(m, look["hue"])
	m["floor"] = look.get("floor", "round")
	m["turn"] = look.get("turn", 0.0)
	for library: Script in [here, forms, styles, feats, moves, monsters, tricks, swarms, shouts, breaths, clouds, dins, blows, rushes, riders, hits, holds, answers, helps, staples, prowls, cantrips, extras, marks, scars, sins, packs, prey, bodies, gusts, choirs, maws, haunts, pranks, rusts, carries, stands, nights, lamps, lairs]:
		if owns(library, look["shape"]):
			library.call(look["shape"], k, m, look)
	for part: String in look.get("parts", []):
		(here if owns(here, "part_" + part) else parts).call("part_" + part, k, material(look.get("part_material", look["material"])), look)

## A creature's own colours, dark to light, in place of the material's. Its light is the same colours, brighter.
static func recolour(m: Dictionary, hue: Array) -> void:
	m["solid"] = hue
	m["light"] = [hue[0], (hue[1] as Color).lightened(0.12) * 1.25, (hue[2] as Color).lerp(Color.WHITE, 0.45)]

## Shapes drawn to be seen from the front, such as teeth and hands. They turn with the camera, not with the blow.
static func faces_viewer(shape: String) -> bool:
	for file: String in ["marks", "scars", "sins", "packs", "prey", "bodies", "maws", "pranks", "rusts", "stands", "lamps"]:
		if owns(load("res://tools/vfx/spells/hd/" + file + ".gd"), shape):
			return true
	return false

static func owns(library: Script, method: String) -> bool:
	return library.get_script_method_list().any(func(entry: Dictionary) -> bool: return entry["name"] == method)

static func colours(from: Array) -> Dictionary:
	return {"dark": from[0], "mid": from[1], "bright": from[2]}

static func floor_light(k: Kit, m: Dictionary, radius: float, seconds: float, energy: float = 1.2) -> void:
	var p: Array = m["light"]
	var pattern: String = m.get("floor", "round")
	k.pool("FloorLight", radius, p[1], p[1], energy * (1.0 if pattern == "round" else 0.5), [[0, 0.0], [HIT, 1.3], [seconds * 0.55, 0.7], [seconds, 0.0]])
	if pattern != "round":
		floor_pattern(k, m, pattern, radius, seconds)
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.2), radius * 1.9, Vector3(0, 0.9, 0.4), [[0, 0.0], [HIT, 2.4], [seconds * 0.5, 0.9], [seconds, 0.0]])

## What the light on the floor draws. Each has its own way in: drawn round, thrown out from the middle, or turning.
const FLOORS: Dictionary = {"squares": 4, "spiral": 5, "circles": 6, "zigzag": 7, "rays": 8, "petals": 9, "hexes": 10, "ripples": 11, "heptagram": 13}
static func floor_pattern(k: Kit, m: Dictionary, pattern: String, radius: float, seconds: float) -> void:
	var p: Array = m["light"]
	var turn: float = m.get("turn", 0.0)
	if pattern == "cracks" or pattern == "stain":
		var cracks: bool = pattern == "cracks"
		var stain: Color = Color(0.04, 0.03, 0.03) if cracks else (m["solid"][0] as Color).lerp(m["solid"][1], 0.3)
		var mark_node: MeshInstance3D = k.mark("Pattern", radius * 0.95, stain, p[1], 0.9, [[0, 0.0], [HIT, 0.85], [seconds * 0.7, 0.75], [seconds, 0.0]], [[0, 0.0], [HIT, 1.1], [seconds * 0.6, 0.0]], {"cover": 0.8, "grain": 1.1 if cracks else 0.5, "radial": 1.0 if cracks else 0.0})
		mark_node.rotation.y = turn * TAU
		return
	var wide: float = radius * 1.75
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2.ONE * wide
	mesh.orientation = PlaneMesh.FACE_Y
	var drawing: MeshInstance3D = k.add("Pattern", mesh, k.shader("sigil", {"kind": FLOORS[pattern], "tint": p[1], "core": p[2], "energy": 1.15, "across": wide, "border": false, "rim": false, "cover": 0.65, "shift": turn, "fill_share": 0.0}))
	drawing.position.y = 0.04
	k.param(drawing, "amount", [[0, 0.0], [0.03, 0.9], [seconds * 0.6, 0.8], [seconds, 0.4]])
	k.param(drawing, "wear", [[0, 0.0], [seconds * 0.6, 0.0], [seconds, 1.0]])
	if pattern in ["rays", "zigzag", "ripples", "hexes"]:
		k.curve(drawing, "scale", [[0, Vector3.ONE * 0.25, 0.4], [0.22, Vector3.ONE * 1.05], [0.34, Vector3.ONE], [seconds, Vector3.ONE * 1.06]])
	elif pattern in ["spiral", "petals", "circles"]:
		k.curve(drawing, "scale", [[0, Vector3.ONE * 0.5, 0.5], [0.4, Vector3.ONE]])
		k.param(drawing, "spin", [[0, turn], [seconds, turn + (0.55 if pattern == "spiral" else 0.16)]])
	else:
		k.param(drawing, "draw", [[0, 0.0, 0.6], [0.3, 1.0]])
		k.param(drawing, "spin", [[0, turn], [seconds, turn - 0.06]])

static func dust(k: Kit, label: String, dark: Color, light: Color, at: float, radius: float, count: int, opacity: float = 0.6) -> void:
	var puff: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp(dark, light), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": opacity})
	k.emit(label, count, at, 0.75, Vector2(0.4, 0.85), puff, {"from": "ring", "radius": radius, "inner": radius * 0.5, "offset": Vector3(0, 0.14, 0), "spread": 25.0, "speed": Vector2(0.2, 0.7),
		"radial": Vector2(1.0, 2.6), "radial_curve": [[0, 1.0], [0.45, 0.35], [1, 0.05]], "scale": [[0, 0.4], [1, 1.3]]})

## A tube along points. UV.y runs from 0 at the first point to 1 at the last.
static func tube(points: Array[Vector3], thick: float, sides: int = 6, pointed: bool = false) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for index: int in points.size():
		var ahead: Vector3 = (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()
		var across: Vector3 = ahead.cross(Vector3.UP if absf(ahead.y) < 0.95 else Vector3.RIGHT).normalized()
		var over: Vector3 = across.cross(ahead).normalized()
		var ring: Array[Vector3] = []
		for side: int in sides:
			var angle: float = side * TAU / sides
			ring.append(across * cos(angle) + over * sin(angle))
		rings.append(ring)
	for index: int in points.size() - 1:
		for side: int in sides:
			var next: int = (side + 1) % sides
			for corner: Array in [[index, side], [index + 1, next], [index + 1, side], [index, side], [index, next], [index + 1, next]]:
				var out: Vector3 = rings[corner[0]][corner[1]]
				surface.set_normal(out)
				surface.set_uv(Vector2(float(corner[1]) / sides, float(corner[0]) / (points.size() - 1)))
				var full: float = pow(sin(PI * clampf(float(corner[0]) / (points.size() - 1), 0.02, 0.98)), 0.7) if pointed else 1.0
				surface.add_vertex(points[corner[0]] + out * thick * full)
	return surface.commit()

## Climbs from the floor, winds round the body and tightens. Vines, roots and chains.
static func coil(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var soft: bool = look.get("glowing", false)
	var hue: Array = m["light"] if soft else m["solid"]
	var seconds: float = 1.75
	floor_light(k, m, 1.5, seconds, 1.4 if soft else 0.8)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var count: int = 3
	if look.get("area", 0.0) > 0.0:
		sprouts(k, m, look["area"], hue)
		return
	# Two spells with the same cord still wind their own way.
	var turn: float = look.get("turn", 0.0)
	var turns: float = 1.35 if turn == 0.0 else lerpf(1.0, 1.75, fposmod(turn * 7.3, 1.0))
	for index: int in count:
		var points: Array[Vector3] = []
		var base: float = index * TAU / count + 0.5 + turn * TAU
		var side: float = (-1.0 if index == 1 else 1.0) * (1.0 if turn < 0.5 else -1.0)
		for step: int in 64:
			var t: float = step / 63.0
			var climb: float = clampf((t - 0.2) / 0.8, 0.0, 1.0)
			var reach: float = lerpf(1.2, 0.6, smoothstep(0.0, 0.24, t)) - 0.12 * sin(climb * PI)
			var angle: float = base + side * (t * turns * TAU + sin(t * 9.0 + index) * 0.12)
			var y: float = lerpf(-0.14, 0.03, smoothstep(0.0, 0.06, t)) + (0.16 + index * 0.13) * smoothstep(0.05, 0.24, t) + climb * (0.8 + index * 0.16)
			points.append(Vector3(cos(angle) * reach, y + 0.04 * sin(t * 17.0 + index * 2.0), sin(angle) * reach))
		var thick: float = (0.085 if soft else 0.1) - index * 0.01
		var values: Dictionary = colours(hue)
		values.merge({"thick": thick, "links": look.get("links", 26.0 if m["accent"] == "sparks" and not soft else 0.0), "energy": 1.2 if soft else 0.8})
		var cord: MeshInstance3D = k.add("Cord" + str(index), tube(points, thick), k.shader("strand", values))
		var start: float = 0.02 + index * 0.05
		k.param(cord, "head", [[0, 0.0], [start, 0.0, 0.6], [start + 0.34, 1.15]])
		k.param(cord, "pulse", [[0, -1.0], [start + 0.34, -0.2], [start + 0.72, 1.3], [0.98, -0.2], [1.35, 1.3]])
		k.param(cord, "dissolve", [[0, 0.0], [1.35, 0.0], [1.62, 1.05]])
		# It pulls tight, eases, and pulls again.
		k.curve(cord, "scale", [[0.36, Vector3.ONE], [0.42, Vector3(0.86, 1.0, 0.86), 0.5], [0.6, Vector3(0.96, 1.0, 0.96)], [0.92, Vector3(0.96, 1.0, 0.96)], [0.98, Vector3(0.84, 1.0, 0.84), 0.5], [1.4, Vector3(0.95, 1.0, 0.95)]])
	Recipes.ripple(k, m["light"], 0.38, 1.7)
	if soft:
		k.halo("Snap", 1.0, 0.8, m["light"][1], m["light"][2], 1.2, [[0, 0.0], [0.38, 0.0], [0.4, 1.0], [0.62, 0.0, 0.5]], 2.3, 0.5, -0.3)
		k.emit("Bits", 28, 0.38, 0.5, Vector2(0.08, 0.2), k.motes(int(m["mote"]), m["light"][1], m["light"][2], 2.4), {"from": "shell", "radius": 0.6, "offset": Vector3(0, 0.7, 0), "speed": Vector2(0.8, 2.4), "damping": Vector2(2, 4)})

## Curling stems over a whole area.
static func sprouts(k: Kit, m: Dictionary, area: float, hue: Array) -> void:
	for index: int in 24:
		var out: float = sqrt((index + 0.5) / 24.0)
		var points: Array[Vector3] = []
		var way: float = index * 1.7
		var tall: float = 0.75 + 0.45 * (index % 3)
		for step: int in 18:
			var t: float = step / 17.0
			var curl: float = way + t * t * 5.5
			points.append(Vector3(cos(curl), 0, sin(curl)) * (0.12 + 0.34 * sin(t * PI)) + Vector3.UP * (tall * sin(t * 1.9) - 0.08))
		var values: Dictionary = colours(hue)
		values.merge({"thick": 0.09, "energy": 0.85})
		var stem: MeshInstance3D = k.add("Stem" + str(index), tube(points, 0.09, 5), k.shader("strand", values))
		stem.position = Vector3(cos(index * 2.39996), 0, sin(index * 2.39996)) * out * area * 0.92
		var at: float = 0.03 + out * 0.25
		k.param(stem, "head", [[0, 0.0], [at, 0.0, 0.6], [at + 0.35, 1.15]])
		k.param(stem, "dissolve", [[0, 0.0], [1.3, 0.0], [1.65, 1.05]])
	k.mark("Broken", area * 1.05, Color(0.05, 0.035, 0.03), m["light"][1], 0.7, [[0, 0.0], [0.05, 0.0], [0.2, 0.85], [1.2, 0.75], [1.65, 0.0]], [[0, 0.0], [0.1, 0.8], [0.7, 0.0]], {"cover": 0.75, "grain": 1.0})

## A stone tooth: wide and rough at the floor, one point at the top.
static func fang(k: Kit, label: String, height: float, width: float, random: RandomNumberGenerator, values: Dictionary) -> MeshInstance3D:
	var levels: Array = [[-0.08, 1.0], [0.16, 0.86], [0.46, 0.6], [0.76, 0.3], [1.0, 0.0]]
	var sides: int = 6
	var lean: Vector3 = Vector3(random.randf_range(-0.12, 0.12), 0, random.randf_range(-0.12, 0.12)) * height
	var rings: Array = []
	for level: Array in levels:
		var ring: Array[Vector3] = []
		for side: int in sides:
			var angle: float = side * TAU / sides + random.randf_range(-0.18, 0.18)
			var reach: float = float(level[1]) * width * random.randf_range(0.8, 1.2)
			ring.append(Vector3(cos(angle) * reach, float(level[0]) * height, sin(angle) * reach) + lean * float(level[0]) * float(level[0]))
		rings.append(ring)
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for level: int in rings.size() - 1:
		for side: int in sides:
			var next: int = (side + 1) % sides
			for vertex: Vector3 in [rings[level][side], rings[level + 1][next], rings[level + 1][side], rings[level][side], rings[level][next], rings[level + 1][next]]:
				surface.set_uv(Vector2(0, vertex.y / height))
				surface.add_vertex(vertex)
	surface.generate_normals()
	return k.add(label, surface.commit(), k.shader("crystal", values))

## Hard points burst out of the floor. area 0 rings one creature, otherwise they fill that radius.
static func spikes(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var seconds: float = 1.7
	var values: Dictionary = colours(m["solid"])
	values.merge({"energy": 1.0, "vein": 0.12, "rim": 0.25, "veil": 1.0})
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 23
	var places: Array = []
	if area > 0.0:
		floor_light(k, m, area * 1.2, seconds, 1.3)
		for index: int in 22:
			var out: float = sqrt((index + 0.6) / 22.0)
			places.append([index * 2.39996, out * area * 0.94, random.randf_range(1.15, 2.1) * (1.15 - out * 0.4), random.randf_range(0.2, 0.3), 0.04 + out * 0.2])
	else:
		floor_light(k, m, 1.5, seconds, 0.8)
		for index: int in 11:
			var angle: float = index * TAU / 11.0 + random.randf_range(-0.15, 0.15)
			var back: float = 1.0 if sin(angle) < 0.2 else 0.5
			places.append([angle, random.randf_range(0.62, 0.95), random.randf_range(0.7, 1.35) * back, random.randf_range(0.11, 0.17), 0.05 + index * 0.012])
	for index: int in places.size():
		var s: Array = places[index]
		var out: Vector3 = Vector3(cos(float(s[0])), 0, sin(float(s[0])))
		var node: MeshInstance3D = fang(k, "Spike" + str(index), s[2], float(s[3]) * 1.35, random, values)
		node.position = out * float(s[1])
		node.basis = Basis(Vector3.UP.cross(out).normalized(), random.randf_range(0.04, 0.24))
		var at: float = s[4]
		k.curve(node, "scale", [[0, Vector3.ONE * 0.001], [at, Vector3(0.7, 0.001, 0.7), 0.35], [at + 0.07, Vector3(0.95, 1.2, 0.95)], [at + 0.13, Vector3.ONE], [1.1, Vector3.ONE], [1.45, Vector3(1.0, 0.02, 1.0), 2.0]])
		k.param(node, "dissolve", [[0, 0.0], [1.05, 0.0], [1.42, 1.05]])
	var reach: float = maxf(area, 0.9)
	k.mark("Broken", reach * 1.12, (m["solid"][0] as Color) * 0.35, m["light"][1], 0.9, [[0, 0.0], [0.05, 0.0], [0.16, 0.95], [1.2, 0.85], [1.65, 0.0]], [[0, 0.0], [0.1, 1.0], [0.6, 0.0]], {"cover": 0.8, "grain": 1.1})
	var bits: Dictionary = colours(m["solid"])
	bits.merge({"atlas": load("res://assets/sprites/fx/spell_glyphs.res"), "first": 15, "choices": 1, "recolour": 1.0})
	k.emit("Rubble", 20 if area <= 0.0 else 44, 0.05, 0.9, Vector2(0.12, 0.3), k.shader("glyph", bits), {"from": "ring", "radius": reach, "inner": 0.1, "offset": Vector3(0, 0.2, 0), "spread": 28.0, "speed": Vector2(2.6, 6.0), "gravity": Vector3(0, -12.0, 0), "turn": 400.0, "burst": 0.75, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	dust(k, "Dust", (m["solid"][0] as Color).lerp(m["solid"][1], 0.35), (m["solid"][1] as Color).lerp(m["solid"][2], 0.45), 0.04, reach * 0.8, 16 if area <= 0.0 else 22, 0.6 if area <= 0.0 else 0.38)

## Hexagon plates close round the creature, take a pulse of light and stay a moment.
static func shell(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	floor_light(k, m, 1.6, 1.5, 1.1)
	var arcane_plates: bool = m["accent"] in ["motes", "stars", "wisps", "sparks", "prisms"] and not solid_plates(m)
	if solid_plates(m):
		armour(k, m)
		return
	for index: int in 2:
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * 2.1
		var side: MeshInstance3D = k.add("Shell" + str(index), quad, k.shader("shell", {"deep": p[0], "tint": p[1], "core": p[2], "energy": [1.1, 1.45][index], "camera_pull": [-0.7, 0.8][index], "fill": [0.3, 0.1][index] * (1.0 if arcane_plates else 1.8), "lines": 1.0 if arcane_plates else 0.0}))
		side.position.y = 0.82
		k.param(side, "amount", [[0, 0.0], [0.03, [0.8, 1.0][index]], [0.95, [0.7, 0.85][index]], [1.45, 0.0]])
		k.param(side, "built", [[0, 0.0], [0.05, 0.0, 0.8], [0.38, 1.0]])
		k.param(side, "sweep", [[0, -1.0], [0.44, -0.3], [0.8, 1.4]])
		k.param(side, "broken", [[0, 0.0], [1.0, 0.0], [1.45, 1.05]])
		k.curve(side, "scale", [[0.05, Vector3.ONE * 1.16, 0.5], [0.38, Vector3.ONE * 0.97], [0.44, Vector3.ONE * 1.05, 0.5], [0.6, Vector3.ONE], [1.45, Vector3.ONE * 1.06]])
	Recipes.ripple(k, p, 0.38, 1.9)
	k.emit("Plates", 22, 0.0, 0.36, Vector2(0.12, 0.26), k.motes(2, p[1], p[2], 2.2), {"from": "shell", "radius": 1.7, "offset": Vector3(0, 0.8, 0), "radial": Vector2(-3.4, -2.4), "speed": Vector2(0.01, 0.02), "burst": 0.5, "scale": [[0, 0.2], [0.5, 1.0], [1, 0.3]]})
	k.emit("Leave", 26, 1.02, 0.45, Vector2(0.1, 0.22), k.motes(2, p[1], p[2], 2.0), {"from": "shell", "radius": 1.0, "offset": Vector3(0, 0.82, 0), "speed": Vector2(0.3, 1.2), "burst": 0.4})

static func solid_plates(m: Dictionary) -> bool:
	return m["hard"] and m["matter"] == "smoke"

## Plates of the material fly in from all sides, close round the body and stay a moment.
static func armour(k: Kit, m: Dictionary) -> void:
	var p: Array = m["light"]
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 12
	var skin: Array = [Color(0.12, 0.07, 0.04), Color(0.36, 0.22, 0.11), Color(0.7, 0.5, 0.28)] if m["accent"] == "leaves" else m["solid"]
	var tiers: Array = [[0.28, 6, 0.86], [0.85, 7, 0.95], [1.4, 5, 0.72]]
	for tier: int in tiers.size():
		for index: int in int(tiers[tier][1]):
			var angle: float = (index + tier * 0.5) * TAU / float(tiers[tier][1])
			var out: Vector3 = Vector3(cos(angle), (float(tiers[tier][0]) - 0.8) * 0.75, sin(angle)).normalized()
			var plate: CylinderMesh = CylinderMesh.new()
			plate.radial_segments = 6
			plate.rings = 0
			plate.top_radius = 0.2
			plate.bottom_radius = 0.27
			plate.height = 0.07
			var node: MeshInstance3D = k.add("Plate%d_%d" % [tier, index], plate, k.shader("crystal", colours(skin).merged({"vein": 0.12, "rim": 0.35})))
			var home: Vector3 = Vector3(cos(angle) * float(tiers[tier][2]), tiers[tier][0], sin(angle) * float(tiers[tier][2]))
			node.basis = Basis(Quaternion(Vector3.UP, out)) * Basis(Vector3.UP, random.randf() * 0.4)
			var at: float = 0.02 + tier * 0.07 + random.randf() * 0.05
			k.curve(node, "position", [[0, home + out * 1.5], [at, home + out * 1.5, 1.8], [at + 0.26, home - out * 0.08], [at + 0.34, home, 0.6], [1.1, home], [1.45, home + out * 0.25]])
			k.param(node, "dissolve", [[0, 1.05], [at, 1.05], [at + 0.12, 0.0], [1.05, 0.0], [1.42, 1.05]])
	Recipes.ripple(k, p, 0.42, 1.9)
	k.halo("Shut", 1.1, 0.8, p[1], p[2], 1.0, [[0, 0.0], [0.38, 0.0], [0.42, 1.0], [0.62, 0.0, 0.5]], 2.3, 0.6, -0.3)
	k.emit("Knock", 26, 0.4, 0.5, Vector2(0.08, 0.2), k.motes(2, p[1], p[2], 2.0), {"from": "shell", "radius": 0.95, "offset": Vector3(0, 0.82, 0), "radial": Vector2(0.8, 2.2), "speed": Vector2(0.1, 0.4), "gravity": Vector3(0, -4, 0)})

## The creature breaks into bands of colour from the feet up and is gone for a moment.
static func fade(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	floor_light(k, m, 1.4, 1.5, 0.9)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.7, 2.0)
	var bend: MeshInstance3D = k.add("Bend", quad, k.shader("bend", {"tint": p[2]}))
	bend.position.y = 0.92
	k.param(bend, "amount", [[0, 0.0], [0.03, 1.0], [1.3, 1.0], [1.5, 0.0]])
	k.param(bend, "climb", [[0, 0.0], [0.05, 0.0, 0.8], [0.6, 1.15], [1.05, 1.15], [1.45, 0.0]])
	k.param(bend, "reach", [[0, 0.0], [0.1, 0.02], [0.6, 0.07], [1.1, 0.07], [1.45, 0.0]])
	k.param(bend, "shift", [[0, 0.0], [1.5, 0.55]])
	for index: int in 3:
		var tint: Color = [Color(1.0, 0.45, 0.6), Color(0.5, 1.0, 0.8), Color(0.45, 0.6, 1.0)][index]
		var hoop: MeshInstance3D = k.band("Prism" + str(index), 0.66, 0.1, tint, WHITE, 1.6, {"breakup": 0.8, "along_scale": 4.0, "hard": 0.5, "cover": 0.5})
		var start: float = 0.04 + index * 0.05
		k.curve(hoop, "position", [[start, Vector3(0, 0.05, 0)], [start + 0.55, Vector3(0, 1.75, 0)]])
		k.curve(hoop, "scale", [[start, Vector3.ONE * 1.3, 0.5], [start + 0.55, Vector3.ONE * 0.75]])
		k.param(hoop, "amount", [[0, 0.0], [start, 0.0], [start + 0.06, 0.9], [start + 0.4, 0.7], [start + 0.58, 0.0]])
		k.emit("Flake" + str(index), 12, 0.1 + index * 0.1, 0.75, Vector2(0.07, 0.17), k.motes(2, tint, WHITE, 2.0, 0.5), {"from": "ring", "radius": 0.55, "inner": 0.2, "height": 1.2, "offset": Vector3(0, 0.7, 0), "spread": 40.0, "speed": Vector2(0.3, 1.2), "radial": Vector2(0.4, 1.2), "burst": 0.35, "turn": 200.0})
	k.emit("Glint", 5, 0.62, 0.4, Vector2(0.4, 0.8), k.motes(1, p[1], WHITE, 2.6), {"from": "shell", "radius": 0.5, "offset": Vector3(0, 1.0, 0), "burst": 0.3, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})

## Something is torn out of the body. The library's returning cord carries it to the caster.
static func drain(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	floor_light(k, m, 1.5, 1.4, 1.3)
	k.halo("Tear", 0.9, 0.8, p[1], p[2], 1.4, [[0, 0.0], [0.04, 1.2], [0.1, 1.0], [0.34, 0.0, 0.5]], 2.4, 0.8, 0.7)
	var ramp: GradientTexture1D = Kit.ramp([[0.0, m["solid"][0]], [0.45, m["solid"][1]], [1.0, p[1]]])
	var wet: ShaderMaterial = k.shader("puff", {"ramp": ramp, "energy": 1.25, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.42, "roughness_amount": 1.7})
	k.emit("Spray", 20, 0.03, 0.5, Vector2(0.3, 0.7), wet, {"radius": 0.15, "offset": Vector3(0, 0.8, 0), "spread": 70.0, "speed": Vector2(1.6, 3.8), "damping": Vector2(4, 7), "scale": [[0, 0.5], [0.25, 1.0], [1, 0.5]]})
	k.emit("Drops", 40, 0.03, 0.7, Vector2(0.1, 0.26), k.motes(0, m["solid"][1], p[1], 1.6), {"radius": 0.15, "offset": Vector3(0, 0.85, 0), "spread": 65.0, "speed": Vector2(2.0, 5.0), "gravity": Vector3(0, -9.0, 0), "scale": [[0, 1.0], [0.7, 0.9], [1, 0.0]]})
	# Two more pulls, each weaker.
	for index: int in 2:
		var at: float = 0.3 + index * 0.26
		k.emit("Pull" + str(index), 16, at - 0.14, 0.2, Vector2(0.25, 0.5), k.motes(3, p[1], p[2], 2.0), {"from": "shell", "radius": 0.95, "offset": Vector3(0, 0.8, 0), "radial": Vector2(-4.5, -3.5), "speed": Vector2(0.01, 0.02), "stretch": 7.0, "spin": false})
		k.halo("Beat" + str(index), 0.7, 0.8, p[1], p[2], 1.0, [[0, 0.0], [at - 0.01, 0.0], [at + 0.02, 1.0 - index * 0.3], [at + 0.2, 0.0, 0.5]], 2.4, 0.5, 0.7)
	k.mark("Pool", 0.95, (m["solid"][0] as Color) * 0.7, p[1], 0.8, [[0, 0.0], [0.15, 0.0], [0.4, 0.9], [1.1, 0.8], [1.6, 0.0]], [[0, 0.0], [0.3, 0.7], [1.0, 0.0]], {"cover": 0.75, "grain": 0.5})

## A hole opens in the floor and the called creature rises out of its light.
static func gate(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var seconds: float = 1.9
	floor_light(k, m, 2.1, seconds, 1.4)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 3.0
	quad.orientation = PlaneMesh.FACE_Y
	var hole: MeshInstance3D = k.add("Hole", quad, k.shader("whirl", {"deep": (p[0] as Color) * 0.3, "tint": p[1], "core": p[2], "energy": 1.8}))
	hole.position.y = 0.05
	k.param(hole, "amount", [[0, 0.0], [0.04, 1.0], [1.4, 1.0], [1.8, 0.0]])
	k.param(hole, "open", [[0, 0.02], [0.03, 0.02, 0.4], [0.3, 1.0], [1.35, 0.95], [1.75, 0.05, 2.0]])
	k.param(hole, "turn", [[0, 0.0], [1.8, 1.7]])
	var shaft: MeshInstance3D = k.column("Shaft", 2.1, 2.7, Recipes.glow_ramp(p), 1.0, {})
	k.param(shaft, "amount", [[0, 0.0], [0.24, 0.0], [0.36, 1.0], [0.9, 0.75], [1.45, 0.0]])
	for index: int in 3:
		var ring: MeshInstance3D = k.band("Rise" + str(index), 1.25, 0.12, p[1], p[2], 1.7, {"breakup": 0.8, "along_scale": 6.0, "hard": 0.4, "cover": 0.6})
		var at: float = 0.26 + index * 0.17
		k.curve(ring, "position", [[at, Vector3(0, 0.08, 0), 0.7], [at + 0.7, Vector3(0, 1.9 - index * 0.25, 0)]])
		k.curve(ring, "scale", [[at, Vector3.ONE], [at + 0.7, Vector3.ONE * 0.55]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.08, 1.0], [at + 0.45, 0.6], [at + 0.7, 0.0]])
	k.emit("Souls", 34, 0.24, 0.8, Vector2(0.3, 0.75), k.motes(3, p[1], p[2], 2.0), {"from": "ring", "radius": 1.2, "inner": 0.4, "offset": Vector3(0, 0.05, 0), "spread": 4.0, "speed": Vector2(1.4, 3.8), "burst": 0.2, "stretch": 7.0, "spin": false})
	dust(k, "Breath", (p[0] as Color) * 0.5, (p[0] as Color).lerp(p[1], 0.6), 0.26, 1.35, 22, 0.55)
	if look.has("glyphs"):
		var values: Dictionary = colours(material(look["part_material"])["solid"])
		values.merge({"atlas": load("res://assets/sprites/fx/spell_glyphs.res"), "first": look["glyphs"][0], "choices": look["glyphs"][1], "recolour": 0.85})
		k.emit("Thrown", 16, 0.28, 1.0, Vector2(0.3, 0.5), k.shader("glyph", values), {"from": "ring", "radius": 0.8, "inner": 0.2, "offset": Vector3(0, 0.1, 0), "spread": 24.0, "speed": Vector2(4.0, 6.6), "gravity": Vector3(0, -11.0, 0), "turn": 340.0, "burst": 0.6, "scale": [[0, 0.8], [0.1, 1.0], [0.88, 1.0], [1, 0.0]]})

## Things pour down on the creature, bounce off it and lie on the floor.
static func rain(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	floor_light(k, m, maxf(1.7, look.get("area", 0.0)), 1.9, 1.0)
	var wide: float = maxf(1.0, look.get("area", 0.0) * 1.1)
	if (look["glyphs"] as Array).is_empty():
		var forms: Script = load("res://tools/vfx/spells/hd/forms.gd")
		for index: int in 3:
			k.emit("Dust" + str(index), 40, index * 0.12, 1.0, Vector2(0.16, 0.36), k.motes(index % 2 + 1, [Color(1.0, 0.45, 0.6), Color(0.5, 1.0, 0.8), Color(0.45, 0.6, 1.0)][index], WHITE, 2.0, 0.6), {"from": "ring", "radius": 0.75 * wide, "height": 0.8, "offset": Vector3(0, 2.4, 0), "direction": Vector3.DOWN, "spread": 12.0, "speed": Vector2(1.2, 2.6), "turn": 160.0, "burst": 0.1, "turbulence": 0.8})
		forms.accent(k, m, "Shed", 0.6, wide, 0.7, 26)
		return
	var values: Dictionary = {"atlas": load("res://assets/sprites/fx/spell_glyphs.res"), "first": look["glyphs"][0], "choices": look["glyphs"][1], "energy": 1.15, "flip": 1.0}
	k.emit("Fall", 46, 0.0, 0.42, Vector2(0.26, 0.42), k.shader("glyph", values), {"from": "ring", "radius": 0.75 * wide, "inner": 0.0, "height": 0.8, "offset": Vector3(0, 3.6, 0), "direction": Vector3.DOWN, "spread": 4.0, "speed": Vector2(6.0, 8.0), "gravity": Vector3(0, -6.0, 0), "turn": 300.0, "burst": 0.35, "scale": [[0, 0.7], [0.15, 1.0], [1, 1.0]]})
	k.emit("Bounce", 34, 0.3, 0.75, Vector2(0.24, 0.38), k.shader("glyph", values.duplicate()), {"from": "ring", "radius": 0.5 * wide, "inner": 0.1, "offset": Vector3(0, 0.75, 0), "spread": 55.0, "speed": Vector2(2.2, 4.6), "gravity": Vector3(0, -11.0, 0), "turn": 500.0, "burst": 0.5, "scale": [[0, 1.0], [0.9, 1.0], [1, 0.0]]})
	var still: Dictionary = values.duplicate()
	still["flip"] = 0.0
	k.emit("Lie", 24, 0.55, 1.15, Vector2(0.22, 0.34), k.shader("glyph", still), {"from": "ring", "radius": 1.25 * wide, "inner": 0.45, "height": 0.01, "offset": Vector3(0, 0.1, 0), "speed": Vector2.ZERO, "burst": 0.6, "scale": [[0, 0.0], [0.04, 1.2], [0.1, 1.0], [0.85, 1.0], [1, 0.0]]})
	for index: int in 3:
		var at: float = 0.3 + index * 0.14
		k.halo("Thud" + str(index), 0.7, 0.9, p[1], WHITE, 1.1, [[0, 0.0], [at - 0.01, 0.0], [at, 1.0], [at + 0.13, 0.0, 0.5]], 2.4, 0.9, 0.8)
	k.emit("Glint", 14, 0.35, 0.4, Vector2(0.3, 0.7), k.motes(1, p[1], WHITE, 2.8), {"from": "ring", "radius": 1.0, "inner": 0.1, "height": 0.9, "offset": Vector3(0, 0.6, 0), "burst": 0.0, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})
	dust(k, "Dust", Color(0.16, 0.13, 0.1), Color(0.5, 0.44, 0.35), 0.34, 0.7, 14, 0.5)

## One pack picture in the material's colours, over the head.
static func part_icon(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.8
	var values: Dictionary = colours(m["solid"])
	values.merge({"atlas": load("res://assets/sprites/fx/spell_glyphs.res"), "first": look["icon"], "recolour": 1.0, "energy": 1.15, "camera_pull": 1.0})
	var sign_node: MeshInstance3D = k.add("Sign", quad, k.shader("glyph", values))
	k.curve(sign_node, "position", [[0, Vector3(0, 1.7, 0)], [0.36, Vector3(0, 1.7, 0), 0.4], [0.5, Vector3(0, 2.25, 0)], [1.35, Vector3(0, 2.3, 0)]])
	k.curve(sign_node, "scale", [[0, Vector3.ONE * 0.001], [0.36, Vector3.ONE * 0.001, 0.4], [0.46, Vector3.ONE * 1.35], [0.56, Vector3.ONE], [1.3, Vector3.ONE], [1.45, Vector3(1.4, 0.001, 1.0)]])
	k.halo("SignLight", 0.65, 2.25, m["light"][1], m["light"][2], 0.8, [[0, 0.0], [0.38, 0.0], [0.46, 1.0], [0.7, 0.5], [1.4, 0.0]], 2.2, 0.4, 0.8)

static func part_spikes(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var values: Dictionary = colours(m["solid"])
	values.merge({"energy": 1.0, "vein": 0.05, "rim": 0.2, "veil": 1.0})
	for index: int in 9:
		var angle: float = index * TAU / 9.0 + 0.2
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var tall: float = (1.0 if sin(angle) < 0.3 else 0.55) * (0.85 + 0.3 * (index % 3))
		var points: Array[Vector3] = []
		# A rib: it leaves the rim outward and bends in over the hole.
		for step: int in 14:
			var t: float = step / 13.0
			points.append(out * (1.28 + 0.32 * sin(t * 2.4) - 0.55 * t * t) + Vector3.UP * (t * tall * 1.15 - 0.05))
		var look_values: Dictionary = colours(m["solid"])
		look_values.merge({"thick": 0.085})
		var rib: MeshInstance3D = k.add("Rib" + str(index), tube(points, 0.085, 5), k.shader("strand", look_values))
		var at: float = 0.2 + index * 0.02
		k.param(rib, "head", [[0, 0.0], [at, 0.0, 0.45], [at + 0.16, 1.16]])
		k.param(rib, "dissolve", [[0, 0.0], [1.3, 0.0], [1.6, 1.05]])

static func part_leaves(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var values: Dictionary = {"atlas": load("res://assets/sprites/fx/spell_glyphs.res"), "first": 16, "choices": 4, "energy": 1.1, "flip": 0.7}
	k.emit("Leaves", 26, 0.12, 1.1, Vector2(0.16, 0.32), k.shader("glyph", values), {"from": "ring", "radius": 0.7, "inner": 0.4, "height": 1.0, "offset": Vector3(0, 0.6, 0), "spread": 60.0, "speed": Vector2(0.8, 2.2), "damping": Vector2(1, 2), "gravity": Vector3(0, -1.6, 0), "turn": 220.0, "burst": 0.4, "turbulence": 0.8, "scale": [[0, 0.3], [0.15, 1.0], [0.85, 0.9], [1, 0.0]]})

static func part_crack(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.mark("Broken", 1.5, Color(0.05, 0.035, 0.03), m["light"][1], 0.8, [[0, 0.0], [0.02, 0.0], [0.12, 0.9], [1.2, 0.8], [1.65, 0.0]], [[0, 0.0], [0.08, 0.9], [0.7, 0.0]], {"cover": 0.8, "grain": 1.0})
	dust(k, "Dirt", Color(0.12, 0.08, 0.06), Color(0.4, 0.3, 0.2), 0.02, 1.1, 14, 0.55)
