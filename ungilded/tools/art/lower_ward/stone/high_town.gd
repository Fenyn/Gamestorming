extends SceneTree
## The palace and the high town over the gate, seen from the turn-back view on the stair. It is the city of the ridge view
## (tools/art/vista/aurenthal), built by the same scripts and cut down to what shows above the wall.
##   Godot --path . --position -4000,-4000 -s tools/art/lower_ward/stone/high_town.gd  (not headless: that cannot save the tiles)
## It writes high_town.res, high_town_tiles.res, high_town.tres, high_sky.res and high_sky.tres into assets/models/scenery/ward/. The model is in the map's metres.

const VISTA := "res://tools/art/vista/aurenthal/"
const OUT := "res://assets/models/scenery/ward/"
const HillCity := preload("res://tools/art/vista/aurenthal/hill_city.gd")
const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const Palace := preload("res://tools/art/vista/aurenthal/palace.gd")
const Splendour := preload("res://tools/art/vista/aurenthal/splendour.gd")
## The turn-back view, and how far off the great tower stands. The view blurs whatever is past 200 m.
const EYE := Vector3(22.75, 3.54, 9.752)
const AWAY := 170.0
## The tip of the great tower: its place in the city, and how high it stands over the eye.
const TIP := Vector3(-196, 920, -125)
const TIP_DEGREES := 27.0
## City metres from the eye to the tower. More makes the town smaller.
const SPAN := 3500.0
## Nothing lower or farther to the side than this shows from the view.
const LOW_DEGREES := 17.5
const SIDE_DEGREES := 12.0

var st := SurfaceTool.new()
var at_tip := EYE + Vector3(0, AWAY * tan(deg_to_rad(TIP_DEGREES)), -AWAY)
var kept := 0


func _initialize() -> void:
	var city := HillCity.new(true)
	var f := Faces.new(3)
	f.sun_at = city.open_sky
	city.taken = Palace.FOOTPRINT.duplicate()
	city.landmarks(f)
	Palace.new(f, city.hill)
	city.taken.append_array(Splendour.new(f, city.hill).clear)
	city.houses()
	city.aqueduct(f)
	city.ground(f, false)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := f.done()
	take(body, Transform3D.IDENTITY, Color.WHITE)
	for c in city.crowds:
		if c[0] == "slum":
			continue
		for i in c[1].instance_count:
			take(c[1].mesh, c[1].get_instance_transform(i), c[1].get_instance_color(i))
	st.index()
	var mesh := st.commit()
	mesh.resource_name = "high_town"
	mesh.surface_set_material(0, paint())
	ResourceSaver.save(mesh, OUT + "high_town.res", ResourceSaver.FLAG_COMPRESS)
	print("high_town %d tris, box %s" % [kept, mesh.get_aabb()])
	sky()
	quit()


## A sheet behind the town, wide enough for the whole gap between the houses.
func sky() -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(400, 200)
	sheet.center_offset = Vector3(EYE.x, 130, EYE.z - 240)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/ward_high_sky.gdshader")
	ResourceSaver.save(m, OUT + "high_sky.tres")
	sheet.material = ResourceLoader.load(OUT + "high_sky.tres", "", ResourceLoader.CACHE_MODE_REPLACE)
	ResourceSaver.save(sheet, OUT + "high_sky.res", ResourceSaver.FLAG_COMPRESS)


## Keeps the triangles that the view can see.
func take(mesh: Mesh, place: Transform3D, dye: Color) -> void:
	var a := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var turn := place.basis.inverse().transposed()
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, index.size(), 3):
		var p := [index[t], index[t + 1], index[t + 2]].map(func(i: int) -> Vector3: return at_tip + (place * points[i] - TIP) * AWAY / SPAN)
		var n := (turn * normals[index[t]]).normalized()
		var to: Vector3 = (p[0] + p[1] + p[2]) / 3.0 - EYE
		if n.dot(to.normalized()) > 0.06 or absf(to.x) > -to.z * tan(deg_to_rad(SIDE_DEGREES)):
			continue
		if p.map(func(q: Vector3) -> float: return (q - EYE).y / (EYE - q).z).max() < tan(deg_to_rad(LOW_DEGREES)):
			continue
		# A face is drawn from its front only, so all of them turn it to the view.
		if (p[1] - p[0]).cross(p[2] - p[0]).dot(to) < 0:
			p = [p[0], p[2], p[1]]
			t = -t - 1
		for k in 3:
			var i := index[t + k] if t >= 0 else index[-t - 1 + [0, 2, 1][k]]
			var tint: Color = a[Mesh.ARRAY_COLOR][i]
			st.set_normal(n)
			st.set_color(Color(tint.r * dye.r, tint.g * dye.g, tint.b * dye.b, tint.a * dye.a))
			st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
			st.set_uv2(a[Mesh.ARRAY_TEX_UV2][i])
			st.add_vertex(p[k])
		kept += 1


func paint() -> ShaderMaterial:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(VISTA + "tiles.png"))
	var images: Array[Image] = []
	for k in sheet.get_height() / 64:
		var one := sheet.get_region(Rect2i(0, k * 64, 64, 64))
		one.generate_mipmaps()
		images.append(one)
	var tiles := Texture2DArray.new()
	tiles.create_from_images(images)
	ResourceSaver.save(tiles, OUT + "high_town_tiles.res", ResourceSaver.FLAG_COMPRESS)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/ward_high_town.gdshader")
	m.set_shader_parameter("tiles", ResourceLoader.load(OUT + "high_town_tiles.res"))
	ResourceSaver.save(m, OUT + "high_town.tres")
	return ResourceLoader.load(OUT + "high_town.tres", "", ResourceLoader.CACHE_MODE_REPLACE)
