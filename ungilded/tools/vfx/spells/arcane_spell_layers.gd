extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Damage = preload("res://tools/vfx/spells/arcane_spell_damage.gd")
const Mind = preload("res://tools/vfx/spells/arcane_spell_mind.gd")
const FAMILIES: Array[String] = ["force-bolt", "blazing-bolt", "fireball", "noise-blast", "agonizing-despair", "stupefy"]

static func supports(family: String) -> bool:
	return family in FAMILIES

static func build(family: String) -> Node3D:
	var b: Tools = Tools.new("Effect")
	match family:
		"force-bolt": Damage.force_bolt(b)
		"blazing-bolt": Damage.blazing_bolt(b)
		"fireball": Damage.fireball(b)
		"noise-blast": Damage.noise_blast(b)
		"agonizing-despair": Mind.despair(b)
		"stupefy": Mind.stupefy(b)
	return b.finish()
