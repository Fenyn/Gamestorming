extends "gutter.gd"
## Trade signs without words. Each board faces south-east, at 45 degrees to its wall, because the default view looks north-west.

## Whether the sign's wall faces east, and the colour of its board.
const SIGNS := {"barrel": [true, "pale"], "shirt": [true, "dark"], "loaf": [true, "dark"], "seal": [true, "dark"], "sack": [false, "dark"], "hide": [false, "dark"]}
const POSTS := {"bottle": "pale", "candle": "dark", "bed": "dark"}


func works(list: Dictionary) -> void:
	super(list)
	for k in SIGNS: list["sign_" + k] = sign_board.bind(k)
	for k in POSTS: list["post_" + k] = sign_post.bind(k)


## A board of old planks in a heavy frame, its middle at the origin, facing z. The picture is cut out and stands off the board on both sides.
func hanging(kind: String, shade: String) -> void:
	block(Vector3(-0.35, -0.35, -0.02), Vector3(0.35, 0.35, 0.02), "timber_b", 0.0, 0.0, "", true)
	for side in [-1, 1]:
		picture(Vector3(-0.36 * side, 0.36, 0.022 * side), Vector3(0.72 * side, 0, 0), Vector3(0, -0.72, 0), "board_" + shade)
		picture(Vector3(-0.35 * side, 0.345, 0.05 * side), Vector3(0.7 * side, 0, 0), Vector3(0, -0.7, 0), "icon_" + kind)
	for x in [-0.36, 0.36]: beam(Vector3(x, -0.38, 0), Vector3(x + rnd.randf_range(-0.01, 0.01), 0.38, 0), 0.06, 0.09, "timber_edge" if x > 0 else "timber_a", Vector3.BACK, 0.0)
	for y in [-0.36, 0.36]: beam(Vector3(-0.41, y, 0), Vector3(0.41, y + rnd.randf_range(-0.012, 0.012), 0), 0.1, 0.06, "timber_a", Vector3.UP, 0.0)
	for x in [-0.36, 0.36]:
		for y in [-0.36, 0.36]: block(Vector3(x - 0.05, y - 0.05, -0.058), Vector3(x + 0.05, y + 0.05, 0.058), "iron", 0.0, 0.004, "", true)


func sign_board(kind: String) -> void:
	var east: bool = SIGNS[kind][0]
	var way := 1.0 if east else -1.0
	block(Vector3(-0.09, -0.28, -0.02), Vector3(0.09, 0.3, 0.05), "iron", 0.012, 0.003, "", true)
	for y in [-0.2, 0.22]: bolt(Vector3(0, y, 0.055), Vector3.BACK, 0.03)
	at(Vector3(0, 0, 0.03), func() -> void:
		tube([Vector3(0, 0.16, 0), Vector3(0.5 * way, 0.19, 0), Vector3(1.24 * way, 0.17, 0)], 0.032, "iron_edge", 5)
		tube([Vector3(0, -0.2, 0), Vector3(0.18 * way, -0.12, 0), Vector3(0.36 * way, 0.17, 0)], 0.022, "iron_edge", 4)
		at(Vector3(1.26 * way, 0.17, 0), block.bind(Vector3(-0.04, -0.04, -0.04), Vector3(0.04, 0.05, 0.04), "iron", 0.0, 0.004, "", true))
		for x in [0.6, 1.1]: tube([Vector3(x * way, 0.17, 0), Vector3((x + 0.02) * way, 0.03, 0)], 0.016, "iron_edge", 4)
		at(Vector3(0.85 * way, -0.36, 0), hanging.bind(kind, SIGNS[kind][1]), Vector3(0, 0, 0.02)), Vector3(0, -PI / 4 * way, 0))


## The post keeps its place, and its arm reaches out to the north-east.
func sign_post(kind: String) -> void:
	at(Vector3(-0.42, 0, 0), func() -> void:
		beam(Vector3(0, -0.05, 0), Vector3(0.015, 2.36, 0), 0.14, 0.14, "timber_b", Vector3.BACK)
		for q in [Vector3(-0.1, 0, 0.1), Vector3(0.12, 0, 0.06), Vector3(0.02, 0, -0.13)]: at(q, block.bind(Vector3(-0.1, -0.03, -0.07), Vector3(0.1, 0.1, 0.07), "stone_b", 0.02, 0.02), Vector3(0.1, q.x * 9, 0))
		at(Vector3(0.01, 2.0, 0), band.bind(0.0, 0.08))
		beam(Vector3(-0.12, 2.22, 0), Vector3(0.98, 2.24, 0), 0.09, 0.1, "timber_a")
		beam(Vector3(0.02, 1.86, 0), Vector3(0.0, 2.2, 0), 0.05, 0.05, "timber_b", Vector3.BACK)
		for x in [0.3, 0.74]: tube([Vector3(x, 2.19, 0), Vector3(x, 2.1, 0)], 0.016, "iron_edge", 4)
		at(Vector3(0.52, 1.74, 0), hanging.bind(kind, POSTS[kind]), Vector3(0, 0, -0.02)), Vector3(0, PI / 4, 0))
