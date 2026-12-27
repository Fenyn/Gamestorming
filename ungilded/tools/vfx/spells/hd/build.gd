extends SceneTree
## Writes scenes/fx/spells/hd/*.tscn. Run after a C# build.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Elements = preload("res://tools/vfx/spells/hd/elements.gd")
const OUTPUT: String = "res://scenes/fx/spells/hd/"
## Name: [recipe, seconds, argument]
const IMPACTS: Dictionary = {
	"fireball": ["fireball", 3.0], "frostbite": ["frostbite", 2.3], "heal": ["heal", 1.5], "lay-on-hands": ["lay_on_hands", 1.4],
	"force-shard": ["force_impact", 0.8], "ping-force": ["force_ping", 0.45], "stone-hit": ["stone_impact", 2.4], "rage": ["rage", 2.6], "haste": ["haste", 1.35],
}
## Elemental Toss for the elements beside earth. Name: seconds.
const ELEMENTS: Dictionary = {"air": 2.4, "water": 2.4, "metal": 2.4, "wood": 2.4}
## What the game does around an effect. beats: [seconds, camera trauma]. hold: the pause on contact, hold_at: when it starts. shove: metres.
## flash: colour on the creature, alpha is its share of the drawing. veil: how far the board darkens. A key left out is off.
const WEIGHT: Dictionary = {
	"fireball": {"beats": [[0.0, 0.75]], "hold": 0.10, "shove": 0.42, "flash": Color(1.6, 1.1, 0.55, 0.85), "flash_seconds": 0.12, "veil": 0.75},
	"stone-hit": {"beats": [[0.0, 0.42]], "hold": 0.08, "shove": 0.34, "flash": Color(1.3, 1.15, 0.9, 0.7), "flash_seconds": 0.05, "veil": 0.45},
	"toss-air": {"beats": [[0.0, 0.42]], "hold": 0.08, "shove": 0.34, "flash": Color(0.95, 1.35, 1.25, 0.7), "flash_seconds": 0.05, "veil": 0.45},
	"toss-water": {"beats": [[0.0, 0.42]], "hold": 0.08, "shove": 0.34, "flash": Color(0.6, 1.05, 1.45, 0.7), "flash_seconds": 0.05, "veil": 0.45},
	"toss-metal": {"beats": [[0.0, 0.42]], "hold": 0.08, "shove": 0.34, "flash": Color(1.35, 1.3, 1.2, 0.7), "flash_seconds": 0.05, "veil": 0.45},
	"toss-wood": {"beats": [[0.0, 0.42]], "hold": 0.08, "shove": 0.34, "flash": Color(1.35, 1.1, 0.75, 0.7), "flash_seconds": 0.05, "veil": 0.45},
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
	"alchemical-rupture-acid": {"clear": true}, "alchemical-rupture-cold": {"clear": true}, "alchemical-rupture-electricity": {"clear": true}, "alchemical-rupture-fire": {"clear": true}, "alchemical-rupture-poison": {"clear": true},
	"breathe-fire": {"shape": "dragonfire"}, "divine-lance": {"aimed": true}, "needle-darts": {"aimed": true}, "telekinetic-projectile": {"part_material": "force"}, "grease": {"area": 1.15}, "bane": {"foul": true},
	"chilling-spray": {"shape": "blizzard"}, "dizzying-colors": {"shape": "prismfan"}, "pummeling-rubble": {"shape": "avalanche", "grit": 0.5}, "noxious-vapors": {"area": 1.5, "puff": 0.6, "dim": 0.6}, "gale-blast": {"shape": "squall"}, "shockwave": {"shape": "roller"}, "crashing-wave": {"shape": "breaker"}, "slow": {"backwards": true},
	"grim-tendrils": {"area": 3.0}, "timber": {"area": 1.5}, "scatter-scree": {"area": 1.0}, "bramble-bush": {"area": 1.0}, "gust-of-wind": {"shape": "galeway", "area": 6.0}, "phase-bolt": {"aimed": true},
	"live-wire": {"aimed": true}, "spider-sting": {"aimed": true}, "gouging-claw": {"aimed": true}, "hydraulic-push": {"aimed": true}, "kinetic-ram": {"aimed": true}, "splinter-volley": {"aimed": true}, "blazing-bolt": {"aimed": true}, "slashing-gust": {"aimed": true}, "phantom-pain": {"aimed": true}, "stupefy": {"aimed": true}, "force-bolt": {"aimed": true}, "vitality-lash": {"glowing": true},
	"shadow-giant:strike@fist": {"fist": true},
	"envelop": {"wrap": true}, "sustain-haunting-melody": {"gentle": true},
	"all-made-one-air": {"element": "air"}, "all-made-one-earth": {"element": "earth"}, "all-made-one-fire": {"element": "fire"}, "all-made-one-metal": {"element": "metal"}, "all-made-one-water": {"element": "water"}, "all-made-one-wood": {"element": "wood"},
	"play-the-pipes-sleep": {"mood": "sleep"}, "play-the-pipes-fear": {"mood": "fear"}, "fungus-leshy:verdant-burst": {"seed": "cap"}, "gourd-leshy:verdant-burst": {"seed": "gourd"},
	"frenzied-slashes+": {"mirror": true}, "orca:breach": {"fish": "orca", "size": 1.1}, "megalodon:breach": {"size": 1.5}, "megalodon:savage": {"size": 1.45},
	"salamander:constrict": {"glowing": true},
	"opportune-snack": {"snaps": 2},
	"wing-deflection": {"wing": true},
	"stone-mauler:crumble": {"tone": 0.6},
	"petrifying-glance": {"brief": true}, "shed-armor": {"armor": true},
	"catch-rock": {"rock": true}, "swat-projectile": {},
	"speakers-privilege": {"struck": true},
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
	"baleful-shriek": {"pulses": 5, "gap": 0.1, "width": 0.05, "high": 1.0, "needles": 16}, "primordial-roar": {"pulses": 3, "gap": 0.24, "width": 0.09, "high": 0.1, "torn": 7},
	"tremor": {"hollow": 1.0},
	"grizzly-arrival": {"pulses": 2, "gap": 0.26, "width": 0.2, "high": 0.1, "torn": 6},
	"worry": {"shake": 0.5}, "rat-swarm:swarming-bites+": {"snaps": 3}, "gnaw": {"snaps": 2}, "consume-flesh": {"snaps": 3},
	"constrict": {"links": 18.0}, "wrap-in-coils": {"links": 18.0}, "coil": {"links": 18.0},
	"piteous-moan": {"pulses": 2, "gap": 0.34, "width": 0.16, "high": 0.0, "torn": 3}, "battle-cry": {"pulses": 3, "gap": 0.16, "width": 0.18, "high": 0.2, "torn": 6}, "bark-orders": {"pulses": 3, "gap": 0.12, "width": 0.08, "high": 0.4},
	"hill-giant:wide-swing": {"blunt": true}, "create-boulder": {"size": 1.45}, "sliding-earth": {"size": 0.85}, "claw-frenzy+": {"mirror": true}, "unstoppable-charge": {"claws": 4, "size": 1.35}, "chase-prey": {"size": 1.12}, "unstoppable-charge@jaws": {"size": 1.5}, "three-headed-strike": {"size": 1.45}, "three-headed-strike@dragon-jaws": {"size": 1.45}, "dual-stab": {"turn": 0.95}, "dual-stab+": {"turn": 0.05},
	"storm-of-tentacles": {"kind": "tentacle"}, "vine-lash": {"kind": "vine"},
	"courageous-anthem": {"flyer": 45, "flap": 0.0, "area": 1.3, "count": 8.0},
	"kgalaserkes-axes": {"icon": 38}, "mad-monkeys": {"icon": 34}, "blur": {"parts": ["fade", "orbit"]},
}
const SECONDS: Dictionary = {"slit": 1.0, "prick": 1.0, "thump": 1.0, "singe": 1.4, "weep": 1.1, "fireball": 3.0, "ghost_lament": 2.2, "pan_pipes": 2.75, "polter_show": 2.1, "mantle_glow": 2.4, "firefly_lamp": 2.0, "soul_gulp": 2.15, "raven_song": 2.5, "last_green": 2.3, "final_night": 2.3, "wail": 2.2, "bellow": 2.2, "coil": 1.85, "spikes": 1.75, "shell": 1.6, "fade": 1.6, "drain": 1.75, "gate": 2.0, "rain": 1.95}
## A hit has shown its own weight already.
const EXTRA_WEIGHT: Dictionary = {"flash_seconds": 0.35, "flash": 0.3}
const LOOK_WEIGHT: Dictionary = {
	"oilpool": {"beats": [[0.03, 0.2]], "veil": 0.2},
	"kindle": {"beats": [[0.05, 0.3]], "flash_seconds": 0.2, "flash": 0.7, "veil": 0.4, "hold": 0.05},
	"arcjolt": {"beats": [[0.0, 0.35], [0.17, 0.2]], "flash_seconds": 0.14, "flash": 0.85, "veil": 0.45, "hold": 0.06},
	"javelin": {"beats": [[0.07, 0.4]], "flash_seconds": 0.07, "flash": 0.75, "veil": 0.45, "hold": 0.08, "hold_at": 0.07, "shove": 0.22},
	"voidmaw": {"beats": [[0.05, 0.2], [0.93, 0.3]], "flash_seconds": 0.5, "flash": 0.45, "veil": 0.55, "hold": 0.05},
	"wither": {"beats": [[0.1, 0.35]], "flash_seconds": 0.3, "flash": 0.55, "veil": 0.45, "hold": 0.08, "hold_at": 0.1},
	"watchers": {"beats": [[0.78, 0.22]], "veil": 0.6},
	"drowse": {"flash_seconds": 0.5, "flash": 0.25, "veil": 0.5},
	"beacon": {"beats": [[0.23, 0.1]], "flash_seconds": 0.3, "flash": 0.4, "veil": 0.35},
	"benison": {"beats": [[0.05, 0.25], [0.4, 0.15]], "veil": 0.5},
	"aegis": {"beats": [[0.11, 0.35]], "flash_seconds": 0.12, "flash": 0.35, "veil": 0.35},
	"raiment": {"beats": [[0.24, 0.1], [0.4, 0.1], [0.56, 0.18]], "flash_seconds": 0.15, "flash": 0.3, "veil": 0.35},
	"firefly_lamp": {"beats": [[0.1, 0.12], [0.28, 0.18], [0.47, 0.35]], "flash_seconds": 0.16, "flash": 0.3, "veil": 0.45}, "mantle_glow": {"beats": [[0.9, 0.12]], "veil": 0.45},
	"final_night": {"beats": [[0.2, 0.3]], "veil": 0.95}, "flame_pinch": {"veil": 0.0},
	"bola_wrap": {"beats": [[0.36, 0.3]]},
	"heart_stands": {"beats": [[0.26, 0.3], [0.55, 0.55]], "veil": 0.6}, "bristle_stands": {"beats": [[0.12, 0.3], [0.28, 0.4]], "veil": 0.5}, "tail_feint": {}, "leaf_canopy": {},
	"tentacle_haul": {"beats": [[0.2, 0.15], [0.74, 0.45]], "veil": 0.4}, "feeler_stroke": {"beats": [[0.74, 0.25]], "veil": 0.45}, "winged_blade": {"beats": [[0.58, 0.3]], "veil": 0.5}, "quick_swap": {"beats": [[0.32, 0.2]]}, "mask_off": {"beats": [[0.34, 0.25]], "veil": 0.4},
	"prey_drag": {}, "shoulder_wave": {}, "shield_walk": {}, "blood_step": {}, "burrow_run": {},
	"polter_show": {"beats": [[0.12, 0.35], [1.32, 0.3]], "veil": 0.8}, "crockery_lift": {"veil": 0.4}, "crockery_storm": {"beats": [[0.05, 0.3], [0.15, 0.2], [0.26, 0.4]], "flash_seconds": 0.05, "flash": 0.6, "hold": 0.05, "hold_at": 0.05, "shove": 0.12}, "chair_smash": {"beats": [[0.06, 0.55]], "flash_seconds": 0.06, "flash": 0.7, "hold": 0.07, "hold_at": 0.06, "shove": 0.28},
	"shadow_tear": {"beats": [[0.27, 0.15], [0.47, 0.2], [0.86, 0.35]], "veil": 0.6}, "shadow_rise": {"veil": 0.6}, "wind_apart": {"beats": [[0.12, 0.25]], "veil": 0.2}, "wing_dust": {"beats": [[0.05, 0.2]], "veil": 0.45}, "pan_pipes": {"veil": 0.6},
	"soul_gulp": {"beats": [[0.95, 0.4]], "veil": 0.7}, "gem_crunch": {"beats": [[0.64, 0.3], [0.82, 0.2], [1.0, 0.2]], "veil": 0.45}, "pixie_sprinkle": {"veil": 0.4},
	"beholding": {"beats": [[0.3, 0.2], [0.8, 0.2]], "veil": 0.6}, "truth_beam": {"beats": [[0.26, 0.45]], "flash_seconds": 0.2, "flash": 0.6, "veil": 0.6}, "raven_song": {"veil": 0.6}, "six_in_one": {"beats": [[0.62, 0.35]], "veil": 0.45},
	"ring_ward": {"beats": [[0.24, 0.2]]}, "ring_blow": {"beats": [[0.09, 0.4]], "flash_seconds": 0.06, "flash": 0.7, "hold": 0.06, "hold_at": 0.09, "shove": 0.2}, "tooth_pull": {"beats": [[0.16, 0.15], [0.25, 0.15], [0.41, 0.2], [0.54, 0.4]], "flash_seconds": 0.05, "flash": 0.5, "hold": 0.05, "hold_at": 0.54},
	"cloud_cut": {"beats": [[0.0, 0.3], [0.2, 0.3]], "veil": 0.5}, "scree_spill": {"beats": [[0.05, 0.35], [0.2, 0.3], [0.34, 0.2]], "veil": 0.3}, "bat_flames": {"beats": [[0.0, 0.4], [0.2, 0.3]], "veil": 0.6}, "acid_spit": {"beats": [[0.05, 0.3], [0.3, 0.2]], "veil": 0.35},
	"twin_beams": {"beats": [[0.16, 0.3]], "flash_seconds": 0.1, "flash": 0.6, "veil": 0.45}, "eye_storm": {"beats": [[0.16, 0.5], [0.25, 0.3], [0.34, 0.25]], "flash_seconds": 0.12, "flash": 0.8, "veil": 0.55}, "star_wings": {"beats": [[0.45, 0.4]], "veil": 0.6},
	"whirl_line": {"beats": [[0.1, 0.4], [0.3, 0.3]], "veil": 0.35}, "genie_gale": {"beats": [[0.1, 0.35], [0.4, 0.35]], "veil": 0.55}, "ghost_lament": {"beats": [[0.2, 0.25], [0.6, 0.2]], "veil": 0.8}, "cap_puff": {"beats": [[0.13, 0.25], [0.45, 0.25]], "veil": 0.3}, "last_green": {"beats": [[0.0, 0.35], [0.3, 0.2]], "flash_seconds": 0.25, "flash": 0.4, "veil": 0.35},
	"arm_flail": {"beats": [[0.07, 0.2], [0.2, 0.2], [0.33, 0.25]], "flash_seconds": 0.05, "flash": 0.5}, "snout_ram": {"beats": [[0.11, 0.5]], "flash_seconds": 0.06, "flash": 0.7, "hold": 0.07, "hold_at": 0.11, "shove": 0.32}, "shark_pass": {"beats": [[0.14, 0.45]], "flash_seconds": 0.05, "flash": 0.7, "hold": 0.05, "hold_at": 0.14, "shove": 0.16},
	"sea_breach": {"beats": [[0.03, 0.4], [0.19, 0.5], [0.62, 0.35]], "flash_seconds": 0.06, "flash": 0.7, "veil": 0.3, "hold": 0.07, "hold_at": 0.19}, "shark_shake": {"beats": [[0.09, 0.35], [0.16, 0.2], [0.31, 0.2], [0.46, 0.2]], "flash_seconds": 0.05, "flash": 0.6, "hold": 0.05, "hold_at": 0.09},
	"wing_lash": {"beats": [[0.09, 0.25], [0.33, 0.3]], "flash_seconds": 0.05, "flash": 0.55}, "arms_fold": {}, "tail_mend": {"veil": 0.35}, "duckbill_dash": {"beats": [[0.0, 0.2], [0.08, 0.2]]}, "wing_gallop": {}, "bone_gallop": {}, "ink_jet": {}, "corpse_wave": {"beats": [[0.36, 0.35], [0.46, 0.25]]},
	"feather_coils": {"beats": [[0.52, 0.3], [0.8, 0.25]], "flash_seconds": 0.05, "flash": 0.4}, "meat_swing": {"beats": [[0.13, 0.6]], "flash_seconds": 0.06, "flash": 0.7, "hold": 0.08, "hold_at": 0.13, "shove": 0.34},
	"slit": {}, "prick": {}, "thump": {}, "singe": {}, "weep": {},
	"lodged": {"beats": [[0.05, 0.3]], "flash_seconds": 0.05, "flash": 0.7, "hold": 0.06},
	"gullet": {"beats": [[0.11, 0.22], [0.24, 0.4]], "flash_seconds": 0.05, "flash": 0.75, "hold": 0.07, "hold_at": 0.24, "shove": -0.2},
	"stare": {"flash": 0.0}, "petrify": {"beats": [[0.34, 0.25], [0.97, 0.2]], "flash": 0.0, "veil": 0.3},
	"mantle": {"beats": [[0.05, 0.2]], "flash_seconds": 0.5, "flash": 0.45, "veil": 0.35}, "spur": {"beats": [[0.08, 0.12]]}, "soak": {"beats": [[0.52, 0.2]], "flash_seconds": 0.4, "flash": 0.4, "veil": 0.4},
	"slather": {"beats": [[0.0, 0.18]], "flash_seconds": 0.2, "flash": 0.3}, "swell": {"beats": [[0.04, 0.16], [0.44, 0.2]]}, "douse": {"beats": [[0.03, 0.35]], "flash_seconds": 0.1, "flash": 0.3, "veil": 0.3},
	"strands": {"beats": [[0.05, 0.1]]}, "regrow": {"beats": [[0.5, 0.14]], "flash_seconds": 0.4, "flash": 0.35, "veil": 0.35}, "mire": {"beats": [[0.05, 0.22]]}, "stillness": {"veil": 0.35},
	"cloak": {"veil": 0.5}, "charger": {"beats": [[0.05, 0.3], [0.62, 0.12], [0.75, 0.12], [0.88, 0.12], [1.01, 0.12]], "veil": 0.55}, "bud": {"beats": [[0.28, 0.16], [0.44, 0.16]], "veil": 0.2}, "bandage": {"beats": [[0.2, 0.2]], "flash_seconds": 0.2, "flash": 0.35, "veil": 0.35}, "glassburst": {"beats": [[0.0, 0.4]], "flash_seconds": 0.08, "flash": 0.6, "veil": 0.3},
	"ricochet": {"beats": [[0.12, 0.3]], "flash_seconds": 0.05, "flash": 0.6, "hold": 0.05},
	"founder": {"beats": [[0.18, 0.35], [0.3, 0.3], [0.9, 0.2]], "flash": 0.0},
	"fling": {"beats": [[0.03, 0.2], [0.16, 0.2], [0.29, 0.2]], "flash_seconds": 0.05, "flash": 0.45},
	"spurt": {"beats": [[0.2, 0.3]], "flash_seconds": 0.05, "flash": 0.6, "hold": 0.05, "hold_at": 0.2},
	"snakebites": {"beats": [[0.03, 0.15], [0.13, 0.15], [0.23, 0.2]], "flash_seconds": 0.04, "flash": 0.55},
	"pus": {"beats": [[0.06, 0.3]], "flash_seconds": 0.05, "flash": 0.45},
	# Mounts, lurkers and water beasts, from lairs.gd
	"buck_off": {"beats": [[0.01, 0.28], [0.27, 0.34]]}, "wing_stair": {"veil": 0.25}, "grave_steed": {"beats": [[0.03, 0.08], [0.25, 0.14], [0.45, 0.28]], "veil": 0.55},
	"ice_shaped": {"beats": [[0.28, 0.3], [0.42, 0.24]], "veil": 0.4}, "undertow": {"beats": [[0.1, 0.15], [1.0, 0.3]], "veil": 0.4}, "web_line": {},
	"heap_wakes": {"beats": [[0.03, 0.35], [0.15, 0.2]], "veil": 0.3}, "bark_closes": {"veil": 0.25}, "stone_closes": {"beats": [[0.45, 0.12]]},
	"tarantula_grip": {"beats": [[0.05, 0.4]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.35, "hold": 0.07, "hold_at": 0.06, "shove": 0.1},
	"sidestep": {}, "insight": {"flash_seconds": 0.06, "flash": 0.3, "veil": 0.35}, "cover": {"flash_seconds": 0.05, "flash": 0.25},
	"plating": {"beats": [[0.2, 0.35]], "flash_seconds": 0.05, "flash": 0.7, "hold": 0.07, "hold_at": 0.2},
	"shed": {"beats": [[0.0, 0.3]], "flash_seconds": 0.05, "flash": 0.6, "hold": 0.05},
	"jolt": {"beats": [[0.0, 0.35], [0.14, 0.2], [0.28, 0.2]], "flash_seconds": 0.12, "flash": 0.8, "hold": 0.06},
	"tumble": {"beats": [[0.14, 0.35]], "flash_seconds": 0.05, "flash": 0.4},
	"undying": {"beats": [[0.36, 0.2], [0.72, 0.2]], "flash": 0.2, "veil": 0.55},
	"cinders": {"beats": [[0.0, 0.4]], "flash_seconds": 0.06, "flash": 0.5},
	"haul": {"beats": [[0.05, 0.3]], "hold": 0.05, "flash": 0.4, "flash_seconds": 0.05},
	"throttle": {"beats": [[0.46, 0.25], [0.76, 0.2]], "flash_seconds": 0.05, "flash": 0.45, "veil": 0.3},
	"backwash": {"beats": [[0.06, 0.4]], "flash_seconds": 0.05, "flash": 0.6, "hold": 0.05},
	"breach": {"beats": [[0.06, 0.6]], "flash_seconds": 0.06, "flash": 0.8, "veil": 0.3, "hold": 0.09, "shove": 0.12},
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
	"wail": {"beats": [[0.02, 0.4], [0.14, 0.3], [0.26, 0.24], [0.38, 0.2]], "flash_seconds": 0.12, "flash": 0.7, "veil": 0.9},
	"seized": {"beats": [[0.04, 0.2], [0.2, 0.24]], "flash_seconds": 0.3, "flash": 0.6, "hold": 0.12},
	"bellow": {"beats": [[0.0, 0.7], [0.24, 0.55], [0.48, 0.4]], "veil": 0.6},
	"avalanche": {"beats": [[0.02, 0.5], [0.2, 0.55], [0.32, 0.45], [0.46, 0.35]], "veil": 0.45},
	"jet": {"beats": [[0.0, 0.4], [0.2, 0.4]], "veil": 0.6},
	"blizzard": {"beats": [[0.0, 0.35], [0.2, 0.25]], "veil": 0.55},
	"rime": {"beats": [[0.0, 0.3], [0.28, 0.3], [0.45, 0.4]], "veil": 0.55},
	"ruin": {"beats": [[0.0, 0.65], [0.12, 0.35], [0.24, 0.25]], "veil": 0.85},
	"sandblast": {"beats": [[0.0, 0.5], [0.2, 0.4], [0.45, 0.35]], "veil": 0.55},
	"sandburst": {"beats": [[0.0, 0.5], [0.3, 0.2]], "veil": 0.4},
	"mistburst": {"beats": [[0.0, 0.55], [0.2, 0.25]], "veil": 0.5},
	"gas": {"beats": [[0.0, 0.16]], "veil": 0.4},
	"wildburst": {"beats": [[0.1, 0.7], [0.26, 0.3]], "veil": 0.65},
	"flareup": {"beats": [[0.0, 0.26], [0.2, 0.3]], "veil": 0.5},
	"fireball": {"beats": [[0.0, 0.75]], "veil": 0.75},
	"swath": {"beats": [[0.0, 0.5], [0.08, 0.35]], "flash_seconds": 0.07, "flash": 0.85, "veil": 0.45, "hold": 0.09, "shove": 0.3},
	"clout": {"beats": [[0.0, 0.8], [0.12, 0.3]], "flash_seconds": 0.08, "flash": 0.9, "veil": 0.45, "hold": 0.1, "shove": 0.5},
	"wallop": {"beats": [[0.0, 0.8], [0.1, 0.4]], "flash_seconds": 0.08, "flash": 0.9, "veil": 0.5, "hold": 0.1, "shove": 0.1},
	"crag": {"beats": [[0.0, 0.6], [0.3, 0.2]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.35, "hold": 0.08, "shove": 0.3},
	"quills": {"beats": [[0.02, 0.2], [0.07, 0.2], [0.12, 0.22], [0.17, 0.24]], "flash_seconds": 0.06, "flash": 0.7, "veil": 0.35, "hold": 0.05, "shove": 0.14},
	"gore": {"beats": [[0.05, 0.4], [0.16, 0.2]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.07, "hold_at": 0.05, "shove": 0.24},
	"stinger": {"beats": [[0.04, 0.4], [0.34, 0.24]], "flash_seconds": 0.4, "flash": 0.55, "veil": 0.45, "hold": 0.08, "hold_at": 0.05, "shove": 0.1},
	"skewer": {"beats": [[0.02, 0.26], [0.1, 0.26], [0.18, 0.3]], "flash_seconds": 0.06, "flash": 0.7, "veil": 0.35, "hold": 0.05, "shove": 0.1},
	"boot": {"beats": [[0.06, 0.6]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.35, "hold": 0.09, "hold_at": 0.07},
	"rake": {"beats": [[0.0, 0.36], [0.08, 0.26]], "flash_seconds": 0.06, "flash": 0.8, "veil": 0.35, "hold": 0.06, "shove": 0.2},
	"lash": {"beats": [[0.08, 0.3], [0.2, 0.26], [0.6, 0.14]], "flash_seconds": 0.08, "flash": 0.6, "veil": 0.35, "hold": 0.05, "hold_at": 0.2},
	"shackle": {"beats": [[0.07, 0.36], [0.2, 0.3]], "flash_seconds": 0.3, "flash": 0.6, "veil": 0.6, "hold": 0.07, "hold_at": 0.18},
	"reek": {"beats": [[0.0, 0.4]], "flash_seconds": 0.5, "flash": 0.5, "veil": 0.45},
	"riptide": {"beats": [[0.0, 0.4], [0.1, 0.3]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.45, "hold": 0.07, "shove": 0.24},
	"prise": {"beats": [[0.0, 0.6], [0.12, 0.45]], "flash_seconds": 0.08, "flash": 0.7, "veil": 0.45, "hold": 0.08, "hold_at": 0.12, "shove": 0.14},
	"swoop": {"beats": [[0.06, 0.6]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.35, "hold": 0.08, "hold_at": 0.07, "shove": 0.16},
	"seethe": {"beats": [[0.04, 0.24], [0.3, 0.36], [0.52, 0.65]], "flash_seconds": 0.5, "flash": 0.55, "veil": 0.6},
	"firebrand": {"beats": [[0.0, 0.5], [0.1, 0.4], [0.2, 0.35]], "veil": 0.65},
	"inhale": {"beats": [[0.05, 0.16], [0.25, 0.2], [0.45, 0.24]], "veil": 0.45},
	"landslide": {"beats": [[0.0, 0.34]]},
	"tread": {"beats": [[0.0, 0.4], [0.1, 0.3]]},
	"hewing": {"beats": [[0.02, 0.3], [0.22, 0.34]], "veil": 0.45},
	"mindlash": {"beats": [[0.0, 0.3], [0.12, 0.2], [0.95, 0.26]], "flash_seconds": 0.4, "flash": 0.55, "veil": 0.5, "hold": 0.05, "shove": 0.12},
	"slap": {"beats": [[0.0, 0.36]], "flash_seconds": 0.5, "flash": 0.5, "veil": 0.35, "hold": 0.06, "shove": 0.22},
	"shroud": {"beats": [[0.0, 0.4], [0.3, 0.2]], "flash_seconds": 0.9, "flash": 0.55, "veil": 0.65, "hold": 0.07, "shove": 0.18},
	"inject": {"beats": [[0.03, 0.26], [0.25, 0.12], [0.38, 0.16]], "flash_seconds": 0.6, "flash": 0.55, "veil": 0.35, "hold": 0.06, "hold_at": 0.04},
	"graven": {"beats": [[0.0, 0.32], [0.42, 0.24]], "flash_seconds": 0.4, "flash": 0.5, "veil": 0.55, "hold": 0.05, "shove": 0.14},
	"mired": {"beats": [[0.0, 0.34], [0.14, 0.12]], "flash_seconds": 0.4, "flash": 0.5, "veil": 0.35},
	"scald": {"beats": [[0.0, 0.4]], "flash_seconds": 0.3, "flash": 0.95, "veil": 0.6, "hold": 0.06, "shove": 0.1},
	"suckle": {"beats": [[0.0, 0.26], [0.2, 0.1], [0.48, 0.12], [0.76, 0.14], [1.04, 0.16]], "flash_seconds": 0.1, "flash": 0.5, "veil": 0.35},
	"pheromone": {"beats": [[0.0, 0.3]], "flash_seconds": 0.4, "flash": 0.5, "veil": 0.35, "shove": 0.1},
	"sever": {"beats": [[0.05, 0.36], [0.52, 0.12]], "flash_seconds": 0.06, "flash": 0.5, "veil": 0.3},
	"thrash": {"beats": [[0.05, 0.3], [0.36, 0.5]], "veil": 0.45},
	"bristles": {"beats": [[0.0, 0.2], [0.09, 0.2], [0.18, 0.22]], "veil": 0.3},
	"pierce": {"beats": [[0.0, 0.3], [0.24, 0.3], [0.46, 0.35], [0.58, 0.3]], "veil": 0.5},
	"expel": {"beats": [[0.05, 0.55], [0.25, 0.4]], "veil": 0.65},
	"unmoored": {"beats": [[0.0, 0.3], [0.92, 0.26]], "flash_seconds": 0.7, "flash": 0.6},
	"warble": {"beats": [[0.0, 0.16], [0.32, 0.16], [0.64, 0.16]], "veil": 0.5},
	"undertone": {"beats": [[0.1, 0.22], [0.33, 0.24], [0.56, 0.26], [0.79, 0.24]], "veil": 0.8},
	"lament": {"beats": [[0.0, 0.5], [0.2, 0.35], [0.4, 0.3]], "veil": 0.75},
	"frill": {"beats": [[0.12, 0.35]], "veil": 0.45},
	"staccato": {"beats": [[0.13, 0.2], [0.32, 0.24], [0.51, 0.34]], "flash_seconds": 0.08, "flash": 0.5, "veil": 0.35},
	"rattle": {"beats": [[0.02, 0.16], [0.28, 0.16], [0.46, 0.18], [0.59, 0.2], [0.71, 0.22]], "veil": 0.4},
	"skitter": {"beats": [[0.05, 0.12]], "veil": 0.35},
	"fangs": {"beats": [[0.08, 0.2], [0.2, 0.2], [0.32, 0.24]], "flash_seconds": 0.3, "flash": 0.4},
	"flutter": {"beats": [[0.1, 0.16], [0.24, 0.16], [0.38, 0.16]], "veil": 0.45},
	"lap": {"beats": [[0.08, 0.26], [0.24, 0.26]], "flash_seconds": 0.3, "flash": 0.5},
	"writhe": {"beats": [[0.06, 0.14], [0.3, 0.12]], "veil": 0.4},
	"pincers": {"beats": [[0.1, 0.3], [0.3, 0.32]], "flash_seconds": 0.25, "flash": 0.45},
	"snippers": {"beats": [[0.03, 0.1], [0.25, 0.1]], "veil": 0.3},
	"nip": {"beats": [[0.09, 0.22], [0.26, 0.24]], "flash_seconds": 0.08, "flash": 0.5},
	"wrench": {"beats": [[0.12, 0.3], [0.26, 0.16], [0.4, 0.18], [0.62, 0.55]], "flash_seconds": 0.08, "flash": 0.6, "veil": 0.45, "hold": 0.07, "hold_at": 0.62},
	"plaque": {"beats": [[0.04, 0.65], [0.2, 0.25]], "veil": 0.45},
	"coated": {"beats": [[0.0, 0.16]], "flash_seconds": 0.8, "flash": 0.55},
	"tails": {"beats": [[0.12, 0.18], [0.27, 0.2], [0.42, 0.22]], "veil": 0.4},
	"stings": {"beats": [[0.1, 0.24], [0.23, 0.24], [0.36, 0.28]], "flash_seconds": 0.35, "flash": 0.45},
	"buzz": {"beats": [[0.05, 0.1]], "veil": 0.35},
	"needles": {"beats": [[0.05, 0.16], [0.2, 0.16], [0.34, 0.2]], "flash_seconds": 0.06, "flash": 0.6},
	"columns": {"beats": [[0.1, 0.1]], "veil": 0.35},
	"jaws": {"beats": [[0.07, 0.16], [0.17, 0.16], [0.27, 0.18], [0.37, 0.22]], "flash_seconds": 0.08, "flash": 0.5},
	"clinging": {"beats": [[0.16, 0.16], [0.5, 0.16], [0.84, 0.16]], "flash_seconds": 0.2, "flash": 0.35, "veil": 0.3},
	"gnash": {"beats": [[0.09, 0.24], [0.21, 0.24], [0.33, 0.26], [0.55, 0.2]], "veil": 0.5},
	"ravaged": {"beats": [[0.08, 0.3], [0.26, 0.32]], "flash_seconds": 0.07, "flash": 0.7},
	"gibber": {"beats": [[0.08, 0.16], [0.3, 0.16], [0.56, 0.2], [0.82, 0.16]], "veil": 0.6},
	"addled": {"beats": [[0.0, 0.2], [0.24, 0.14]], "flash_seconds": 0.7, "flash": 0.5},
	"devour": {"beats": [[0.07, 0.26]]},
	"scurry": {"beats": [[0.05, 0.1]], "veil": 0.3},
	"tremor": {"beats": [[0.0, 0.7], [0.18, 0.5], [0.34, 0.35]], "veil": 0.45},
	"filth": {"beats": [[0.05, 0.4], [0.36, 0.3]], "veil": 0.45},
	"strand": {"beats": [[0.2, 0.26]], "veil": 0.45},
	"roar": {"beats": [[0.02, 0.55], [0.2, 0.4], [0.4, 0.3]], "veil": 0.6},
	"drumming": {"beats": [[0.02, 0.22], [0.15, 0.24], [0.28, 0.28], [0.41, 0.32], [0.54, 0.6]], "veil": 0.45},
	"hooves": {"beats": [[0.0, 0.3], [0.09, 0.24]]},
	"chomp": {"beats": [[0.12, 0.45]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.07, "hold_at": 0.12, "shove": 0.08},
	"roll": {"beats": [[0.06, 0.4], [0.3, 0.3], [0.54, 0.3]], "flash_seconds": 0.08, "flash": 0.6, "veil": 0.4},
	"slick": {"beats": [[0.0, 0.12]]},
	# One monster's own body, from bodies.gd
	"alce_kick": {"beats": [[0.07, 0.36], [0.2, 0.16], [0.3, 0.16], [0.4, 0.16], [0.5, 0.2]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.05, "hold_at": 0.08, "shove": 0.1},
	"eagle_stoop": {"beats": [[0.08, 0.6], [0.34, 0.12]], "flash_seconds": 0.07, "flash": 0.85, "veil": 0.35, "hold": 0.07, "hold_at": 0.09, "shove": 0.08},
	"griffon_beak": {"beats": [[0.09, 0.42], [0.34, 0.36]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.07, "hold_at": 0.1, "shove": 0.14},
	"plate_rend": {"beats": [[0.08, 0.45], [0.22, 0.4]], "flash_seconds": 0.07, "flash": 0.85, "veil": 0.35, "hold": 0.08, "hold_at": 0.1, "shove": 0.1},
	"ram_horns": {"beats": [[0.16, 0.65]], "flash_seconds": 0.08, "flash": 0.85, "veil": 0.35, "hold": 0.07, "hold_at": 0.17, "shove": 0.3},
	# Blows of the lower level beasts, from packs.gd
	"cat_land": {"beats": [[0.05, 0.36], [0.1, 0.24]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.06, "shove": 0.2},
	"bear_maul": {"beats": [[0.07, 0.55]], "flash_seconds": 0.08, "flash": 0.9, "veil": 0.35, "hold": 0.08, "hold_at": 0.08, "shove": 0.26},
	"sickle_kick": {"beats": [[0.05, 0.3], [0.19, 0.3]], "flash_seconds": 0.06, "flash": 0.8, "veil": 0.3, "hold": 0.05, "shove": 0.14},
	"raptor_snap": {"beats": [[0.05, 0.26], [0.22, 0.26]], "flash_seconds": 0.06, "flash": 0.8, "veil": 0.3, "hold": 0.05, "shove": 0.1},
	"lizard_lurch": {"beats": [[0.07, 0.45]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.07, "hold_at": 0.08, "shove": 0.1},
	"tusk_toss": {"beats": [[0.08, 0.45], [0.2, 0.2]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.07, "hold_at": 0.09, "shove": 0.24},
	"bone_crusher": {"beats": [[0.06, 0.4], [0.28, 0.5]], "flash_seconds": 0.07, "flash": 0.85, "veil": 0.35, "hold": 0.07, "hold_at": 0.29, "shove": 0.12},
	"head_taken": {"beats": [[0.03, 0.3], [0.48, 0.35]], "flash_seconds": 0.3, "flash": 0.25, "veil": 0.5},
	"ghoul_murmur": {"beats": [[0.85, 0.2], [1.07, 0.2]], "flash_seconds": 0.5, "flash": 0.35, "veil": 0.5},
	"egg_clutch": {"beats": [[0.08, 0.4], [0.28, 0.2], [0.48, 0.2]], "flash_seconds": 0.1, "flash": 0.7, "veil": 0.35, "hold": 0.05, "hold_at": 0.08},
	"barrow_rise": {"beats": [[0.1, 0.3], [0.9, 0.3]], "flash_seconds": 0.6, "flash": 0.4, "veil": 0.7},
	"sachet_tie": {"beats": [[0.68, 0.12]], "flash_seconds": 0.2, "flash": 0.15},
	"ort_whip": {"beats": [[0.17, 0.4], [0.47, 0.4]], "flash_seconds": 0.2, "flash": 0.35, "veil": 0.5},
	"wriggle": {}, "bramble_out": {"beats": [[0.02, 0.2]], "veil": 0.2, "flash_seconds": 0.15, "flash": 0.3}, "bramble_in": {"beats": [[0.02, 0.25]], "veil": 0.2, "flash_seconds": 0.15, "flash": 0.3},
	"horn_toss": {"beats": [[0.07, 0.65], [0.2, 0.25]], "flash_seconds": 0.08, "flash": 0.9, "veil": 0.4, "hold": 0.09, "hold_at": 0.1, "shove": 0.32},
	"bull_horns": {"beats": [[0.12, 0.6]], "flash_seconds": 0.08, "flash": 0.85, "veil": 0.35, "hold": 0.08, "hold_at": 0.12, "shove": 0.28},
	"spiral_horn": {"beats": [[0.06, 0.4]], "flash_seconds": 0.08, "flash": 0.8, "veil": 0.45, "hold": 0.07, "hold_at": 0.07, "shove": 0.2},
	"dome_butt": {"beats": [[0.06, 0.6]], "flash_seconds": 0.08, "flash": 0.9, "veil": 0.35, "hold": 0.08, "hold_at": 0.07, "shove": 0.32},
	"giant_skull": {"beats": [[0.14, 0.6]], "flash_seconds": 0.1, "flash": 0.8, "veil": 0.55, "hold": 0.07, "hold_at": 0.14, "shove": 0.28},
	"passing_rake": {"beats": [[0.05, 0.3], [0.2, 0.2], [0.27, 0.2]], "flash_seconds": 0.06, "flash": 0.8, "veil": 0.3, "hold": 0.05, "shove": 0.18},
	"beak_scoop": {"beats": [[0.12, 0.35]], "flash_seconds": 0.06, "flash": 0.75, "veil": 0.3, "hold": 0.05, "hold_at": 0.12, "shove": 0.14},
	"prong_wave": {"beats": [[0.06, 0.4]], "flash_seconds": 0.07, "flash": 0.75, "veil": 0.35, "hold": 0.06, "hold_at": 0.08, "shove": 0.22},
	"fluke_slap": {"beats": [[0.09, 0.45]], "flash_seconds": 0.07, "flash": 0.75, "veil": 0.35, "hold": 0.06, "hold_at": 0.1, "shove": 0.26},
	"school_bites": {"beats": [[0.05, 0.22], [0.15, 0.22], [0.25, 0.22], [0.35, 0.22]], "flash_seconds": 0.05, "flash": 0.8, "veil": 0.3},
	"glutton_bite": {"beats": [[0.05, 0.25], [0.17, 0.55]], "flash_seconds": 0.08, "flash": 0.85, "veil": 0.35, "hold": 0.08, "hold_at": 0.18, "shove": 0.1},
	"gorge": {"beats": [[0.06, 0.12], [0.26, 0.12], [0.46, 0.12]], "flash_seconds": 0.4, "flash": 0.25},
	"bough_shove": {"beats": [[0.08, 0.5]], "flash_seconds": 0.07, "flash": 0.75, "veil": 0.3, "hold": 0.07, "hold_at": 0.09, "shove": 0.34},
	"dark_grab": {"beats": [[0.1, 0.4]], "flash_seconds": 0.3, "flash": 0.4, "veil": 0.6},
	"mantis_scythe": {"beats": [[0.08, 0.34], [0.14, 0.34]], "flash_seconds": 0.06, "flash": 0.85, "veil": 0.3, "hold": 0.07, "hold_at": 0.14, "shove": 0.1},
	"dragon_rake": {"beats": [[0.05, 0.5]], "flash_seconds": 0.07, "flash": 0.9, "veil": 0.4, "hold": 0.07, "hold_at": 0.07, "shove": 0.24},
	"tail_sweep": {"beats": [[0.08, 0.45]], "flash_seconds": 0.07, "flash": 0.8, "veil": 0.3, "hold": 0.06, "hold_at": 0.1, "shove": 0.2},
	"trap_shut": {"beats": [[0.14, 0.45]], "flash_seconds": 0.08, "flash": 0.7, "veil": 0.35, "hold": 0.07, "hold_at": 0.14},
	"hydra_heads": {"beats": [[0.09, 0.22], [0.16, 0.22], [0.23, 0.22], [0.3, 0.22], [0.37, 0.24]], "flash_seconds": 0.05, "flash": 0.8, "veil": 0.35},
	"python_squeeze": {"beats": [[0.44, 0.3], [0.74, 0.38]], "flash_seconds": 0.3, "flash": 0.35, "veil": 0.35},
	"dash": {},
	"powder": {}, "gushing": {"flash_seconds": 0.05, "flash": 0.4}, "dimming": {"flash_seconds": 0.5, "flash": 0.35}, "eyesore": {"flash_seconds": 0.06, "flash": 0.5}, "swoon": {"flash_seconds": 0.3, "flash": 0.25}, "rimed": {"flash_seconds": 0.3, "flash": 0.4},
	"skyrocket": {"beats": [[0.32, 0.35]], "flash_seconds": 0.1, "flash": 0.3, "veil": 0.4},
	"prismfan": {"beats": [[0.1, 0.3]], "veil": 0.45},
	"leapoff": {"beats": [[0.0, 0.25]]},
	"treefall": {"beats": [[0.52, 0.6]], "flash_seconds": 0.1, "flash": 0.4, "veil": 0.25},
	"floorfold": {"flash_seconds": 0.25, "flash": 0.25, "veil": 0.35},
	"cud": {"beats": [[0.0, 0.2]], "flash_seconds": 0.2, "flash": 0.35, "veil": 0.2},
	"creepers": {"beats": [[0.3, 0.25]], "veil": 0.45},
	"squall": {"beats": [[0.02, 0.5]], "veil": 0.35}, "galeway": {"beats": [[0.05, 0.35], [0.3, 0.25]], "veil": 0.35}, "breaker": {"beats": [[0.1, 0.25], [0.35, 0.35], [0.68, 0.55]], "veil": 0.45},
	"roller": {"beats": [[0.1, 0.25], [0.35, 0.35], [0.62, 0.5]], "veil": 0.3},
	"pawfall": {},
	"clawfall": {},
	"bootfall": {},
	"wingbeat": {},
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
	"gust": ["wind", "gust", 1], "blob": ["water", "blob", 1], "slime": ["acid", "spat", 1], "bola": ["earth", "bola", 1], "venom": ["venom", "spat", 1], "spike": ["metal", "spike", 1], "log": ["wood", "log", 1],
	"arcane": ["arcane", "spark", 1], "divine": ["divine", "spark", 1], "occult": ["occult", "spark", 1], "primal": ["primal", "spark", 1],
	"frost": ["frost", "spark", 1], "earth": ["earth", "stone", 1], "acid": ["acid", "spark", 1], "void": ["void", "spark", 1], "bolt": ["force", "spark", 1], "shadow": ["shadow", "spark", 1], "spirit": ["spirit", "spark", 1], "metal": ["metal", "spark", 1], "sand": ["sand", "spark", 1], "water": ["water", "drop", 1],
	"rock": ["earth", "rock", 1], "marble": ["earth", "marble", 1], "adamant": ["earth", "adamant", 1], "boulder": ["earth", "boulder", 1], "quill": ["metal", "quill", 1], "needles": ["metal", "quill", 3],
	"spear": ["blood", "spark", 1], "blood": ["blood", "drop", 5], "drain-shadow": ["shadow", "drop", 5], "drain-sand": ["sand", "drop", 5], "drain-void": ["void", "drop", 5],
	"drain-vitality": ["vitality", "drop", 5], "drain-time": ["time", "drop", 5], "drain-divine": ["divine", "drop", 5], "drain-fire": ["fire", "drop", 5]}
## Strokes between two points, and how long each lasts.
const LINKS: Dictionary = {"arc": 0.35, "line": 0.55}
const PARTICLE_LIMIT: int = 200

func _initialize() -> void:
	var recipes: Script = Recipes
	for name: String in IMPACTS:
		var kit: Kit = Kit.new("Effect")
		recipes.call(IMPACTS[name][0], kit)
		save_effect(name, kit, float(IMPACTS[name][1]))
	var elements: Script = Elements
	for name: String in ELEMENTS:
		var kit: Kit = Kit.new("Effect")
		elements.call(name, kit)
		save_effect("toss-" + name, kit, ELEMENTS[name])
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
		save_look("feat-" + scene_name(name), abilities[name])
	write_abilities(abilities)
	write_extras()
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
	for name: String in LINKS:
		save_link(name)
	print("HD VFX BUILD: PASS")
	quit()

## creature:ability is one creature's own look for an ability that several have.
static func scene_name(name: String) -> String:
	return name.replace("+", "-2").replace(":", "-").replace("@", "-")

## --only=extra-,feat-buck writes just the scenes whose names start with one of those. The tables are always written whole.
func wanted(name: String) -> bool:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			return Array(arg.get_slice("=", 1).split(",")).any(func(start: String) -> bool: return name.begins_with(start))
	return true

## Where a breath, ray or shout leaves its user: height, and metres from the near end of its area. The game moves that start to
## the mouth or hand on screen (StockSpellFx.Source.cs). A shape that starts all over the body has no line here.
const SOURCES: Dictionary = {"blizzard": Vector2(1.1, 0.3), "rime": Vector2(1.1, 0.3), "avalanche": Vector2(1.3, 0.2), "jet": Vector2(0.95, -0.35), "ruin": Vector2(1.1, 0.35), "dragonfire": Vector2(1.0, 0.3), "bat_flames": Vector2(1.0, 0.3), "spew": Vector2(1.15, 0.4), "splinters": Vector2(0.6, 0.2), "sandblast": Vector2(1.15, 0.3), "bristles": Vector2(0.8, 0.15), "pierce": Vector2(1.25, 0.3), "breath": Vector2(0.75, 0), "cloud_cut": Vector2(0.95, 0.2), "scree_spill": Vector2(0.85, 0.2), "acid_spit": Vector2(0.95, 0.2), "wing_dust": Vector2(0.85, 0.15), "prismfan": Vector2(1.15, 0), "galeway": Vector2(0.85, 0.2), "shout": Vector2(1.2, 0), "strand": Vector2(0.95, 0), "twin_beams": Vector2(1.05, 0.1), "truth_beam": Vector2(1.1, 0.05), "whirl_line": Vector2(0.95, 0), "boulder": Vector2(0.14, 1), "roar": Vector2(1.25, 0), "wail": Vector2(1.25, 0), "bellow": Vector2(1.25, 0), "jangle": Vector2(1.1, 0), "warble": Vector2(1.3, 0), "undertone": Vector2(1.0, 0), "lament": Vector2(1.3, 0), "raven_song": Vector2(1.1, 0), "ghost_lament": Vector2(1.2, 0), "pan_pipes": Vector2(1.2, 0), "stare": Vector2(1.4, 0)}
const SHOUT_REACH: float = 4.6
## Shapes whose drawn wind lines open out from the mouth or hand.
const GATHERED: Array = ["blizzard", "rime", "sandblast", "galeway"]
const BOULDER_REACH: float = 6.0
const BOULDER_CLEARANCE: float = 0.9

static func source_of(look: Dictionary, weight: Dictionary) -> void:
	if not SOURCES.has(look["shape"]):
		return
	var start: Vector2 = SOURCES[look["shape"]]
	var area: float = look.get("area", 0.0)
	var length: float = look.get("length", 0.0)
	var centred: bool = String(look.get("footprint", "")).begins_with("cone") or look["shape"] == "galeway"
	weight["source"] = Vector3(0, start.x, start.y - (area if centred else 0.0))
	weight["reach"] = area * 2.0 if centred else length if length > 0.0 else area if area > 0.0 else SHOUT_REACH
	if look["shape"] in GATHERED:
		weight["gather"] = minf(1.5, weight["reach"] * 0.25)
	if look["shape"] == "boulder":
		weight["reach"] = BOULDER_REACH
		weight["clearance"] = BOULDER_CLEARANCE

func save_look(name: String, look: Dictionary) -> void:
	if not wanted(name):
		return
	var kit: Kit = Kit.new("Effect")
	Shapes.compose(kit, look)
	var weight: Dictionary = (LOOK_WEIGHT[look["shape"]] if not name.begins_with("extra-") else EXTRA_WEIGHT).duplicate()
	if weight.has("flash"):
		var tint: Color = (Shapes.material(look["material"])["light"][1] as Color) * 1.3
		tint.a = weight["flash"]
		weight["flash"] = tint
	weight["toward_viewer"] = Shapes.faces_viewer(look["shape"])
	source_of(look, weight)
	save_effect(name, kit, float(SECONDS.get(look["shape"], 1.95)), weight)

## A line becomes {material, shape, parts, icon, area}. A cone is always a breath; a line spell runs its length.
static func read_looks(path: String = LOOK_FILE) -> Dictionary:
	var looks: Dictionary = {}
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		if line.begins_with("#"):
			continue
		var r: PackedStringArray = line.split(" ", false)
		var look: Dictionary = {"material": r[1].get_slice(":", 0), "shape": r[2], "parts": [], "turn": turn_of(r[0])}
		if ":" in r[1]:
			look["hue"] = hues(r[1].get_slice(":", 1))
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
		elif r[5] == "space":
			look["area"] = 1.0
		elif r[5].begins_with("line"):
			look["length"] = float(r[5].trim_prefix("line"))
		look["arrival"] = r[4]
		look["footprint"] = r[5]
		look["wall"] = r[2] == "wall" and r[5] == "-"
		if r.size() > 6:
			look["floor"] = r[6]
		look["hard"] = r[0].begins_with("hit-") and r[0].ends_with("-critical")
		look.merge(TUNED.get(r[0], {}), true)
		looks[r[0]] = look
	return looks

## The same table for the game: which spell plays which scene, and how it arrives.
const TABLE: String = "res://scripts/fx/SpellVfxLooks.cs"
## Materials that gather light in another one's colours at the caster.
const CASTS: Dictionary = {"mist": "wind", "coral": "water", "hide": "earth", "steel": "metal", "grease": "earth", "venom": "acid", "plaque": "acid", "mucus": "acid", "rock": "earth", "clay": "earth", "vine": "wood", "iron": "metal"}
const FLIGHTS: Dictionary = {"force": "bolt", "blood": "spear", "arcane": "arcane", "wind": "gust", "mucus": "blob"}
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
		var arrival: PackedStringArray = (look["arrival"] as String).split(":")
		if arrival[0] in ["ray", "bolt", "lob"]:
			var flight: String = arrival[1] if arrival.size() > 1 else String(FLIGHTS.get(material, material))
			assert(BOLTS.has(flight), name)
			bolt = '"' + flight + '"'
		var drain: String = "null"
		if look["shape"] == "drain":
			drain = '"blood"' if material == "blood" else '"drain-' + material + '"'
			assert(BOLTS.has(drain.trim_prefix('"').trim_suffix('"')), name)
		var cast: String = CASTS.get(material, material)
		assert(Recipes.PALETTES.has(cast), name)
		lines.append('        ("%s", "%s", %s, %s, %s, %sf, %s, %s),' % [name, cast, bolt, drain, "false" if footprint == "-" else "true",
			String.num(radius), "true" if footprint.begins_with("cone") or footprint.begins_with("line") or look.get("aimed", false) else "false", "true" if look["wall"] else "false"])
	lines.append_array(["    };", "}", ""])
	var file: FileAccess = FileAccess.open(TABLE, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()

## What a thrown area flies as. The rest fly as acid.
const LOBBED: Dictionary = {"frost": "frost", "fire": "fire", "sand": "sand"}
## What a monster spits flies as a ball of it.
const SPAT: Dictionary = {"caustic-mucus": "slime", "spit-venom": "venom"}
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
		if footprint == "space":
			ahead = 1.0
		for kind: String in ["emanation", "burst", "line"]:
			if footprint.begins_with(kind):
				ahead = footprint.trim_prefix(kind).to_float()
		# What the user of a hit shows as it starts or on its way.
		var opening: String = ""
		if look["arrival"] == "hit" and abilities.has(name + "+"):
			var start: Dictionary = abilities[name + "+"]
			opening = " Opening = AbilityVfxMoment.%s, OpeningAhead = %sf," % [(start["arrival"] as String).capitalize(), String.num((start["footprint"] as String).trim_prefix("emanation").to_float())]
		if footprint.begins_with("fly:"):
			opening += ' Flies = "%s",' % footprint.trim_prefix("fly:")
		if opening != "":
			opening = " {" + opening.trim_suffix(",") + " }"
		lines.append('        ["%s"] = new("hd-feat-%s", %s, AbilityVfxMoment.%s, %sf%s)%s,' % [name, scene_name(name), '"hd-feat-%s-2"' % scene_name(name) if abilities.has(name + "+") else "null", (look["arrival"] as String).capitalize().replace(" ", ""), String.num(ahead),
			', "%s"' % SPAT[name] if SPAT.has(name) else ', "%s"' % LOBBED[look["material"]] if look["arrival"] == "burst" and LOBBED.has(look["material"]) else "", opening])
	lines.append_array(["    };", "}", ""])
	var file: FileAccess = FileAccess.open(ABILITY_TABLE, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()

## The small looks for what a hit leaves behind, and which ability shows which.
const EXTRA_FILE: String = "res://tools/vfx/spells/hd/extras.txt"
const EXTRA_TABLE: String = "res://scripts/fx/ExtraVfxLooks.cs"
func write_extras() -> void:
	var lines: PackedStringArray = ["// Written by tools/vfx/spells/hd/build.gd from extras.txt. Change that file and run the build.",
		"namespace Ungilded.Fx;", "", "public static partial class SpellVfxCatalog", "{",
		"    private static readonly System.Collections.Generic.Dictionary<string, string> ExtraLooks = new()", "    {"]
	for line: String in FileAccess.get_file_as_string(EXTRA_FILE).split("\n", false):
		if line.begins_with("#"):
			continue
		var r: PackedStringArray = line.strip_edges().split(" ", false)
		if r[0] == "look":
			save_look("extra-" + r[1], {"material": r[2], "shape": r[3], "sign": ICONS["skull"], "turn": turn_of(r[1])})
		elif r[0] == "mark":
			var first: String = r[1].get_slice(",", 0) + "-" + r[2]
			var look: Dictionary = {"material": r[3], "shape": r[5], "turn": turn_of(first)}
			if r[4] != "-":
				look["hue"] = hues(r[4])
			save_look("extra-" + first, look)
			for monster: String in r[1].split(","):
				lines.append('        ["%s:%s"] = "hd-extra-%s",' % [monster, r[2], first])
		else:
			for index: int in range(1, r.size()):
				lines.append('        ["%s"] = "hd-extra-%s",' % [r[index], r[0]])
	lines.append_array(["    };", "}", ""])
	var file: FileAccess = FileAccess.open(EXTRA_TABLE, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()

## A creature's own colours, dark to light: 2c3a1e,6f7f3a,c9cf8a
static func hues(codes: String) -> Array:
	return Array(codes.split(",")).map(func(code: String) -> Color: return Color(code))

static func turn_of(name: String) -> float:
	return float(name.hash() % 97 + 1) / 98.0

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
	wrapper.set("TowardViewer", weight.get("toward_viewer", false))
	wrapper.set("Source", weight.get("source", Vector3.ZERO))
	wrapper.set("Reach", weight.get("reach", 1.0))
	wrapper.set("Clearance", weight.get("clearance", 0.0))
	wrapper.set("Gather", weight.get("gather", 0.0))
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

func save_link(name: String) -> void:
	var kit: Kit = Kit.new("Effect")
	var staples: Script = load("res://tools/vfx/spells/hd/staples.gd")
	var beam: Node3D = staples.link(kit, name)
	var wrapper: Node3D = Node3D.new()
	wrapper.name = (name + "-link").to_pascal_case()
	wrapper.set_script(load("res://scripts/fx/SpellLinkFx.cs"))
	wrapper.set("Lifetime", LINKS[name])
	var effect: Node3D = kit.finish()
	wrapper.add_child(effect)
	own(effect, wrapper)
	wrapper.set("Beam", beam)
	wrapper.set("Animation", effect.get_node("LayersAnim"))
	assert(kit.animation.length <= LINKS[name], name)
	write("bolt-link-" + name, wrapper)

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
	assert(not wrapper.find_children("*", "VisualInstance3D", true, false).is_empty(), name + " draws nothing")
	var packed: PackedScene = PackedScene.new()
	assert(packed.pack(wrapper) == OK)
	assert(ResourceSaver.save(packed, OUTPUT + name + ".tscn") == OK)
	wrapper.free()

## Names every scene of this folder in the library. A fight loads the ones it plays.
static func register(effects: Array[String], links: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(OUTPUT):
		if not file.ends_with(".tscn"):
			continue
		var name: String = "hd-" + file.get_basename()
		(links if name.begins_with("hd-bolt-") else effects).append('"' + name + '": "' + OUTPUT + file + '"')
