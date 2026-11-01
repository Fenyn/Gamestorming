extends RefCounted
## Elemental family dispatch. Geometry supplies the event, stock particles its residue.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Solid = preload("res://tools/vfx/spells/elemental_solids.gd")
const Impact = preload("res://tools/vfx/spells/elemental_impacts.gd")
const Wave = preload("res://tools/vfx/spells/elemental_waves.gd")
const Liquid = preload("res://tools/vfx/spells/elemental_liquids.gd")
const FAMILIES: Array[String] = ["frost", "acid", "water", "earth", "growth", "slick", "splinters", "bone", "crashing-wave"]

static func supports(family: String) -> bool:
	return family in FAMILIES

static func build(family: String) -> Node3D:
	var b: Tools = Tools.new("Effect")
	match family:
		"frost": Solid.frost(b)
		"earth": Solid.earth(b)
		"growth": Solid.growth(b)
		"acid": Liquid.acid(b)
		"water": Liquid.water(b)
		"slick": Liquid.slick(b)
		"splinters": Impact.burst(b, false)
		"bone": Impact.burst(b, true)
		"crashing-wave": Wave.crashing_wave(b)
	return b.finish()
