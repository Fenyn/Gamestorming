extends "overhead.gd"
## Builds the ward's street kit: one .res for each prop, two surfaces (solid, glow), and lamps_street.json.
##   python draw_atlas.py, then Godot --headless --path <project> -s <this file>
## A prop's origin is the middle of its foot and its front faces +Z. A wall piece's origin is its fixing point on the wall, z 0.


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	regions = JSON.parse_string(FileAccess.get_file_as_string(here + "regions.json"))
	materials()
	var list := {
		"pump": pump, "stall_a": stall_a, "stall_b": stall_b, "sick_bench": sick_bench, "bucket": bucket, "wash_trough": wash_trough,
		"barrel_a": barrel.bind("shut"), "barrel_b": barrel.bind("open"), "barrel_c": barrel.bind("lying"),
		"kerb_a": kerb.bind(2), "kerb_b": kerb.bind(3), "kerb_corner": kerb_corner,
		"street_lamp": street_lamp, "wall_lantern": wall_lantern, "hand_lantern": hand_lantern,
	}
	for k in [["thick", SIZE.pipe_thick / 2, "pipe_iron"], ["thin", SIZE.pipe_thin / 2, "pipe_copper"]]:
		list["pipe_%s_straight" % k[0]] = pipe_straight.bind(k[1], k[2])
		list["pipe_%s_elbow" % k[0]] = pipe_elbow.bind(k[1], k[2])
		list["pipe_%s_valve" % k[0]] = pipe_valve.bind(k[1], k[2])
		list["pipe_%s_vent" % k[0]] = pipe_vent.bind(k[1], k[2])
	list["drain_mouth"] = drain_mouth
	list["plank_bridge"] = plank_bridge
	list["covered_bridge"] = covered_bridge
	list["hoist"] = hoist
	for l in SIZE.lines:
		for i in 3: list["washing_line_%d%s" % [l, "abc"[i]]] = washing_line.bind(l, i)
	for l in SIZE.cables: list["cable_%d" % l] = cable.bind(l)
	extra(list)
	for name in list: save(name, list[name])
	FileAccess.open(out + "lamps_street.json", FileAccess.WRITE).store_string(JSON.stringify(lamps, "\t"))
	quit()

## The further parts of the kit add their props here.
func extra(_list: Dictionary) -> void:
	pass
