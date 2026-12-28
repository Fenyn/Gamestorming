extends SceneTree
## Takes the crooked leaded panes out of the ward's houses and puts the windows of plan.json in, straight into the meshes of the houses.
## A mesh that has its windows is left alone. Run it again after build_timber.gd, build_stone.gd or build_street.gd has written a house anew:
##   python tools/art/lower_ward/windows/draw_windows.py
##   Godot --headless --path . -s tools/art/lower_ward/windows/put_windows.gd
## plan.json names the place, the kind and the light of every window. plan_windows.py wrote it from windows.json, the list of the old panes.
## Frames, bars, boards and unlit glass go in the house's own surface, so they wear its tint and dissolve with it. Lit glass has a surface of its own.

const HERE := "res://tools/art/lower_ward/"
const WARD := "res://assets/models/scenery/ward/"
const Kit := preload("../timber/ward_kit.gd")
const Kinds := preload("kinds.gd")
const OLD := ["case_frame", "arch_frame", "pane_lit", "pane_dim", "lit_arch_a", "lit_arch_b", "dim_arch", "dark_arch", "pane"]
const HAZE := preload("res://assets/shaders/ward_far_haze.gdshader")

var from := WARD
var tables := {}
var old := {}
var glow: Material


func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("from="): from = a.trim_prefix("from=")
	var own: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "windows/regions.json"))
	for t in ["timber", "stone", "street"]:
		old[t] = JSON.parse_string(FileAccess.get_file_as_string(HERE + t + "/regions.json"))
		tables[t] = old[t].duplicate()
		tables[t].merge(own, true)
	textures()
	var by := {}
	for w in JSON.parse_string(FileAccess.get_file_as_string(HERE + "windows/plan.json")):
		if not by.has(w.mesh): by[w.mesh] = []
		by[w.mesh].append(w)
	# Every house mesh, also the ones whose windows are left out of the plan: no crooked pane stays anywhere.
	var tris := [0, 0]
	for file in DirAccess.get_files_at(from):
		if not file.ends_with(".res") or not (file.begins_with("house_") or file.begins_with("tavern_") or file == "covered_bridge.res") or file.begins_with("tavern_in_"): continue
		var got: Array = put(file, by.get(file, []))
		tris[0] += got[0]
		tris[1] += got[1]
	far()
	print("DONE triangles before ", tris[0], " after ", tris[1])
	quit()


