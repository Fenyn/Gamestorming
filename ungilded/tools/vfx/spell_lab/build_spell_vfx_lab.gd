extends SceneTree

const OUTPUT: String = "res://scenes/dev/spell_vfx_lab.tscn"
const LANE_SCRIPT: String = "res://scripts/dev/vfx_lab/lab_lane.gd"
const LAB_SCRIPT: String = "res://scripts/dev/vfx_lab/spell_vfx_lab.gd"
const PIXEL_SHADER: String = "res://assets/shaders/vfx/lab_pixel_surface.gdshader"

var lab_root: Control

func _initialize() -> void:
	normalize_resources("res://PolyBlocks/EffectBlocks/source_files")
	lab_root = Control.new()
	lab_root.name = "SpellVfxLab"
	var lab_script: Script = load(LAB_SCRIPT) as Script
	if lab_script == null or not lab_script.can_instantiate():
		push_error("The VFX lab script did not compile.")
		quit(1)
		return
	lab_root.set_script(lab_script)
	lab_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lab_root.theme = load("res://scenes/freeplay/assembly_theme.tres") as Theme
	lab_root.set("catalog_path", "res://assets/fx/spell_lab/catalog.json")
	lab_root.set("capture_path", "res://.godot/vfx_lab_shots")
	lab_root.set("initial_effect", 2)
	var background: ColorRect = ColorRect.new()
	background.color = Color("141b23")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_owned(background, lab_root, "Background")
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_owned(margin, lab_root, "Margin")
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	add_owned(layout, margin, "Layout")
	var heading_row: HBoxContainer = HBoxContainer.new()
	add_owned(heading_row, layout, "HeadingRow")
	var heading: Label = label("Spell VFX lab")
	heading.add_theme_font_size_override("font_size", 28)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_owned(heading, heading_row, "Heading")
	var spell_range: Button = Button.new()
	spell_range.text = "PF2e casting range"
	add_owned(spell_range, heading_row, "SpellRange")
	lab_root.set("spell_range_button", spell_range)
	lab_root.set("spell_range_path", "res://scenes/dev/spell_vfx_range.tscn")
	var controls: HBoxContainer = HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	add_owned(controls, layout, "Controls")
	var choice: OptionButton = OptionButton.new()
	choice.custom_minimum_size.x = 520
	add_owned(choice, controls, "Effect")
	lab_root.set("effect_choice", choice)
	for pair: Array in [["Replay", "replay_button"], ["Pause", "pause_button"], ["Capture", "capture_button"]]:
		var button: Button = Button.new()
		button.text = String(pair[0])
		add_owned(button, controls, String(pair[0]))
		lab_root.set(String(pair[1]), button)
	for pair: Array in [["Loop", "loop_button"], ["Slow", "slow_button"], ["Bright", "bright_button"], ["Close", "close_button"], ["Compare", "comparison_button"]]:
		var button: CheckButton = CheckButton.new()
		button.text = String(pair[0])
		button.button_pressed = pair[0] == "Loop"
		add_owned(button, controls, String(pair[0]))
		lab_root.set(String(pair[1]), button)
	var settings: HBoxContainer = HBoxContainer.new()
	settings.add_theme_constant_override("separation", 16)
	add_owned(settings, layout, "Settings")
	add_owned(label("Effect pixels"), settings, "PixelsLabel")
	var pixels: OptionButton = OptionButton.new()
	for size: int in [64, 128, 256]:
		pixels.add_item(str(size))
	pixels.select(2)
	add_owned(pixels, settings, "Pixels")
	lab_root.set("pixel_choice", pixels)
	add_owned(label("Scale"), settings, "ScaleLabel")
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.25
	slider.max_value = 2.0
	slider.step = 0.05
	slider.value = 1.0
	slider.custom_minimum_size.x = 240
	add_owned(slider, settings, "Scale")
	lab_root.set("scale_slider", slider)
	add_owned(label("Height"), settings, "HeightLabel")
	var height: HSlider = HSlider.new()
	height.min_value = 0.0
	height.max_value = 2.0
	height.step = 0.05
	height.custom_minimum_size.x = 160
	add_owned(height, settings, "Height")
	lab_root.set("height_slider", height)
	add_owned(label("Palette"), settings, "PaletteLabel")
	var palette: OptionButton = OptionButton.new()
	for family: String in ["Auto", "Fire", "Ice", "Green", "Gold", "Arcane"]:
		palette.add_item(family)
	add_owned(palette, settings, "Palette")
	lab_root.set("palette_choice", palette)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	add_owned(columns, layout, "Columns")
	var lane_paths: Array[NodePath] = []
	for index: int in range(3):
		var lane: VBoxContainer = make_lane(index, columns)
		lane_paths.append(lab_root.get_path_to(lane))
	lab_root.set("lane_paths", lane_paths)
	var status: Label = label("")
	add_owned(status, layout, "Status")
	lab_root.set("status", status)
	var packed: PackedScene = PackedScene.new()
	var error: Error = packed.pack(lab_root)
	if error == OK:
		error = ResourceSaver.save(packed, OUTPUT)
	print("VFX LAB BUILD: ", error_string(error))
	lab_root.free()
	quit(0 if error == OK else 1)

