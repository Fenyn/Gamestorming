extends SceneTree
## Writes scenes/fx/spells/hd/*.tscn. Run after a C# build.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const OUTPUT: String = "res://scenes/fx/spells/hd/"
## Name: [recipe, seconds, argument]
const IMPACTS: Dictionary = {
	"fireball": ["fireball", 3.0], "frostbite": ["frostbite", 2.3], "heal": ["heal", 1.5], "lay-on-hands": ["lay_on_hands", 1.4],
	"force-shard": ["force_impact", 0.8], "ping-force": ["force_ping", 0.45], "stone-hit": ["stone_impact", 2.4], "rage": ["rage", 2.6], "haste": ["haste", 1.35],
}
## What the game does around an effect. beats: [seconds, camera trauma]. hold: the pause on contact, hold_at: when it starts. shove: metres.
## flash: colour on the creature, alpha is its share of the drawing. veil: how far the board darkens. A key left out is off.
const WEIGHT: Dictionary = {
	"fireball": {"beats": [[0.0, 0.75]], "hold": 0.10, "shove": 0.42, "flash": Color(1.6, 1.1, 0.55, 0.85), "flash_seconds": 0.12, "veil": 0.75},
	"stone-hit": {"beats": [[0.0, 0.42]], "hold": 0.08, "shove": 0.34, "flash": Color(1.3, 1.15, 0.9, 0.7), "flash_seconds": 0.05, "veil": 0.45},
	"frostbite": {"beats": [[0.12, 0.2], [0.74, 0.3]], "hold": 0.0, "shove": 0.0, "flash": Color(0.25, 0.6, 1.15, 0.6), "flash_seconds": 0.72, "veil": 0.55},
	"force-shard": {"beats": [[0.0, 0.34]], "hold": 0.07, "shove": 0.26, "flash": Color(1.2, 1.0, 1.7, 0.85), "flash_seconds": 0.05, "veil": 0.5},
	"ping-force": {"beats": [[0.0, 0.16]], "flash": Color(1.2, 1.0, 1.7, 0.6)},
	"rage": {"beats": [[0.18, 0.45], [0.8, 0.28]], "hold": 0.08, "hold_at": 0.23, "flash": Color(1.5, 0.05, 0.05, 0.6), "flash_seconds": 1.4, "veil": 0.6},
	"heal": {"flash": Color(0.7, 1.4, 0.7, 0.5), "flash_seconds": 0.2, "veil": 0.4},
	"lay-on-hands": {"flash": Color(1.5, 1.2, 0.7, 0.55), "flash_seconds": 0.2, "veil": 0.5},
	"haste": {"flash": Color(1.2, 0.95, 0.45, 0.4), "flash_seconds": 0.35, "veil": 0.4},
}
## The looks for spells without an effect of their own, one scene for each colour.
const DEFAULTS: Dictionary = {"boon": ["default_boon", 1.25], "hex": ["default_hex", 1.4], "circle": ["default_circle", 1.8], "strike": ["default_strike", 1.5]}
const TRADITIONS: Array[String] = ["arcane", "divine", "occult", "primal"]
const STRIKES: Array[String] = ["arcane", "divine", "occult", "primal", "fire", "frost", "force", "earth", "acid", "void"]
const DEFAULT_WEIGHT: Dictionary = {
	"boon": {"flash_seconds": 0.2, "flash": 0.35, "veil": 0.35},
	"hex": {"beats": [[0.16, 0.2]], "flash_seconds": 0.35, "flash": 0.5, "veil": 0.45},
	"circle": {"beats": [[0.3, 0.16]], "veil": 0.45},
	"strike": {"beats": [[0.0, 0.3]], "hold": 0.06, "shove": 0.22, "flash_seconds": 0.05, "flash": 0.75, "veil": 0.4},
}
## Spells made from parts: one line each in looks.txt. TUNED holds what a line can't say.
const LOOK_FILE: String = "res://tools/vfx/spells/hd/looks.txt"
const ABILITY_FILE: String = "res://tools/vfx/spells/hd/abilities.txt"
const ICONS: Dictionary = {"coin": 0, "eye": 24, "ear": 25, "skull": 26, "bolt": 27, "heart": 28, "shield": 29, "arrow": 30, "book": 31, "sword": 32, "mask": 33, "hand": 34, "drop": 35, "hourglass": 37, "axe": 38}
const TUNED: Dictionary = {
	"paralyze": {"glowing": true, "links": 22.0},
	"summon-undead": {"part_material": "bone", "glyphs": [8, 7]},
	"unexpected-windfall": {"parts": [], "glyphs": [0, 8]}, "phantasmal-treasure": {"parts": [], "glyphs": [0, 8]},
	"soothing-blossoms": {"glyphs": [16, 4]}, "faerie-dust": {"material": "illusion", "glyphs": []},
	"instant-armor": {"closing": true}, "pave-ground": {"paving": true}, "dividing-trench": {"trench": true},
	"enthrall": {"face": 2}, "darkvision": {"face": 2}, "schadenfreude": {"face": 1}, "horrific-visage": {"face": 1}, "debilitating-terror": {"face": 3},
	"pest-form": {"flyer": 43, "flyer_size": Vector2(0.2, 0.32)}, "insect-form": {"flyer": 42}, "summon-fey": {"flyer": 42}, "helpful-wood-spirits": {"flyer": 42},
	"albatross-curse": {"flyer": 40, "flyer_size": Vector2(0.45, 0.62)}, "scholarly-recollection": {"flyer": 44, "dye": 0.0}, "vomit-swarm": {"parts": ["swarm"], "flyer": 43},
	"deja-vu": {"backwards": true}, "curse-of-lost-time": {"backwards": true}, "word-of-truth": {"paper": true},
	"flurry-of-blows+": {"low": true}, "confident-finisher": {"count": 3},
	"recall-knowledge": {"sign": 31}, "tap-into-blood-recall-knowledge": {"sign": 31}, "battle-assessment": {"sign": 32}, "analyze-weakness": {"sign": 28}, "exploit-vulnerability": {"sign": 26}, "predictable": {"sign": 37}, "seek-illusory-creature": {"sign": 33}, "watch-your-back+": {"sign": 25},
	"sly-disarm": {"parts": [], "sign": 32}, "steal": {"sign": 0}, "parry": {"blades": 1}, "dueling-parry": {"blades": 1}, "throw-weapon": {"thrown": true}, "quick-draw-throw": {"thrown": true}, "skirmish-strike-throw": {"thrown": true}, "rebounding-toss": {"thrown": true}, "furious-finish-throw": {"thrown": true}, "plant-evidence": {"sign": 44},
	"terrifying-croak": {"pulses": 2, "gap": 0.3, "width": 0.18, "high": 0.0, "torn": 4}, "regal-shriek": {"pulses": 5, "gap": 0.085, "width": 0.07, "high": 1.0, "needles": 10},
	"roar": {"pulses": 3, "gap": 0.2, "width": 0.2, "high": 0.2, "torn": 5}, "challenging-shriek": {"pulses": 3, "gap": 0.13, "width": 0.12, "high": 0.4, "torn": 6},
	"bloodcurdling-screech": {"pulses": 4, "gap": 0.11, "width": 0.09, "high": 0.8, "needles": 18}, "screeching-advance": {"pulses": 4, "gap": 0.11, "width": 0.09, "high": 0.8, "needles": 18},
	"tremor": {"hollow": 1.0},
	"worry": {"shake": 0.5}, "gnaw": {"snaps": 2}, "consume-flesh": {"snaps": 3},
	"constrict": {"links": 18.0}, "wrap-in-coils": {"links": 18.0}, "coil": {"links": 18.0},
	"piteous-moan": {"pulses": 2, "gap": 0.34, "width": 0.16, "high": 0.0, "torn": 3}, "battle-cry": {"pulses": 3, "gap": 0.16, "width": 0.18, "high": 0.2, "torn": 6}, "bark-orders": {"pulses": 3, "gap": 0.12, "width": 0.08, "high": 0.4},
	"courageous-anthem": {"flyer": 45, "flap": 0.0, "area": 1.3, "count": 8.0},
	"kgalaserkes-axes": {"icon": 38}, "mad-monkeys": {"icon": 34}, "blur": {"parts": ["fade", "orbit"]},
}
const SECONDS: Dictionary = {"coil": 1.85, "spikes": 1.75, "shell": 1.6, "fade": 1.6, "drain": 1.75, "gate": 2.0, "rain": 1.95}
const LOOK_WEIGHT: Dictionary = {
	"cleave": {"beats": [[0.0, 0.7], [0.1, 0.35]], "flash_seconds": 0.07, "flash": 0.85, "veil": 0.45, "hold": 0.09, "shove": 0.34},
	"crossed": {"beats": [[0.0, 0.26], [0.13, 0.36], [0.25, 0.42]], "flash_seconds": 0.05, "flash": 0.75, "veil": 0.35, "hold": 0.06, "hold_at": 0.17, "shove": 0.18},
	"pummel": {"beats": [[0.0, 0.18], [0.075, 0.18], [0.15, 0.36]], "flash_seconds": 0.05, "flash": 0.75, "hold": 0.05, "shove": 0.16},
	"guard": {"beats": [[0.16, 0.16]], "flash_seconds": 0.12, "flash": 0.4, "veil": 0.3},
	"shout": {"beats": [[0.02, 0.34], [0.18, 0.2]], "veil": 0.45},
	"dragonfire": {"beats": [[0.0, 0.45], [0.2, 0.35], [0.42, 0.3]], "veil": 0.75},
	"spew": {"beats": [[0.0, 0.3], [0.24, 0.3], [0.36, 0.2]], "flash_seconds": 0.1, "veil": 0.55},
	"splinters": {"beats": [[0.0, 0.3], [0.14, 0.34], [0.24, 0.2]], "veil": 0.4},
	"mucus": {"beats": [[0.0, 0.5], [0.22, 0.2]], "veil": 0.5},
	"boulder": {"beats": [[0.1, 0.55], [0.38, 0.36], [0.62, 0.3], [0.95, 0.6]], "veil": 0.4},
	"tremor": {"beats": [[0.0, 0.7], [0.18, 0.5], [0.34, 0.35]], "veil": 0.45},
	"filth": {"beats": [[0.05, 0.4], [0.36, 0.3]], "veil": 0.45},
	"strand": {"beats": [[0.2, 0.26]], "veil": 0.45},
	"roar": {"beats": [[0.02, 0.55], [0.2, 0.4], [0.4, 0.3]], "veil": 0.6},
	"drumming": {"beats": [[0.02, 0.22], [0.15, 0.24], [0.28, 0.28], [0.41, 0.32], [0.54, 0.6]], "veil": 0.45},
	"hooves": {"beats": [[0.0, 0.3], [0.09, 0.24]]},
	"chomp": {"beats": [[0.12, 0.45]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.07, "hold_at": 0.12, "shove": 0.08},
	"roll": {"beats": [[0.06, 0.4], [0.3, 0.3], [0.54, 0.3]], "flash_seconds": 0.08, "flash": 0.6, "veil": 0.4},
	"slick": {"beats": [[0.0, 0.12]]},
	"dash": {},
	"paint": {"beats": [[0.0, 0.3]], "flash_seconds": 0.1, "flash": 0.5, "veil": 0.2},
	"snare": {"beats": [[0.05, 0.14], [0.23, 0.14], [0.41, 0.3]], "veil": 0.2},
	"grease": {"beats": [[0.05, 0.2]], "veil": 0.3},
	"glare": {"beats": [[0.16, 0.4]], "veil": 0.35},
	"dustup": {"beats": [[0.05, 0.12]], "veil": 0.25},
	"jangle": {"beats": [[0.02, 0.14], [0.24, 0.14], [0.55, 0.18]], "veil": 0.35},
	"earworm": {"beats": [[0.16, 0.08]], "flash_seconds": 0.12, "flash": 0.3},
	"stamp": {"beats": [[0.02, 0.4], [0.17, 0.5], [0.5, 0.45], [0.65, 0.6]], "veil": 0.55},
	"hunted": {"beats": [[0.0, 0.16], [0.14, 0.2], [0.44, 0.2], [0.58, 0.26]], "flash_seconds": 0.7, "flash": 0.5},
	"jackfire": {"beats": [[0.06, 0.3]], "veil": 0.65},
	"rupture": {"beats": [[0.12, 0.7], [0.34, 0.3]], "veil": 0.5},
	"queasy": {"flash_seconds": 0.6, "flash": 0.5},
	"quail": {"flash_seconds": 0.4, "flash": 0.4},
	"anthem": {"beats": [[0.1, 0.12]], "flash_seconds": 0.25, "flash": 0.35, "veil": 0.3},
	"thrust": {"beats": [[0.0, 0.34]], "flash_seconds": 0.06, "flash": 0.8, "veil": 0.25, "hold": 0.06, "shove": 0.2},
	"sweep": {"beats": [[0.02, 0.36]], "flash_seconds": 0.06, "flash": 0.75, "veil": 0.3, "hold": 0.05, "shove": 0.2},
	"smash": {"beats": [[0.0, 0.6], [0.09, 0.3]], "flash_seconds": 0.07, "flash": 0.85, "veil": 0.4, "hold": 0.09, "shove": 0.12},
	"shot": {"beats": [[0.0, 0.26]], "flash_seconds": 0.05, "flash": 0.75, "hold": 0.04, "shove": 0.16},
	"rend": {"beats": [[0.0, 0.3], [0.06, 0.26]], "flash_seconds": 0.06, "flash": 0.8, "veil": 0.3, "hold": 0.06, "shove": 0.16},
	"yank": {"beats": [[0.03, 0.22], [0.18, 0.2]], "flash_seconds": 0.06, "flash": 0.6, "hold": 0.05},
	"push": {"beats": [[0.02, 0.34]], "veil": 0.2},
	"feint": {"flash_seconds": 0.2, "flash": 0.3, "veil": 0.2},
	"stance": {"beats": [[0.26, 0.2]], "flash_seconds": 0.2, "flash": 0.4, "veil": 0.35},
	"study": {"flash_seconds": 0.2, "flash": 0.25, "veil": 0.35},
	"imbue": {"beats": [[0.7, 0.14]], "flash_seconds": 0.2, "flash": 0.3, "veil": 0.35},
	"charge": {"beats": [[0.0, 0.5], [0.08, 0.25]], "flash_seconds": 0.07, "flash": 0.85, "veil": 0.35, "hold": 0.08, "shove": 0.32},
	"daze": {"beats": [[0.0, 0.4]], "flash_seconds": 0.08, "flash": 0.8, "veil": 0.25, "hold": 0.08, "shove": 0.1},
	"filch": {"beats": [[0.08, 0.1]]},
	"dread": {"beats": [[0.14, 0.2]], "flash_seconds": 0.7, "flash": 0.5},
	"reticle": {"beats": [[0.36, 0.2]], "flash_seconds": 0.12, "flash": 0.45, "veil": 0.45},
	"coil": {"beats": [[0.4, 0.28]], "flash_seconds": 0.5, "flash": 0.45, "veil": 0.5, "hold": 0.06, "hold_at": 0.42},
	"spikes": {"beats": [[0.08, 0.5]], "flash_seconds": 0.06, "flash": 0.7, "veil": 0.55, "hold": 0.07, "hold_at": 0.16, "shove": 0.1},
	"shell": {"beats": [[0.4, 0.14]], "flash_seconds": 0.25, "flash": 0.35, "veil": 0.4},
	"fade": {"veil": 0.4, "vanish": 0.6},
	"drain": {"beats": [[0.04, 0.36], [0.32, 0.16]], "flash_seconds": 0.5, "flash": 0.6, "veil": 0.6, "hold": 0.07},
	"gate": {"beats": [[0.26, 0.3]], "veil": 0.55},
	"orbit": {"flash_seconds": 0.25, "flash": 0.25, "veil": 0.35},
	"crest": {"beats": [[0.42, 0.14]], "flash_seconds": 0.35, "flash": 0.4, "veil": 0.4},
	"waves": {"beats": [[0.05, 0.22]], "flash_seconds": 0.2, "flash": 0.35, "veil": 0.4},
	"burst": {"beats": [[0.03, 0.5]], "flash_seconds": 0.08, "flash": 0.75, "veil": 0.55, "hold": 0.07, "shove": 0.24},
	"breath": {"beats": [[0.0, 0.4], [0.18, 0.25]], "flash_seconds": 0.1, "flash": 0.7, "veil": 0.55, "hold": 0.05, "shove": 0.22},
	"pillar": {"beats": [[0.08, 0.24]], "flash_seconds": 0.4, "flash": 0.45, "veil": 0.5},
	"swirl": {"beats": [[0.15, 0.2]], "flash_seconds": 0.3, "flash": 0.3, "veil": 0.4},
	"grow": {"beats": [[0.5, 0.26]], "flash_seconds": 0.5, "flash": 0.45, "veil": 0.45},
	"pull": {"beats": [[0.72, 0.34]], "flash_seconds": 0.12, "flash": 0.5, "veil": 0.5, "hold": 0.06, "hold_at": 0.72},
	"wall": {"beats": [[0.1, 0.3]], "veil": 0.45},
	"cloud": {"veil": 0.4},
	"slash": {"beats": [[0.06, 0.26], [0.16, 0.24], [0.26, 0.26]], "flash_seconds": 0.05, "flash": 0.75, "veil": 0.45, "hold": 0.06, "shove": 0.18},
	"shatter": {"beats": [[0.33, 0.42]], "flash_seconds": 0.1, "flash": 0.6, "veil": 0.5, "hold": 0.06, "hold_at": 0.33},
	"pool": {"beats": [[0.03, 0.16]], "veil": 0.4},
	"web": {"beats": [[0.05, 0.2]], "veil": 0.4},
	"wings": {"beats": [[0.34, 0.18]], "flash_seconds": 0.3, "flash": 0.35, "veil": 0.45},
	"maw": {"beats": [[0.24, 0.6]], "flash_seconds": 0.08, "flash": 0.8, "veil": 0.6, "hold": 0.1, "hold_at": 0.24},
	"grasp": {"beats": [[0.4, 0.4]], "flash_seconds": 0.4, "flash": 0.5, "veil": 0.5, "hold": 0.07, "hold_at": 0.4},
	"tethers": {"beats": [[0.24, 0.24], [0.4, 0.2]], "flash_seconds": 0.4, "flash": 0.4, "veil": 0.45, "hold": 0.05, "hold_at": 0.4},
	"cage": {"beats": [[0.42, 0.36]], "flash_seconds": 0.2, "flash": 0.35, "veil": 0.5, "hold": 0.05, "hold_at": 0.42},
	"lances": {"beats": [[0.13, 0.26], [0.24, 0.24], [0.36, 0.28]], "flash_seconds": 0.08, "flash": 0.65, "veil": 0.5, "hold": 0.05, "hold_at": 0.13, "shove": 0.12},
	"drop": {"beats": [[0.2, 0.7]], "flash_seconds": 0.08, "flash": 0.7, "veil": 0.55, "hold": 0.09, "hold_at": 0.2, "shove": 0.1},
	"sky": {"beats": [[0.04, 0.5], [0.17, 0.36], [0.36, 0.42]], "flash_seconds": 0.1, "flash": 0.85, "veil": 0.75, "hold": 0.06, "hold_at": 0.05},
	"bloom": {"flash_seconds": 0.3, "flash": 0.25, "veil": 0.4},
	"panes": {"beats": [[1.15, 0.16]], "veil": 0.45},
	"dial": {"beats": [[0.62, 0.2], [0.98, 0.14]], "flash_seconds": 0.4, "flash": 0.35, "veil": 0.55},
	"script": {"beats": [[0.7, 0.16]], "flash_seconds": 0.3, "flash": 0.35, "veil": 0.5},
	"tide": {"beats": [[0.3, 0.4]], "flash_seconds": 0.1, "flash": 0.4, "veil": 0.4, "shove": 0.12},
	"flock": {"veil": 0.35},
	"tree": {"beats": [[0.08, 0.3]], "veil": 0.4},
	"stars": {"flash_seconds": 0.3, "flash": 0.25, "veil": 0.65},
	"bubbles": {"veil": 0.35},
	"crown": {"beats": [[0.05, 0.4]], "flash_seconds": 0.08, "flash": 0.6, "veil": 0.45, "hold": 0.05, "shove": 0.14},
	"flames": {"beats": [[0.05, 0.26]], "flash_seconds": 0.5, "flash": 0.4, "veil": 0.6},
	"rift": {"beats": [[0.3, 0.36], [1.38, 0.2]], "veil": 0.6},
	"loom": {"beats": [[0.52, 0.4]], "flash_seconds": 0.4, "flash": 0.4, "veil": 0.7},
	"curtains": {"veil": 0.55},
	"slabs": {"beats": [[0.08, 0.4], [0.3, 0.24]], "veil": 0.4},
	"net": {"beats": [[0.26, 0.34], [0.5, 0.2]], "flash_seconds": 0.06, "flash": 0.3, "veil": 0.4, "hold": 0.05, "hold_at": 0.26},
	"blast": {"beats": [[0.0, 0.65]], "flash_seconds": 0.1, "flash": 0.9, "veil": 0.6, "hold": 0.08, "shove": 0.3},
	"fountain": {"beats": [[0.04, 0.28]], "veil": 0.4},
	"shafts": {"flash_seconds": 0.5, "flash": 0.3, "veil": 0.6},
	"solid": {"beats": [[0.6, 0.18]], "flash_seconds": 0.3, "flash": 0.35, "veil": 0.5},
	"stack": {"beats": [[1.2, 0.3]], "flash_seconds": 0.2, "flash": 0.45, "veil": 0.5},
	"rain": {"beats": [[0.3, 0.26], [0.44, 0.2], [0.58, 0.14]], "flash_seconds": 0.06, "flash": 0.5, "veil": 0.4},
}
const BOLTS: Dictionary = {"fire": ["fire", "fire", 1], "force": ["force", "force", 3], "stone": ["earth", "stone", 1],
	"arcane": ["arcane", "spark", 1], "divine": ["divine", "spark", 1], "occult": ["occult", "spark", 1], "primal": ["primal", "spark", 1],
	"frost": ["frost", "spark", 1], "earth": ["earth", "stone", 1], "acid": ["acid", "spark", 1], "void": ["void", "spark", 1], "bolt": ["force", "spark", 1], "shadow": ["shadow", "spark", 1], "spirit": ["spirit", "spark", 1], "metal": ["metal", "spark", 1], "water": ["water", "drop", 1],
	"spear": ["blood", "spark", 1], "blood": ["blood", "drop", 5], "drain-shadow": ["shadow", "drop", 5], "drain-sand": ["sand", "drop", 5], "drain-void": ["void", "drop", 5],
	"drain-vitality": ["vitality", "drop", 5], "drain-time": ["time", "drop", 5], "drain-divine": ["divine", "drop", 5], "drain-fire": ["fire", "drop", 5]}
const PARTICLE_LIMIT: int = 200

func _initialize() -> void:
	var recipes: Script = Recipes
	for name: String in IMPACTS:
		var kit: Kit = Kit.new("Effect")
		recipes.call(IMPACTS[name][0], kit)
		save_effect(name, kit, float(IMPACTS[name][1]))
	for look: String in DEFAULTS:
		for colour: String in (STRIKES if look == "strike" else TRADITIONS):
			var kit: Kit = Kit.new("Effect")
			recipes.call(DEFAULTS[look][0], kit, colour)
			var weight: Dictionary = (DEFAULT_WEIGHT[look] as Dictionary).duplicate()
			if weight.has("flash"):
				var tint: Color = (Recipes.PALETTES[colour][1] as Color) * 1.3
				tint.a = weight["flash"]
				weight["flash"] = tint
			save_effect(colour + "-" + look, kit, float(DEFAULTS[look][1]), weight)
	var looks: Dictionary = read_looks()
	for name: String in looks:
		save_look(name, looks[name])
	var abilities: Dictionary = read_looks(ABILITY_FILE)
	for name: String in abilities:
		save_look("feat-" + name.replace("+", "-2"), abilities[name])
	write_abilities(abilities)
	write_table(looks)
	for element: String in Recipes.PALETTES:
		var kit: Kit = Kit.new("Effect")
		Recipes.casting(kit, element)
		save_effect("cast-" + element, kit, 0.85)
		kit = Kit.new("Effect")
		Recipes.hand(kit, element)
		save_effect("hand-" + element, kit, 0.6)
	for name: String in BOLTS:
		save_bolt(name)
	print("HD VFX BUILD: PASS")
	quit()

func save_look(name: String, look: Dictionary) -> void:
	var kit: Kit = Kit.new("Effect")
	Shapes.compose(kit, look)
	var weight: Dictionary = (LOOK_WEIGHT[look["shape"]] as Dictionary).duplicate()
	if weight.has("flash"):
		var tint: Color = (Shapes.material(look["material"])["light"][1] as Color) * 1.3
		tint.a = weight["flash"]
		weight["flash"] = tint
	save_effect(name, kit, float(SECONDS.get(look["shape"], 1.95)), weight)

## A line becomes {material, shape, parts, icon, area}. A cone is always a breath; a line spell runs its length.
static func read_looks(path: String = LOOK_FILE) -> Dictionary:
	var looks: Dictionary = {}
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		if line.begins_with("#"):
			continue
		var r: PackedStringArray = line.split(" ", false)
		var look: Dictionary = {"material": r[1], "shape": r[2], "parts": [], "turn": float(r[0].hash() % 97 + 1) / 98.0}
		if r[3].begins_with("icon:"):
			var icon: String = r[3].trim_prefix("icon:")
			if icon == "halo":
				look["halo"] = true
			else:
				look["icon"] = ICONS[icon]
				# The orbiting pictures are the icon.
				if r[2] not in ["orbit", "drop"]:
					look["parts"] = ["icon"]
		elif r[3] != "-":
			look["parts"] = [r[3]]
		if r[5].begins_with("burst"):
			look["area"] = float(r[5].trim_prefix("burst"))
		elif r[5].begins_with("emanation"):
			look["area"] = float(r[5].trim_prefix("emanation")) + 0.5
		elif r[5].begins_with("cone"):
			look["area"] = float(r[5].trim_prefix("cone")) * 0.5
			if path == LOOK_FILE:
				look["shape"] = "breath"
		elif r[5].begins_with("line"):
			look["length"] = float(r[5].trim_prefix("line"))
		look["arrival"] = r[4]
		look["footprint"] = r[5]
		look["wall"] = r[2] == "wall" and r[5] == "-"
		if r.size() > 6:
			look["floor"] = r[6]
		look.merge(TUNED.get(r[0], {}), true)
		looks[r[0]] = look
	return looks

## The same table for the game: which spell plays which scene, and how it arrives.
const TABLE: String = "res://scripts/fx/SpellVfxLooks.cs"
## Materials that gather light in another one's colours at the caster.
const CASTS: Dictionary = {"mist": "wind", "coral": "water", "hide": "earth"}
const FLIGHTS: Dictionary = {"force": "bolt", "blood": "spear", "arcane": "arcane"}
func write_table(looks: Dictionary) -> void:
	var lines: PackedStringArray = ["// Written by tools/vfx/spells/hd/build.gd from looks.txt. Change that file and run the build.",
		"namespace Ungilded.Fx;", "", "public static partial class SpellVfxCatalog", "{",
		"    private static (string Id, string Cast, string? Bolt, string? Drain, bool Area, float Radius, bool Aimed, bool Wall)[] Looks => new (string, string, string?, string?, bool, float, bool, bool)[]", "    {"]
	for name: String in looks:
		var look: Dictionary = looks[name]
		var material: String = look["material"]
		var footprint: String = look["footprint"]
		var radius: float = 0.0
		if footprint.begins_with("burst"):
			radius = footprint.trim_prefix("burst").to_float()
		elif footprint.begins_with("cone") or footprint.begins_with("line"):
			radius = footprint.substr(4).to_float() * 0.5
		elif footprint.begins_with("cube") or footprint.begins_with("square"):
			radius = 1.0
		var bolt: String = "null"
		if look["arrival"] in ["ray", "bolt", "lob"]:
			var flight: String = FLIGHTS.get(material, material)
			assert(BOLTS.has(flight), name)
			bolt = '"' + flight + '"'
		var drain: String = "null"
		if look["shape"] == "drain":
			drain = '"blood"' if material == "blood" else '"drain-' + material + '"'
			assert(BOLTS.has(drain.trim_prefix('"').trim_suffix('"')), name)
		var cast: String = CASTS.get(material, material)
		assert(Recipes.PALETTES.has(cast), name)
		lines.append('        ("%s", "%s", %s, %s, %s, %sf, %s, %s),' % [name, cast, bolt, drain, "false" if footprint == "-" else "true",
			String.num(radius), "true" if footprint.begins_with("cone") or footprint.begins_with("line") else "false", "true" if look["wall"] else "false"])
	lines.append_array(["    };", "}", ""])
	var file: FileAccess = FileAccess.open(TABLE, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()

const ABILITY_TABLE: String = "res://scripts/fx/AbilityVfxLooks.cs"
func write_abilities(abilities: Dictionary) -> void:
	var lines: PackedStringArray = ["// Written by tools/vfx/spells/hd/build.gd from abilities.txt. Change that file and run the build.",
		"namespace Ungilded.Fx;", "", "public static partial class SpellVfxCatalog", "{",
		"    private static readonly System.Collections.Generic.Dictionary<string, AbilityVfxLook> AbilityLooks = new()", "    {"]
	for name: String in abilities:
		if name.ends_with("+"):
			continue
		var look: Dictionary = abilities[name]
		var footprint: String = look["footprint"]
		var ahead: float = footprint.trim_prefix("cone").to_float() * 0.5
		for kind: String in ["emanation", "burst", "line"]:
			if footprint.begins_with(kind):
				ahead = footprint.trim_prefix(kind).to_float()
		lines.append('        ["%s"] = new("hd-feat-%s", %s, AbilityVfxMoment.%s, %sf),' % [name, name, '"hd-feat-%s-2"' % name if abilities.has(name + "+") else "null", (look["arrival"] as String).capitalize().replace(" ", ""), String.num(ahead)])
	lines.append_array(["    };", "}", ""])
	var file: FileAccess = FileAccess.open(ABILITY_TABLE, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()

func save_effect(name: String, kit: Kit, seconds: float, own_weight: Dictionary = {}) -> void:
	var wrapper: Node3D = Node3D.new()
	wrapper.name = name.to_pascal_case()
	wrapper.set_script(load("res://scripts/fx/StockSpellFx.cs"))
	wrapper.set("Family", name)
	wrapper.set("Lifetime", seconds)
	var weight: Dictionary = WEIGHT.get(name, own_weight)
	var beats: Array[Vector2] = []
	for beat: Array in weight.get("beats", []):
		beats.append(Vector2(beat[0], beat[1]))
	wrapper.set("Beats", beats)
	wrapper.set("HoldSeconds", weight.get("hold", 0.0))
	wrapper.set("HoldAt", weight.get("hold_at", 0.05))
	wrapper.set("Shove", weight.get("shove", 0.0))
	wrapper.set("Flash", weight.get("flash", Color.TRANSPARENT))
	wrapper.set("FlashSeconds", weight.get("flash_seconds", 0.08))
	wrapper.set("Vanish", weight.get("vanish", 0.0))
	wrapper.set("Veil", weight.get("veil", 0.0))
	var effect: Node3D = kit.finish()
	wrapper.add_child(effect)
	own(effect, wrapper)
	wrapper.set("Effect", effect)
	wrapper.set("TimelineEmitters", paths(wrapper, "GPUParticles3D"))
	wrapper.set("Animations", paths(wrapper, "AnimationPlayer"))
	wrapper.set("Lights", paths(wrapper, "Light3D"))
	assert(kit.animation.length <= seconds, name + " timeline runs past its lifetime")
	write(name, wrapper)

func save_bolt(name: String) -> void:
	var config: Array = BOLTS[name]
	var kit: Kit = Kit.new("Effect")
	var heads: Array[NodePath] = []
	var wrapper: Node3D = Node3D.new()
	wrapper.name = (name + "-bolt").to_pascal_case()
	wrapper.set_script(load("res://scripts/fx/SpellBoltFx.cs"))
	for index: int in int(config[2]):
		var head: Node3D = Recipes.bolt_head(kit, "Head" + str(index), config[0], config[1])
		Recipes.bolt_trail(kit, head, config[0], config[1])
	var effect: Node3D = kit.finish()
	wrapper.add_child(effect)
	own(effect, wrapper)
	for index: int in int(config[2]):
		heads.append(wrapper.get_path_to(effect.get_node("Head" + str(index))))
	wrapper.set("Heads", heads)
	wrapper.set("Animation", effect.get_node("LayersAnim"))
	wrapper.set("Straight", int(config[2]) == 1)
	if int(config[2]) == 5:
		wrapper.set("MetresPerSecond", 8.0)
		wrapper.set("MinSeconds", 0.35)
		wrapper.set("MaxSeconds", 0.7)
	write("bolt-" + name, wrapper)

func paths(wrapper: Node3D, type: String) -> Array[NodePath]:
	var found: Array[NodePath] = []
	for node: Node in wrapper.find_children("*", type, true, false):
		found.append(wrapper.get_path_to(node))
	return found

func own(node: Node, wrapper: Node3D) -> void:
	node.owner = wrapper
	if node is GPUParticles3D:
		var emitter: GPUParticles3D = node as GPUParticles3D
		emitter.emitting = false
		emitter.local_coords = not emitter.get_meta("world", false)
		emitter.visibility_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18))
	for child: Node in node.get_children():
		own(child, wrapper)

func write(name: String, wrapper: Node3D) -> void:
	var count: int = 0
	for node: Node in wrapper.find_children("*", "GPUParticles3D", true, false):
		count += (node as GPUParticles3D).amount
	var lights: int = wrapper.find_children("*", "Light3D", true, false).size()
	print("  ", name, ": ", count, " particles, ", lights, " lights")
	assert(lights <= 1)
	var packed: PackedScene = PackedScene.new()
	assert(packed.pack(wrapper) == OK)
	assert(ResourceSaver.save(packed, OUTPUT + name + ".tscn") == OK)
	wrapper.free()

## Puts every scene of this folder in the library the combat scene already loads.
static func register(lines: Array[String], effects: Array[String], links: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(OUTPUT):
		if not file.ends_with(".tscn"):
			continue
		var name: String = "hd-" + file.get_basename()
		lines.append('[ext_resource type="PackedScene" path="' + OUTPUT + file + '" id="' + name + '"]')
		(links if name.begins_with("hd-bolt-") else effects).append('"' + name + '": ExtResource("' + name + '")')
