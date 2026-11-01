extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Arc = preload("res://tools/vfx/spells/arcane_shapes.gd")

static func despair(b: Tools) -> void:
	var color: Color = Color(0.52,0.23,0.6)
	Arc.ground(b, color)
	var canopy: MeshInstance3D = Arc.arc(b, "DespairCanopy", 0.42,0.16,2.0,color,
		Color(0.025,0.008,0.04,0.96))
	canopy.position = Vector3(0,0.15,0.36)
	canopy.rotation.z = 0.55
	b.motion(canopy, 0, 0.74, Vector3(0,-0.4,0), Vector3.ZERO, 0.55)
	b.key(canopy, "scale", 0.08, Vector3(1.15,0.75,1))
	b.key(canopy, "scale", 0.36, Vector3(0.9,0.6,1))
	Arc.age(b, canopy, 0, 0.74)
	for index: int in 3:
		var side: float = index - 1.0
		var fold: MeshInstance3D = b.spindle("FallingDespair" + str(index),
			[Vector3(side * 0.35,0.4,0), Vector3(side * 0.36,0.15,0.04),
			Vector3(side * 0.28,-0.12,0.07), Vector3(side * 0.10,-0.42,0)],
			0.27 if index != 1 else 0.14, color, 0)
		fold.position = Vector3(0,0.05,0.4 + index * 0.025)
		Arc.skin(fold,Color(0.018,0.004,0.03,0.95),color,Color(0.78,0.42,0.74),0.9,true)
		(fold.material_override as ShaderMaterial).set_shader_parameter("core_mix",0.55)
		var delay: float = 0.01 + index * 0.025
		b.motion(fold,delay,0.68,Vector3(0,-0.15,0),Vector3.ZERO,0.25)
		b.key(fold,"scale",delay,Vector3(0.9,0.65,1))
		b.key(fold,"scale",delay + 0.07,Vector3(1,0.85,1))
		b.key(fold,"scale",delay + 0.20,Vector3(0.85,1.05,1))
		Arc.age(b,fold,delay,0.68)
	b.particles("DespairAsh","splash/slime_splash_2","",8,0.18,0.55,
		Color(0.2,0.07,0.24,0.55),Vector2(0.025,0.045),Vector2(0.04,0.12),Vector3(0,-0.35,0),false)
	b.light("DespairContact",color,0.04,0.28,Vector3(0,0.3,0))

static func stupefy(b: Tools) -> void:
	var color: Color = Color(0.64,0.46,0.9)
	Arc.ground(b,color)
	var positions: Array[Vector3] = [Vector3(-0.36,0.28,0.42),Vector3(0,0.52,0.46),Vector3(0.36,0.30,0.5)]
	for index: int in 3:
		var segment: MeshInstance3D = thought_fragment(b,"BrokenThought" + str(index),color)
		segment.position = positions[index]
		var initial: Vector3 = Vector3(0.1,index * 0.15,[-0.8,0.15,1.1][index])
		segment.rotation = initial
		var delay: float = index * 0.055
		b.motion(segment,delay,0.70,Vector3((index - 1) * 0.18,-0.4,0),Vector3.ZERO,0.2)
		b.key(segment,"scale",delay + 0.05,Vector3.ONE)
		b.key(segment,"scale",delay + 0.28,Vector3.ONE * 0.95)
		b.key(segment,"position",delay + 0.18,positions[index] + Vector3((index - 1) * 0.05,0.06,0))
		b.key(segment,"rotation",delay + 0.14,initial + Vector3(0,0,0.3))
		b.key(segment,"rotation",delay + 0.28,initial + Vector3(0.15,0.3,-0.2))
		b.key(segment,"rotation",delay + 0.48,initial + Vector3(0.4,-0.2,0.8))
		b.key(segment,"rotation",delay + 0.70,initial + Vector3(0.6,0.4,1.35))
		Arc.age(b,segment,delay,0.70)
	Arc.fragments(b,color,7,0.22)
	b.light("ThoughtFalter",color,0.025,0.32,Vector3(0,0.35,0))

static func thought_fragment(b: Tools, label: String, color: Color) -> MeshInstance3D:
	var points: Array[Vector3] = [Vector3(-0.26,0.02,0),Vector3(-0.08,0.16,0),
		Vector3(0.08,-0.02,0),Vector3(0.25,0.12,0)]
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step: int in 3:
		for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(1,0)]:
			var point: int = step + corner.x
			surface.set_uv(Vector2(point / 3.0,corner.y))
			surface.add_vertex(points[point] + Vector3(0,(corner.y - 0.5) * 0.25,0))
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label,surface.commit(),color,0)
	Arc.skin(node,Color(0.025,0.012,0.065,0.95),color,Color(0.9,0.76,1),1.2)
	return node
