## CPU-side copy of the planet shader globals.
##
## RenderingServer.global_shader_parameter_get returns null outside the editor, so a script that
## needs a global's current value cannot read it back. Writers call set_value() instead of
## RenderingServer.global_shader_parameter_set, and readers call get_value(). A name that was
## never written reads its default from the [shader_globals] section of project.godot.
##
##     const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
##     AtmoGlobals.set_value(&"day_time", 0.25)
extends RefCounted

static var _values: Dictionary = {}


static func set_value(global_name: StringName, value: float) -> void:
	_values[global_name] = value
	RenderingServer.global_shader_parameter_set(global_name, value)


static func get_value(global_name: StringName) -> float:
	if _values.has(global_name):
		return float(_values[global_name])
	var entry: Variant = ProjectSettings.get_setting("shader_globals/" + String(global_name), null)
	var value: float = 0.0
	if entry is Dictionary:
		var spec: Dictionary = entry
		value = float(spec.get("value", 0.0))
	_values[global_name] = value
	return value


## Puts every written global back to its project default. Tests and dev scenes only.
static func reset() -> void:
	var written: Array = _values.keys()
	_values.clear()
	for key: Variant in written:
		var global_name: StringName = key
		RenderingServer.global_shader_parameter_set(global_name, get_value(global_name))
