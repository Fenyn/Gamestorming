extends SceneTree

const OUTPUT: String = "res://scenes/fx/spells/"
const SOURCE: String = "res://PolyBlocks/EffectBlocks/assets/"
const Accents = preload("res://tools/vfx/spells/spell_accents.gd")
const Bursts = preload("res://tools/vfx/spells/spell_bursts.gd")
const Layers = preload("res://tools/vfx/spells/spell_layers.gd")
const Hd = preload("res://tools/vfx/spells/hd/build.gd")
const FAMILIES: Dictionary = {
	"fire": ["explosions/explosion_light", 1.2, 1.6, 0.12],
	"fire-burst": ["fire/fire_heavy", 0.75, 1.8, 0.35],
	"sonic": ["energy/electric_waves", 0.6, 1.4, 0.15],
	"shadow-wave": ["energy/electric_waves", 0.7, 1.6, 0.2],
	"spirit": ["loot/pheonix", 1.5, 1.8, 0.5],
	"runic": ["ground_effects/ground_effect_2", 2.0, 1.8, 0.2],
	"electric": ["energy/electric_sparks_2", 2.0, 1.4, 0.5],
	"frost": ["impacts/impact_5", 1.4, 1.4, 0.12],
	"acid": ["splash/slime_splash_1", 1.0, 1.8, 0.12],
	"force": ["impacts/impact_2", 1.2, 1.3, 0.1],
	"vitality": ["impacts/impact_7", 1.4, 1.3, 0.1],
	"void": ["splash/slime_splash_2", 1.0, 1.5, 0.1],
	"mental": ["loot/eyes", 1.3, 1.3, 0.5],
	"wind": ["impacts/impact_3", 1.4, 1.2, 0.12],
	"earth": ["attacks/attack_earth", 0.65, 1.8, 0.12],
	"growth": ["ground_effects/ground_effect_1", 1.8, 1.5, 0.2],
	"water": ["water/water_foam", 1.0, 1.2, 0.18],
	"slick": ["water/water", 0.2, 1.6, 0.5],
	"healing": ["loot/healing", 2.0, 1.8, 0.6],
	"ward": ["ground_effects/ground_effect_2", 2.0, 1.6, 0.2],
	"boon": ["ground_effects/ground_effect_1", 2.0, 1.6, 0.2],
	"spirit-link": ["loot/healing", 1.0, 1.2, 0.2],
	"splinters": ["impacts/impact_2", 1.0, 1.1, 0.1],
	"bone": ["impacts/impact_2", 1.0, 1.1, 0.1],
	"crashing-wave": ["water/water_foam", 1.0, 1.3, 0.1],
	"temporal": ["energy/electric_sparks_2", 1.0, 1.3, 0.1],
	"force-bolt": ["impacts/impact_2", 1.0, 1.1, 0.1],
	"blazing-bolt": ["explosions/explosion_light", 1.0, 1.2, 0.1],
	"fireball": ["explosions/explosion_light", 1.0, 1.4, 0.1],
	"noise-blast": ["energy/electric_waves", 1.0, 1.1, 0.1],
	"agonizing-despair": ["loot/eyes", 1.0, 1.2, 0.1],
	"stupefy": ["loot/eyes", 1.0, 1.2, 0.1],
	"sudden-bolt": ["energy/electric_sparks_2", 1.0, 1.1, 0.1],
	"blistering-invective": ["fire/fire_heavy", 1.0, 1.4, 0.1],
	"holy-light": ["impacts/impact_7", 1.0, 1.2, 0.1],
	"admonishing-ray": ["impacts/impact_7", 1.0, 1.2, 0.1],
	"sudden-blight": ["splash/slime_splash_2", 1.0, 1.2, 0.1],
}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var adapter: Script = load("res://scripts/fx/StockSpellFx.cs") as Script
	if adapter == null or not adapter.can_instantiate():
		push_error("Build Ungilded before generating spell effect scenes.")
		quit(1)
		return
	var lines: Array[String] = ["[gd_resource type=\"Resource\" format=3]", "",
		"[ext_resource type=\"Script\" path=\"res://scripts/fx/SpellVfxLibrary.cs\" id=\"library\"]"]
	# With --hd-only the older scenes stay as they are, and only the list of effects is written again.
	var hd_only: bool = OS.get_cmdline_user_args().has("--hd-only")
	for family: String in FAMILIES:
		if hd_only:
			lines.append('[ext_resource type="PackedScene" path="' + OUTPUT + family + '.tscn" id="' + family + '"]')
			continue
		var config: Array = FAMILIES[family]
		var source: PackedScene = load(SOURCE + String(config[0]) + ".tscn") as PackedScene
		if source == null:
			push_error("Missing stock effect: " + String(config[0]))
			quit(1)
			return
		var wrapper: Node3D = Node3D.new()
		wrapper.name = "Spell" + family.capitalize()
		wrapper.set_script(adapter)
		wrapper.set("Family", family)
		wrapper.set("SourceScale", float(config[1]))
		wrapper.set("Lifetime", float(config[2]))
		wrapper.set("EmissionSeconds", float(config[3]))
		var original: Node3D = source.instantiate() as Node3D
		var layered: bool = Layers.supports(family) and not OS.get_cmdline_user_args().has("--flat-baseline")
		wrapper.set("FaceCamera", family == "void" or (layered and family in ["force", "wind", "mental",
			"force-bolt", "blazing-bolt", "agonizing-despair", "stupefy", "holy-light", "admonishing-ray", "blistering-invective"]))
		var effect: Node3D = Layers.build(family) if layered else original.duplicate(0) as Node3D
		original.free()
		if layered:
			wrapper.set("SourceScale", 1.0)
		effect.name = "Effect"
		wrapper.add_child(effect)
		if family == "mental" and not layered:
			var eyes: GPUParticles3D = effect.get_node("Element") as GPUParticles3D
			eyes.one_shot = true
			eyes.explosiveness = 1.0
			eyes.scale = Vector3.ONE
			eyes.lifetime = 0.9
		if family == "fire-burst" and not layered:
			var fire_light: OmniLight3D = effect.get_node("OmniLight3D") as OmniLight3D
			fire_light.light_color = Color(1.0, 0.35, 0.08)
			fire_light.light_energy = 0.8
		if family in ["ward", "boon", "growth", "runic"] and not layered:
			var mesh: MeshInstance3D = effect as MeshInstance3D
			var material: ShaderMaterial = mesh.get_active_material(0).duplicate(true) as ShaderMaterial
			var texture: GradientTexture2D = material.get_shader_parameter("gradient_texture") as GradientTexture2D
			for index: int in texture.gradient.get_point_count():
				var color: Color = texture.gradient.get_color(index)
				if family == "boon" and color.a > 0:
					color = Color(1.2, 0.7, 0.12, color.a)
				color.a = minf(color.a * 15.0, 0.8)
				texture.gradient.set_color(index, color)
			material.set_shader_parameter("emission_tint", Color(0.4, 0.7, 1.0) if family == "ward" else Color(1.0, 0.8, 0.3))
			mesh.material_override = material
		if family == "slick" and not layered:
			var mesh: MeshInstance3D = effect as MeshInstance3D
			var material: ShaderMaterial = mesh.get_active_material(0).duplicate(true) as ShaderMaterial
			material.set_shader_parameter("wave_strength", 0.01)
			material.set_shader_parameter("water_color", Color(0.12, 0.1, 0.18, 1))
			material.set_shader_parameter("ripple_color", Color(0.3, 0.25, 0.4, 1))
			material.set_shader_parameter("water_transparency", 0.3)
			mesh.material_override = material
		if family == "earth" and not layered:
			(effect.get_node("Sparks") as Node3D).position.z = 0
			(effect.get_node("Crack") as Node3D).position.z = 0
		if family == "water" and not layered:
			var foam: GPUParticles3D = effect as GPUParticles3D
			var material: ParticleProcessMaterial = foam.process_material.duplicate(true) as ParticleProcessMaterial
			material.emission_sphere_radius = 0.55
			material.scale_min = 0.25
			material.scale_max = 0.5
			material.initial_velocity_min = 0.5
			material.initial_velocity_max = 1.0
			material.direction = Vector3.UP
			material.gravity = Vector3(0, -1.5, 0)
			foam.process_material = material
			foam.amount = 32
			foam.one_shot = true
			foam.explosiveness = 1.0
		if not layered:
			Accents.add(effect, family, float(config[1]))
			Bursts.add(effect, family, float(config[1]))
		prepare(effect, wrapper)
		wrapper.set("Effect", effect)
		if effect.has_node("Ground"):
			wrapper.set("GroundAnchor", effect.get_node("Ground"))
		var emitters: Array[NodePath] = []
		var timeline_emitters: Array[NodePath] = []
		var animations: Array[NodePath] = []
		var draws: Array[NodePath] = []
		var lights: Array[NodePath] = []
		var decals: Array[NodePath] = []
		collect(effect, wrapper, emitters, animations, draws, lights, decals, timeline_emitters)
		if layered:
			assert(emitters.is_empty(), "Layered particles must be owned by their timeline.")
			assert(timeline_emitters.size() > 0 and timeline_emitters.size() <= 4)
			assert(lights.size() <= 2 and animations.size() == 1)
			var count: int = 0
			for path: NodePath in timeline_emitters:
				var emitter: GPUParticles3D = wrapper.get_node(path) as GPUParticles3D
				assert(not emitter.use_fixed_seed and emitter.one_shot)
				count += emitter.amount
			assert(count <= 96)
			print("LAYER AUDIT ", family, ": ", timeline_emitters.size(), " emitters / ", count, " particles / ", lights.size(), " lights")
		wrapper.set("Emitters", emitters)
		wrapper.set("TimelineEmitters", timeline_emitters)
		wrapper.set("Animations", animations)
		wrapper.set("Draws", draws)
		wrapper.set("Lights", lights)
		wrapper.set("Decals", decals)
		var packed: PackedScene = PackedScene.new()
		var error: Error = packed.pack(wrapper)
		if error == OK:
			error = ResourceSaver.save(packed, OUTPUT + family + ".tscn")
		wrapper.free()
		if error != OK:
			push_error("Spell effect build failed: " + family)
			quit(1)
			return
		lines.append('[ext_resource type="PackedScene" path="' + OUTPUT + family + '.tscn" id="' + family + '"]')
	var link_entries: Array[String] = []
	for family: String in ["electric", "fire-ray"]:
		if not hd_only:
			build_link(family)
		lines.append('[ext_resource type="PackedScene" path="' + OUTPUT + family + '_link.tscn" id="' + family + '_link"]')
		link_entries.append('"' + family + '": ExtResource("' + family + '_link")')
	var hd_effects: Array[String] = []
	Hd.register(lines, hd_effects, link_entries)
	lines.append('\n[resource]\nscript = ExtResource("library")\nLinks = Dictionary[String, PackedScene]({' + ", ".join(link_entries) + '})\nEffects = Dictionary[String, PackedScene]({')
	var entries: Array[String] = []
	for family: String in FAMILIES:
		entries.append('"' + family + '": ExtResource("' + family + '")')
	entries.append_array(hd_effects)
	lines.append(",\n".join(entries))
	lines.append("})\n")
	var file: FileAccess = FileAccess.open(OUTPUT + "spell_effects.tres", FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	print("SPELL VFX BUILD: PASS (", FAMILIES.size(), " families)")
	quit()

func build_link(family: String) -> void:
	var wrapper: Node3D = Node3D.new()
	wrapper.name = family.capitalize().replace(" ", "") + "Link"
	wrapper.set_script(load("res://scripts/fx/SpellLinkFx.cs"))
	wrapper.set("Lifetime", 0.5)
	var beam: Node3D = Layers.Study.electric_link() if family == "electric" else Layers.Directed.fire_ray()
	wrapper.add_child(beam)
	prepare(beam, wrapper)
	wrapper.set("Beam", beam)
	wrapper.set("Animation", beam.get_node("LayersAnim"))
	var packed: PackedScene = PackedScene.new()
	assert(packed.pack(wrapper) == OK)
	assert(ResourceSaver.save(packed, OUTPUT + family + "_link.tscn") == OK)
	wrapper.free()

func prepare(node: Node, wrapper: Node3D) -> void:
	# Save concrete nodes with demo scripts detached; gameplay never scans or edits the imported scene.
	node.set_script(null)
	node.scene_file_path = ""
	node.owner = wrapper
	if node is GPUParticles3D:
		var emitter: GPUParticles3D = node as GPUParticles3D
		emitter.emitting = false
		emitter.use_fixed_seed = false
		emitter.local_coords = true
		emitter.visibility_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	for child: Node in node.get_children():
		prepare(child, wrapper)

func collect(node: Node, wrapper: Node3D, emitters: Array[NodePath], animations: Array[NodePath],
		draws: Array[NodePath], lights: Array[NodePath], decals: Array[NodePath], timeline_emitters: Array[NodePath]) -> void:
	var path: NodePath = wrapper.get_path_to(node)
	if node is GPUParticles3D:
		var emitter: GPUParticles3D = node as GPUParticles3D
		var is_subordinate: bool = false
		for candidate: Node in wrapper.find_children("*", "GPUParticles3D", true, false):
			var parent: GPUParticles3D = candidate as GPUParticles3D
			if not parent.sub_emitter.is_empty() and parent.get_node_or_null(parent.sub_emitter) == emitter:
				is_subordinate = true
				break
		if not is_subordinate and not emitter.has_meta("timeline_emitter"):
			emitters.append(path)
		elif emitter.has_meta("timeline_emitter"):
			timeline_emitters.append(path)
	if node is AnimationPlayer:
		animations.append(path)
	if node is GeometryInstance3D:
		draws.append(path)
	if node is Light3D:
		lights.append(path)
	if node is Decal:
		decals.append(path)
	for child: Node in node.get_children():
		collect(child, wrapper, emitters, animations, draws, lights, decals, timeline_emitters)
