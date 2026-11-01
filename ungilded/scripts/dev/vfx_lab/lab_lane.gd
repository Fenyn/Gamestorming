class_name VfxLabLane
extends VBoxContainer

@export var style: int = 0
@export var stage_camera: Camera3D
@export var effect_camera: Camera3D
@export var stage_environment: WorldEnvironment
@export var effect_environment: WorldEnvironment
@export var stage_effects: Node3D
@export var support_root: Node3D
@export var isolated_effects: Node3D
@export var effect_viewport: SubViewport
@export var pixel_surface: MeshInstance3D
@export var floor_surface: MeshInstance3D
@export var key_light: DirectionalLight3D
@export var effect_key: DirectionalLight3D
@export var title: Label
@export var pixel_span: float = 5.12

var current_effect: Node3D
var _dark: Environment
var _support: LabEffectSupport = LabEffectSupport.new()
var _floor: Material

func _ready() -> void:
	_dark = stage_environment.environment.duplicate(true) as Environment
	_floor = floor_surface.get_active_material(0)
	pixel_surface.visible = style > 0
	effect_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if style > 0 else SubViewport.UPDATE_DISABLED
	(pixel_surface.material_override as ShaderMaterial).set_shader_parameter("effect_texture", effect_viewport.get_texture())
	set_close(false)
	set_bright(false)

func _process(_delta: float) -> void:
	_support.sync()

func set_active(active: bool) -> void:
	visible = active
	var stage: SubViewport = stage_camera.get_viewport() as SubViewport
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	effect_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active and style > 0 else SubViewport.UPDATE_DISABLED
	if not active:
		clear_effect()

func play(entry: Dictionary, effect_scale: float, height: float = 0.0, palette: String = "") -> void:
	clear_effect()
	var parent: Node3D = stage_effects if style == 0 else isolated_effects
	current_effect = LabEffectPlayer.spawn(entry, parent, effect_scale)
	if is_instance_valid(current_effect):
		current_effect.position.y += height
		if style > 0:
			_support.attach(current_effect, support_root)
	var material: ShaderMaterial = pixel_surface.material_override as ShaderMaterial
	material.set_shader_parameter("use_palette", style == 2)
	var ramps: Dictionary = {
		"fire": [Color("4b2935"), Color("b64a35"), Color("edaa55"), Color("eee5d2")],
		"ice": [Color("253b54"), Color("477f9b"), Color("a2d2d0"), Color("eee5d2")],
		"green": [Color("425a26"), Color("779539"), Color("a9bf58"), Color("e2e5a9")],
		"gold": [Color("5a4539"), Color("a58150"), Color("d7bf82"), Color("eee5d2")],
		"arcane": [Color("352b50"), Color("775a99"), Color("bda1d2"), Color("eee5d2")],
	}
	var family: String = String(entry.get("family", "arcane")) if palette.is_empty() else palette
	var ramp: Array = ramps.get(family, ramps.arcane)
	for index: int in range(4):
		material.set_shader_parameter(["shadow_color", "body_color", "light_color", "core_color"][index], ramp[index])

func clear_effect() -> void:
	_support.clear()
	if is_instance_valid(current_effect):
		current_effect.get_parent().remove_child(current_effect)
		current_effect.queue_free()
	current_effect = null

func set_resolution(pixels: int) -> void:
	effect_viewport.size = Vector2i(pixels, pixels)

func set_close(close_view: bool) -> void:
	stage_camera.size = 4.2 if close_view else 8.0
	effect_camera.size = pixel_span
	var center: Vector3 = Vector3(0, 0.8, 0)
	stage_camera.look_at_from_position(center + Vector3(10.9, 18.4, 10.9), center)
	effect_camera.look_at_from_position(center + Vector3(10.9, 18.4, 10.9), center)
	pixel_surface.position = center
	pixel_surface.basis = stage_camera.basis

func set_bright(bright: bool) -> void:
	var environment: Environment = _dark.duplicate(true) as Environment
	environment.fog_enabled = false
	if bright:
		environment.ambient_light_energy = 1.1
		environment.background_color = Color("8b9b9e")
		environment.tonemap_exposure = 1.0
	stage_environment.environment = environment
	key_light.light_energy = 1.0 if bright else 0.32
	var isolated: Environment = environment.duplicate(true) as Environment
	isolated.background_mode = Environment.BG_COLOR
	isolated.background_color = Color(0, 0, 0, 0)
	isolated.glow_enabled = false
	isolated.ssao_enabled = false
	effect_environment.environment = isolated
	effect_key.light_energy = key_light.light_energy
	if bright:
		var bright_floor: StandardMaterial3D = StandardMaterial3D.new()
		bright_floor.albedo_color = Color("d8d4c2")
		bright_floor.roughness = 1.0
		floor_surface.material_override = bright_floor
	else:
		floor_surface.material_override = _floor