## The new unlit panes over the old ones in both atlases, and the lamplight's own texture.
func textures() -> void:
	var over := Image.load_from_file(ProjectSettings.globalize_path(HERE + "windows/unlit.png"))
	for t in ["timber", "stone"]:
		var image: Image = (ResourceLoader.load(from + "atlas_%s.res" % t, "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D).get_image()
		image.convert(Image.FORMAT_RGBA8)
		var changed := 0
		for y in over.get_height(): for x in over.get_width():
			var c := over.get_pixel(x, y)
			if c.a == 0.0: continue
			var p := Vector2(192.5 + x, 320.5 + y)
			assert(OLD.any(func(o: String) -> bool: return old[t].has(o) and Rect2(old[t][o][0], old[t][o][1], old[t][o][2], old[t][o][3]).has_point(p)))
			image.set_pixel(192 + x, 320 + y, c)
			changed += 1
		save(ImageTexture.create_from_image(image), "atlas_%s.res" % t)
		print("atlas_%s: %d pixels, all of them old panes" % [t, changed])
	var lit := Image.load_from_file(ProjectSettings.globalize_path(HERE + "windows/lit.png"))
	lit.convert(Image.FORMAT_RGBA8)
	var m := StandardMaterial3D.new()
	m.albedo_texture = save(ImageTexture.create_from_image(lit), "atlas_windows.res")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow = save(m, "windows_glow.tres")


func save(what: Resource, name: String) -> Resource:
	ResourceSaver.save(what, WARD + name, ResourceSaver.FLAG_COMPRESS if name.ends_with(".res") else 0)
	return ResourceLoader.load(WARD + name, "", ResourceLoader.CACHE_MODE_REPLACE)


func atlas_of(m: Material) -> String:
	if m is BaseMaterial3D and m.albedo_texture != null:
		for t in old: if ("atlas_" + t) in m.albedo_texture.resource_path: return t
	return ""


func place(w: Dictionary) -> Transform3D:
	var v := func(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
	var across: Vector3 = v.call(w.across)
	var down: Vector3 = v.call(w.down)
	var n: Vector3 = v.call(w.n3)
	var foot: Vector3 = v.call(w.corner) + across / 2 + down
	if w.house == "covered_bridge" and foot.z * n.z < 0:
		n = -n
		across = -across
	return Transform3D(Basis(across.normalized(), -down.normalized(), n), foot)


func put(file: String, windows: Array) -> Array:
	var was: ArrayMesh = ResourceLoader.load(from + file, "", ResourceLoader.CACHE_MODE_IGNORE)
	if was.has_meta("windows") or "tavern_window" in file or "tavern_door" in file: return [0, 0]
	var before := 0
	var after := 0
	var frames := windows.map(func(w: Dictionary) -> Transform3D: return place(w).affine_inverse())
	var covered := {}
	var found := {}
	var surfaces := []
	var main := -1
	var loose := 0
	var touched := false
	for s in was.get_surface_count():
		var skin := was.surface_get_material(s)
		var a := was.surface_get_arrays(s)
		var t := atlas_of(skin)
		before += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		surfaces.append([a, skin, was.surface_get_name(s)])
		if t == "": continue
		var shines: bool = skin.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		if not shines and t != "street": main = s
		var size: float = skin.albedo_texture.get_width()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		var dark := {}
		for i in range(0, ix.size(), 3):
			var c := (uv[ix[i]] + uv[ix[i + 1]] + uv[ix[i + 2]]) / 3 * size
			var pane := OLD.any(func(o: String) -> bool: return old[t].has(o) and Rect2(old[t][o][0], old[t][o][1], old[t][o][2], old[t][o][3]).has_point(c))
			var beam := false
			if not pane: beam = ["beam", "beam_dark", "beam_blue", "timber_a", "timber_b"].any(func(o: String) -> bool: return old[t].has(o) and Rect2(old[t][o][0], old[t][o][1], old[t][o][2], old[t][o][3]).has_point(c))
			var gone := false
			if pane or beam:
				for j in windows.size():
					var w: Dictionary = windows[j]
					var p: Vector3 = frames[j] * v[ix[i]]
					var q: Vector3 = frames[j] * v[ix[i + 1]]
					var r: Vector3 = frames[j] * v[ix[i + 2]]
					var lo := p.min(q).min(r)
					var hi := p.max(q).max(r)
					if hi.x < -w.w / 2 - 1.2 or lo.x > w.w / 2 + 1.2 or hi.y < -0.2 or lo.y > w.h + 0.2 or lo.z > 0.3 or hi.z < -0.25: continue
					if pane:
						if lo.z > -0.03 and hi.z < 0.04 and lo.x > -w.w / 2 - 0.02 and hi.x < w.w / 2 + 0.02 and lo.y > -0.02 and hi.y < w.h + 0.02:
							gone = true
							found[j] = true
					elif w.region == "case_frame" and absf(hi.x - lo.x - w.w - 0.12) < 0.02 and lo.y > -0.03 and hi.y < 0.14 and lo.z > -0.03 and hi.z < 0.08: gone = true
					elif hi.z > 0.02 and lo.x < -w.w * 0.45 and hi.x > w.w * 0.45 and (lo.y + hi.y) / 2 > 0.2 and (lo.y + hi.y) / 2 < w.h - 0.1: covered[j] = true
			if gone:
				touched = true
				continue
			if pane:
				# What the windows leave of the old panes is the dark behind them.
				for e in 3: dark[ix[i + e]] = true
				loose += 1
			for e in 3: kept.append(ix[i + e])
		if not dark.is_empty() and t != "street":
			touched = true
			var d: Array = old[t]["dark"]
			for e in dark: uv[e] = Vector2(d[0] + 8, d[1] + 8) / size
			a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = kept
	if not touched: return [0, 0]
	var atlas := "stone" if main >= 0 and atlas_of(surfaces[main][1]) == "stone" else "timber"
	var k := Kit.new(tables[atlas])
	for j in windows.size(): window(k, windows[j], covered.has(j), atlas)
	var mesh := ArrayMesh.new()
	mesh.resource_name = was.resource_name
	mesh.set_meta("windows", windows.size())
	for j in windows.size(): if not found.has(j): push_error("no old pane at window %d of %s" % [windows[j].id, file])
	if main < 0:
		main = surfaces.size()
		var none := []
		none.resize(Mesh.ARRAY_MAX)
		none[Mesh.ARRAY_INDEX] = PackedInt32Array()
		surfaces.append([none, load(WARD + "timber_solid.tres"), "solid"])
	if k.solids > 0:
		k.solid.index()
		surfaces[main][0] = joined(surfaces[main][0], k.solid.commit_to_arrays())
	if k.glows > 0:
		k.glow.index()
		surfaces.append([k.glow.commit_to_arrays(), glow, "windows"])
	for s in surfaces:
		var count: int = (s[0][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		if count == 0: continue
		after += count
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, compact(s[0]))
		mesh.surface_set_material(mesh.get_surface_count() - 1, s[1])
		mesh.surface_set_name(mesh.get_surface_count() - 1, s[2])
	save(mesh, file)
	print("%-26s %5d to %5d triangles, %2d windows, %d left dark%s" % [file, before, after, windows.size(), loose, "" if covered.is_empty() else ", boards over %d" % covered.size()])
	return [before, after]


func joined(a: Array, b: Array) -> Array:
	if a[Mesh.ARRAY_VERTEX] == null: return b
	var from_here: int = a[Mesh.ARRAY_VERTEX].size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]:
		out[c] = a[c].duplicate()
		out[c].append_array(b[c])
	for c in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]: assert(a[c] == null)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX].duplicate()
	for i in b[Mesh.ARRAY_INDEX]: ix.append(i + from_here)
	out[Mesh.ARRAY_INDEX] = ix
	return out


## Without the points that no triangle uses any more.
func compact(a: Array) -> Array:
	var to := {}
	var order := PackedInt32Array()
	var ix := PackedInt32Array()
	for i in a[Mesh.ARRAY_INDEX]:
		if not to.has(i):
			to[i] = order.size()
			order.append(i)
		ix.append(to[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		if a[c] == null: continue
		var put_in = a[c].duplicate()
		put_in.resize(order.size())
		for i in order.size(): put_in[i] = a[c][order[i]]
		out[c] = put_in
	out[Mesh.ARRAY_INDEX] = ix
	return out


func window(k: Kit, w: Dictionary, has_boards: bool, atlas: String) -> void:
	if w.kind == "none": return
	k.rnd.seed = hash("%s %d" % [w.house, w.id])
	k.xf = place(w)
	var b := Kinds.new()
	b.k = k
	b.w = w.new_w
	b.h = w.new_h
	b.tone = "tallow" if w.kind == "slit" and w.tone == "corner" else w.tone
	b.arched = w.arched
	b.framed = not w.hole and w.kind != "church"
	b.b = clampf(w.wall_z, -0.12, 0.2)
	if w.house == "covered_bridge": b.b = -0.03
	b.wood = w.wood
	b.room = Vector2(maxf(0, w.left), maxf(0, w.right))
	if w.twin_shift != null: k.xf.origin += Vector3(w.twin_shift[0], w.twin_shift[1], w.twin_shift[2])
	var stuff: String = {"hall": "hall_ab", "stone_shade": "stone_shade_ab", "brick": "brick", "brick_light": "brick_light_ab", "plaster": "plaster_ab", "king": "king"}.get(w.wall, "stone_ab")
	b.walling = [stuff]
	b.stones = ["trim"] if atlas == "stone" else ["stone_ab"]
	if w.kind == "bricked": b.stones = ["brick"] if not w.wall.begins_with("brick") else ["stone_ab"]
	elif w.kind == "factory" and w.wall.begins_with("brick"): b.stones = ["brick"]
	b.build("gone" if has_boards else w.kind)


## The houses along the king's road show the same meshes in a thinner haze, set surface by surface.
func far() -> void:
	for c in "bdefs":
		var path := WARD + "house_%s_far.tscn" % c
		var root: Node = (ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
		for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			part.mesh = ResourceLoader.load(part.mesh.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
			for i in part.mesh.get_surface_count(): part.set_surface_override_material(i, hazed(part.mesh.surface_get_material(i)))
		var packed := PackedScene.new()
		packed.pack(root)
		ResourceSaver.save(packed, path)
		root.free()


func hazed(skin: BaseMaterial3D) -> Material:
	var name := skin.resource_path.get_file().get_basename() + "_far.tres"
	if ResourceLoader.exists(WARD + name): return load(WARD + name)
	var m := ShaderMaterial.new()
	m.shader = HAZE
	m.set_shader_parameter("atlas", skin.albedo_texture)
	m.set_shader_parameter("haze", 0.25)
	m.set_shader_parameter("reach", 23.0)
	m.set_shader_parameter("shine", 0.35)
	m.set_shader_parameter("tone", 0.6)
	return save(m, name)
