extends RefCounted
## Family dispatch. Each recipe owns its geometry and timeline; runtime playback stays shared.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Study = preload("res://tools/vfx/spells/study_layers.gd")
const Elemental = preload("res://tools/vfx/spells/elemental_layers.gd")
const Sacred = preload("res://tools/vfx/spells/sacred_layers.gd")
const Arcane = preload("res://tools/vfx/spells/arcane_layers.gd")
const ArcaneSpells = preload("res://tools/vfx/spells/arcane_spell_layers.gd")
const Temporal = preload("res://tools/vfx/spells/temporal_layers.gd")
const Directed = preload("res://tools/vfx/spells/directed_spell_layers.gd")

static func supports(family: String) -> bool:
	return family in ["fire", "electric", "void"] or Elemental.supports(family) or Sacred.supports(family) or Arcane.supports(family) or ArcaneSpells.supports(family) or Temporal.supports(family) or Directed.supports(family)

static func build(family: String) -> Node3D:
	if ArcaneSpells.supports(family):
		return ArcaneSpells.build(family)
	if Temporal.supports(family):
		return Temporal.build(family)
	if Directed.supports(family):
		return Directed.build(family)
	if Elemental.supports(family):
		return Elemental.build(family)
	if Sacred.supports(family):
		return Sacred.build(family)
	if Arcane.supports(family):
		return Arcane.build(family)
	var b: Tools = Tools.new("Effect")
	match family:
		"fire": Study.ignition(b)
		"electric": Study.electric_contact(b)
		"void": Study.void_warp(b)
		_: assert(false, "Unknown spell effect family: " + family)
	return b.finish()