func make_lane(index: int, columns: Node) -> VBoxContainer:
	var lane: VBoxContainer = VBoxContainer.new()
	lane.set_script(load(LANE_SCRIPT))
	lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_owned(lane, columns, "Lane" + str(index))
	lane.set("style", index)
	var title: Label = label(["Stock 3D", "Pixel render", "Pixel + palette"][index])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if index > 0:
		title.tooltip_text = "Lights and ground decals keep their source rendering."
	add_owned(title, lane, "Title")
	lane.set("title", title)
	var container: SubViewportContainer = SubViewportContainer.new()
	container.stretch = true
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_owned(container, lane, "Display")
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(500, 700)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_owned(viewport, container, "Stage")
	var stage: Node3D = Node3D.new()
	add_owned(stage, viewport, "World")
	var look: Node = (load("res://scenes/looks/sewer.tscn") as PackedScene).instantiate()
	var environment: Environment = (look.get_node("WorldEnvironment") as WorldEnvironment).environment.duplicate(true) as Environment
	look.free()
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_owned(world_environment, stage, "Environment")
	lane.set("stage_environment", world_environment)
	var camera: Camera3D = make_camera()
	add_owned(camera, stage, "Camera")
	lane.set("stage_camera", camera)
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50, -35, 0)
	key.light_color = Color("b6c4d0")
	key.light_energy = 0.32
	add_owned(key, stage, "Key")
	lane.set("key_light", key)
	make_stage(stage, lane)
	var effects: Node3D = Node3D.new()
	add_owned(effects, stage, "Effects")
	lane.set("stage_effects", effects)
	var support: Node3D = Node3D.new()
	add_owned(support, stage, "EffectSupport")
	lane.set("support_root", support)
	var isolated: SubViewport = SubViewport.new()
	isolated.size = Vector2i(256, 256)
	isolated.own_world_3d = true
	isolated.transparent_bg = true
	add_owned(isolated, lane, "EffectViewport")
	lane.set("effect_viewport", isolated)
	var isolated_world: Node3D = Node3D.new()
	add_owned(isolated_world, isolated, "World")
	var isolated_environment: WorldEnvironment = WorldEnvironment.new()
	isolated_environment.environment = environment.duplicate(true) as Environment
	add_owned(isolated_environment, isolated_world, "Environment")
	lane.set("effect_environment", isolated_environment)
	var isolated_camera: Camera3D = make_camera()
	isolated_camera.size = 5.12
	add_owned(isolated_camera, isolated_world, "Camera")
	lane.set("effect_camera", isolated_camera)
	var isolated_key: DirectionalLight3D = key.duplicate() as DirectionalLight3D
	add_owned(isolated_key, isolated_world, "Key")
	lane.set("effect_key", isolated_key)
	var isolated_effects: Node3D = Node3D.new()
	add_owned(isolated_effects, isolated_world, "Effects")
	lane.set("isolated_effects", isolated_effects)
	var surface: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(5.12, 5.12)
	surface.mesh = quad
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(PIXEL_SHADER) as Shader
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_owned(surface, stage, "PixelEffect")
	lane.set("pixel_surface", surface)
	return lane

func make_stage(stage: Node3D, lane: VBoxContainer) -> void:
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2(12, 12)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/textures/terrain/sewer/floor_a.png") as Texture2D
	material.uv1_scale = Vector3(8, 8, 8)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mesh.material = material
	var floor_node: MeshInstance3D = MeshInstance3D.new()
	floor_node.mesh = mesh
	add_owned(floor_node, stage, "Floor")
	lane.set("floor_surface", floor_node)
	var sprite: Sprite3D = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/heroes/player/rest_1.png") as Texture2D
	sprite.pixel_size = 0.02
	sprite.position.y = (sprite.texture.get_height() * 0.5 - 6.0) * 0.02
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_owned(sprite, stage, "Target")
	var ally: Sprite3D = sprite.duplicate() as Sprite3D
	ally.position += Vector3(-2.0, 0, 0)
	add_owned(ally, stage, "Caster")
	var torch_light: OmniLight3D = OmniLight3D.new()
	torch_light.position = Vector3(-2.2, 2.0, 1.0)
	torch_light.light_color = Color("ffb76b")
	torch_light.light_energy = 1.5
	torch_light.omni_range = 6.0
	add_owned(torch_light, stage, "TorchLight")

func make_camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	camera.current = true
	return camera

func label(text: String) -> Label:
	var result: Label = Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", 18)
	return result

func add_owned(node: Node, parent: Node, node_name: String) -> void:
	node.name = node_name
	parent.add_child(node)
	node.owner = lab_root

func normalize_resources(directory: String) -> void:
	for folder: String in DirAccess.get_directories_at(directory):
		normalize_resources(directory.path_join(folder))
	for file: String in DirAccess.get_files_at(directory):
		if file.get_extension() in ["material", "mesh"]:
			var path: String = directory.path_join(file)
			var resource: Resource = load(path)
			if resource != null:
				ResourceSaver.save(resource, path)
