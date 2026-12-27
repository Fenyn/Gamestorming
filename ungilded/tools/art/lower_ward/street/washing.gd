extends "edges.gd"
## The parts of people's work that turn with the ground and not with the camera: the sheet on the low rope, the pump's lever, and the sick man's blanket.
## ClipPart.cs and HandFit.cs keep them and the people together.
## Godot --headless --path <project> -s <this file> [-- names]


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(here + "regions.json"))
	lit = load("res://assets/models/scenery/ward/street.tres")
	shining = load("res://assets/models/scenery/ward/street_glow.tres")
	var list := {"hang_sheet": hang_sheet, "pump_lever": pump_lever, "sick_blanket": sick_blanket}
	var only := OS.get_cmdline_user_args()
	for name in list: if only.is_empty() or name in only: save(name, list[name])
	quit()


## The wet sheet, hung from its own origin on hang_rope. Its near edge is where the laundress's hands are.
func hang_sheet() -> void:
	for face in [1, -1]:
		var rows := []
		for i in 7:
			var t := i / 6.0
			var row := []
			for k in 13:
				var u := k / 12.0
				var sag := 0.03 * sin(u * PI)
				row.append(Vector3(0.27 + u * 0.72 + 0.012 * sin(t * 5.0 + 1.0) * t, 0.012 - sag - t * (0.66 + 0.025 * sin(u * 9.0)), face * 0.005 + (0.012 + 0.034 * t) * sin(u * 17.0 + 0.8 * t)))
			rows.append(row)
		cloth(rows, "wash_sheet", Vector3(0, 0, face))
	for x in [0.36, 0.63, 0.9]: block(Vector3(x - 0.013, -0.055, -0.022), Vector3(x + 0.013, 0.05, 0.022), "timber_edge", 0.0, 0.002)


## The lever lies along +X from its pin, and hangs clear of the post.
func pump_lever() -> void:
	tube([Vector3(-0.09, 0.0, 0), Vector3(0.0, 0.02, 0), Vector3(0.17, 0.05, 0), Vector3(0.36, 0.035, 0), Vector3(0.6, 0.0, 0)], [0.03, 0.04, 0.032, 0.028, 0.024], "iron_edge", 6)
	tube([Vector3(0.45, 0.022, 0), Vector3(0.64, -0.006, 0)], 0.036, "timber_edge", 6)


## The blanket over the one who lies on sick_bench, his feet to +X. His head and shoulders are his picture's.
func sick_blanket() -> void:
	var high := [0.13, 0.17, 0.175, 0.15, 0.14, 0.17, 0.215, 0.19, 0.15, 0.17, 0.2, 0.05]
	var wide := [0.2, 0.235, 0.24, 0.23, 0.225, 0.22, 0.215, 0.2, 0.18, 0.17, 0.16, 0.15]
	var rows := []
	for i in high.size():
		var x := -0.3 + i * 0.094
		var row := []
		for k in 9:
			var a := PI * k / 8.0
			var fold := 0.012 * sin(k * 2.3 + i * 1.7)
			var side: float = -cos(a)
			row.append(Vector3(x + 0.02 * sin(k * 1.9), 0.2 + high[i] * pow(sin(a), 0.75) + (fold if k > 0 and k < 8 else 0.0), side * wide[i] * (1.1 if k in [0, 8] else 1.0) + 0.03 * sin(i * 0.9)))
		rows.append(row)
	cloth(rows, "blanket")
	# The turned-back edge at his chest, and the end over his feet.
	var lip_row := []
	for p in rows[0]: lip_row.append(p + Vector3(0.075, 0.016, 0))
	cloth([rows[0], lip_row], "tick")
	for k in 8: lay([rows[-1][k], rows[-1][k + 1], Vector3(rows[-1][4].x, 0.2, rows[-1][4].z)], Vector3.RIGHT, "blanket", Vector3.UP)
