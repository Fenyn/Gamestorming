extends "res://tools/art/lower_ward/stone/trade_doors.gd"
## House D, the old stone warehouse: 6 x 5 m, eaves at 12.5 m, ridge at 16 m. Its origin is the north-west corner.
## The default camera sees the south and east sides, so the hoist, the loading doors and the old stonework are there too.

const W := 6.0
const D := 5.0
const F := 2.5
const EAVES := 12.5
const RISE := 3.5
## How far the timber floor stands out.
const J := 0.25
const DOOR_X := 4.42
const PIPE_X := 0.4
## The goods door on the south side: middle, width, height and the height of its arch.
const GOODS := [1.45, 1.7, 2.05, 0.3]
const SILL := 0.13
## The older wall runs in behind the corner buttress.
const OLD_X := 3.46


func south(body: Callable, y := 0.0) -> void: at_wall(Vector3(0, y, D), "s", body)
func east(body: Callable, y := 0.0) -> void: at_wall(Vector3(W, y, D), "e", body)
func west(body: Callable, y := 0.0) -> void: at_wall(Vector3(0, y, 0), "w", body)
func north(body: Callable, y := 0.0) -> void: at_wall(Vector3(W, y, 0), "n", body)


## Buttresses at both ends of a wall w wide, and more between them. turns: the ends that wrap a corner, l and r.
func piers(w: float, high: float, out: float, cap: bool, turns: String, between := []) -> void:
	buttress(0.0, 0.54, 0, high, out, cap, "l" if "l" in turns else "")
	buttress(w - 0.54, w, 0, high, out, cap, "r" if "r" in turns else "")
	for x in between: buttress(x, x + 0.54, 0, high, out, cap)


## From the street up to the first floor; cut in two at 0.45 m.
func ground() -> void:
	south(func() -> void:
		var list := [way_hole(GOODS[0], GOODS[1], GOODS[2]), old_hole(OLD_X)]
		stone_wall(W, 0, F, HALL, HALL_FOOT, list)
		piers(W, F, 0.29, false, "lr", [2.76])
		old_stonework(OLD_X)
		goods_door()
		odd_stones(W, 1.5, F, 3, list)
		soot(3.7, F - 0.2, 0.9, 0.75)
		soot(4.9, F - 0.2, 0.7, 0.6)
		k.pipe([Vector3(PIPE_X, 0.02, 0.41), Vector3(PIPE_X, F, 0.41)], 0.11)
		course(W, F))
	east(func() -> void:
		var list := [hole(1.55, 0.85, 0.62, 1.15, "lit", true), hole(3.5, 1.1, 0.42, 0.6, "dark")]
		stone_wall(D, 0, F, HALL, HALL_FOOT, list)
		piers(D, F, 0.29, false, "l")
		odd_stones(D, 0.4, F, 5, list)
		soot(1.55, 0.75, 0.7, 0.6)
		soot(3.0, F - 0.2, 1.1, 1.3)
		k.pipe([Vector3(2.55, 0.35, -0.1), Vector3(2.55, 0.35, 0.16), Vector3(2.55, F, 0.16)], 0.1, "copper")
		course(D, F))
	west(func() -> void:
		var list := [hole(1.26, 0.85, 0.52, 1.15, "lit", true), hole(2.5, 0.0, 1.4, 2.05, "door", true), hole(3.86, 0.85, 0.56, 1.2, "lit", true)]
		stone_wall(D, 0, F, HALL, HALL_FOOT, list)
		piers(D, F, 0.29, false, "r")
		k.block(Vector3(1.7, 0, -0.17), Vector3(3.3, 0.1, 0.28), TRIM, "eswu")
		soot(1.26, 0.75, 0.6, 0.6)
		k.beam(Vector3(3.4, 2.02, 0), Vector3(3.4, 2.02, 0.26), 0.05, 0.05, "iron")
		k.lantern(Vector3(3.4, 1.98, 0.2))
		k.pipe([Vector3(0.75, 0.02, 0.14), Vector3(0.75, F, 0.14)], 0.09, "copper")
		course(D, F))
	north(func() -> void:
		stone_wall(W, 0, F, SHADE, [], [hole(5.0, 1.0, 0.5, 0.8, "dark")])
		course(W, F))


## Goods go in at street level. The arch is the old hall's; the brick in its right side and the planks are later.
func goods_door() -> void:
	var x: float = GOODS[0]
	var line := low_arch(GOODS[1], GOODS[2], GOODS[3])
	var a: float = x - GOODS[1] / 2
	var b: float = x + GOODS[1] / 2
	way(x, line, HALL, KING)
	wedges(x, line, 9, 0.24, 0.07, KING)
	room(0.35, W - 2.9, 1.7, 2.3, SILL, SHADE, ["trim_dark"])
	jamb(b, 1, [[0.44, 0.44, 0.08], [0.3, 0.4, 0.08]])
	# Where carts have broken the stones away, brick fills the gap.
	for i in 5: k.block(Vector3(b, 0.84 + i * 0.125, 0), Vector3(b + [0.3, 0.38, 0.27, 0.36, 0.31][i], 0.955 + i * 0.125, [0.05, 0.065, 0.04, 0.06, 0.05][i]), BRICKS_LATER, "eswud")
	jamb_top(b)
	leaf(x, line, -1, 0.0, SILL, -0.13, [0.55, 1.45])
	leaf(x, line, 1, 82.0, SILL, -0.13, [0.55, 1.45])
	# Sacks in layers of 0.31 m. The lowest layer ends at the house's cut.
	for s in [[0.95, 0, -0.95, 0.0], [1.72, 0, -0.62, 0.12], [1.3, 0, -1.4, 0.1], [2.0, 0, -1.35, -0.05], [1.0, 1, -1.0, -0.07], [1.66, 1, -1.05, 0.05], [1.3, 1, -1.45, 0.0], [1.3, 2, -1.35, 0.1]]:
		lying_sack(Vector3(s[0], SILL + 0.158 + s[1] * 0.3, s[2]), s[3])
	# The ramp: three slabs, the middle one worn hollow by feet and wheels.
	for s in [[a - 0.06, x - 0.3, 0.0, 0.46], [x - 0.29, x + 0.32, 0.025, 0.5], [x + 0.33, b + 0.06, 0.005, 0.44]]:
		var y: float = SILL - s[2]
		k.patch(Vector3(s[0], y, -REVEAL), Vector3(s[1], y, -REVEAL), Vector3(s[1], y, 0.05), Vector3(s[0], y, 0.05), UP, KING)
		k.patch(Vector3(s[0], y, 0.05), Vector3(s[1], y, 0.05), Vector3(s[1], 0.02, s[3]), Vector3(s[0], 0.02, s[3]), Vector3(0, 1, 0.3), KING)
		for e in [[s[0], Vector3.LEFT], [s[1], RIGHT]]: k.fan([Vector3(e[0], y, 0.05), Vector3(e[0], 0.0, s[3]), Vector3(e[0], 0.0, 0.05)], [Vector2(0, 0), Vector2(20, 20), Vector2(0, 20)], e[1], "king")
	guard_stone(Vector3(a - 0.02, 0, 0.36), 0.56)
	guard_stone(Vector3(b + 0.2, 0, 0.24), 0.5)


const BRICKS_LATER := ["brick_ab"]


func jamb_top(b: float) -> void: k.block(Vector3(b, 1.465, 0), Vector3(b + 0.4, 1.75, 0.08), KING, "eswud")


func floor_1() -> void:
	south(func() -> void:
		var list := [hole(1.0, 0.85, 0.62, 1.05, "boarded"), hole(2.28, 0.7, 0.56, 1.15, "lit", true), hole(DOOR_X, 0.32, 1.1, 1.7, "none")]
		stone_wall(W, 0, F, HALL, [], list)
		loading_door(DOOR_X, 0.32, 1.1, 1.7)
		piers(W, F, 0.25, false, "lr", [2.76])
		odd_stones(W, 0.2, F, 5, list)
		soot(1.0, 0.75, 0.7, 0.8)
		soot(2.28, 0.62, 0.6, 0.6)
		soot(3.6, F - 0.2, 0.7, 1.2)
		k.pipe([Vector3(PIPE_X, 0, 0.41), Vector3(PIPE_X, F, 0.41)], 0.11)
		course(W, F), F)
	east(func() -> void:
		var list := [hole(1.2, 0.8, 0.5, 0.95, "dark"), hole(3.7, 0.72, 0.72, 1.15, "lit")]
		stone_wall(D, 0, F, HALL, [], list)
		piers(D, F, 0.25, false, "l")
		odd_stones(D, 0.2, F, 6, list)
		soot(1.2, 0.7, 0.6, 0.7)
		soot(3.7, 0.6, 0.8, 0.6)
		k.pipe([Vector3(2.55, 0, 0.16), Vector3(2.55, F, 0.16)], 0.1, "copper")
		course(D, F), F)
	west(func() -> void:
		var list := [hole(1.26, 0.7, 0.5, 1.0, "dim", true), hole(2.42, 0.2, 1.05, 1.65, "none"), hole(3.9, 0.75, 0.56, 1.05, "lit", true)]
		stone_wall(D, 0, F, HALL, [], list)
		loading_door(2.42, 0.2, 1.05, 1.65, false)
		piers(D, F, 0.25, false, "r")
		# The arms under the wheels, and the lamp that shines up at them.
		for x in [3.1, 4.75]: k.beam(Vector3(x, 1.85, 0.0), Vector3(x, 2.62, 0.62), 0.13, 0.13, "beam", UP, "sod")
		k.beam(Vector3(3.42, 2.3, 0), Vector3(3.42, 2.3, 0.72), 0.05, 0.05, "iron")
		k.lantern(Vector3(3.42, 2.28, 0.62))
		k.pipe([Vector3(0.75, 0, 0.14), Vector3(0.75, F, 0.14)], 0.09, "copper")
		course(D, F), F)
	north(func() -> void:
		stone_wall(W, 0, F, SHADE, [], [hole(5.1, 0.8, 0.6, 0.9, "dark")])
		course(W, F), F)


func floor_2() -> void:
	south(func() -> void:
		var list := [hole(1.0, 0.75, 0.7, 1.15, "lit"), hole(2.3, 0.85, 0.44, 0.8, "dark"), hole(DOOR_X, 0.2, 1.1, 1.65, "none")]
		stone_wall(W, 0, F, HALL, [], list)
		loading_door(DOOR_X, 0.2, 1.1, 1.65, false)
		piers(W, 1.5, 0.21, true, "lr", [2.76])
		odd_stones(W, 0.2, F, 6, list)
		soot(1.0, 0.65, 0.8, 0.8)
		# The pipe goes back to the wall over the buttress's cap.
		k.pipe([Vector3(PIPE_X, 0, 0.41), Vector3(PIPE_X, 1.45, 0.41), Vector3(PIPE_X, 1.8, 0.23), Vector3(PIPE_X, F, 0.23)], 0.11)
		course(W, F), F * 2)
	east(func() -> void:
		var list := [hole(1.35, 0.8, 0.62, 1.0, "boarded"), hole(3.6, 0.9, 0.46, 0.8, "dark")]
		stone_wall(D, 0, F, HALL, [], list)
		piers(D, 1.5, 0.21, true, "l")
		odd_stones(D, 0.2, F, 6, list)
		soot(3.6, 0.8, 0.6, 0.8)
		k.pipe([Vector3(2.55, 0, 0.16), Vector3(2.55, F, 0.16)], 0.1, "copper")
		course(D, F), F * 2)
	west(func() -> void:
		var list := [hole(1.95, 0.2, 1.05, 1.6, "none")]
		stone_wall(D, 0, F, HALL, [], list)
		loading_door(1.95, 0.2, 1.05, 1.6, false)
		piers(D, 1.5, 0.21, true, "r")
		# Two riveted wheels on one shaft, over the heads of the street.
		k.beam(Vector3(2.95, 0.12, 0.62), Vector3(4.9, 0.12, 0.62), 0.24, 0.2, "beam")
		for x in [3.1, 4.75]: k.beam(Vector3(x, 0.1, 0), Vector3(x, 0.1, 0.66), 0.16, 0.18, "beam")
		wheel(Vector3(3.92, 1.28, 0.3), 0.72, 0.12, 5, "iron", "iron")
		wheel(Vector3(3.92, 1.28, 0.62), 1.0, 0.16, 6)
		k.pipe([Vector3(0.75, 0, 0.14), Vector3(0.75, F, 0.14)], 0.09, "copper")
		course(D, F), F * 2)
	north(func() -> void:
		stone_wall(W, 0, F, SHADE, [])
		course(W, F), F * 2)


func floor_3() -> void:
	south(func() -> void:
		var list := [hole(0.95, 0.8, 0.55, 0.95, "dark"), hole(2.7, 0.75, 0.74, 1.1, "dim"), hole(5.15, 0.85, 0.5, 0.9, "dark")]
		stone_wall(W, 0, F, HALL, [], list)
		corner(0, 1, 0, F - 0.2)
		corner(W, -1, 0, F - 0.2)
		odd_stones(W, 0.2, F - 0.3, 5, list)
		# The hoist over both loading doors.
		hoist(DOOR_X, 0.62, 1.25, 3.05)
		soot(2.7, 0.65, 0.8, 0.6)
		k.pipe([Vector3(PIPE_X, 0, 0.23), Vector3(PIPE_X, F + 0.1, 0.23)], 0.11)
		k.pipe([Vector3(PIPE_X + 0.05, 0.3, 0.17), Vector3(W + 0.17, 0.3, 0.17), Vector3(W + 0.17, 0.3, -0.35)], 0.09, "copper"), F * 3)
	east(func() -> void:
		var list := [hole(1.3, 0.8, 0.5, 0.95, "dim"), hole(3.75, 0.75, 0.6, 1.05, "dark")]
		stone_wall(D, 0, F, HALL, [], list)
		corner(0, 1, 0, F - 0.2)
		corner(D, -1, 0, F - 0.2)
		odd_stones(D, 0.2, F - 0.3, 5, list)
		k.pipe([Vector3(2.55, 0, 0.16), Vector3(2.55, 0.3, 0.16), Vector3(0.0, 0.3, 0.17)], 0.1, "copper"), F * 3)
	west(func() -> void:
		var list := [hole(1.95, 0.2, 1.05, 1.6, "none"), hole(3.9, 0.8, 0.6, 1.0, "lit")]
		stone_wall(D, 0, F, HALL, [], list)
		loading_door(1.95, 0.2, 1.05, 1.6, false)
		corner(0, 1, 0, F - 0.2)
		corner(D, -1, 0, F - 0.2)
		odd_stones(D, 0.2, F - 0.3, 4, list)
		k.pipe([Vector3(0.75, 0, 0.14), Vector3(0.75, F, 0.14)], 0.09, "copper"), F * 3)
	north(func() -> void: stone_wall(W, 0, F, SHADE, []), F * 3)


## The timber floor stands out on brackets on three sides.
func floor_4() -> void:
	var y := F * 4
	at_wall(Vector3(-J, y, D + J), "s", func() -> void:
		framed(W + 2 * J, F, PLASTER, "XD/WLX")
		jetty(W + 2 * J, J, 5, 0.28, 0.95))
	at_wall(Vector3(W + J, y, D + J), "e", func() -> void:
		framed(D + J, F, PLASTER, "XW\\L")
		jetty(D + J, J, 4, 0.28, 0.95))
	at_wall(Vector3(-J, y, 0), "w", func() -> void:
		framed(D + J, F, PLASTER, "KW/WX")
		jetty(D + J, J, 4, 0.28, 0.95))
	at_wall(Vector3(W + J, y, 0), "n", func() -> void: k.sheet(W + 2 * J, 0, F, PLASTER))


func roof() -> void:
	var long := W + 2 * J
	var deep := D + J
	under(Transform3D(Basis.IDENTITY, Vector3(-J, EAVES, 0)), func() -> void:
		steep_roof(long - 0.6, deep, RISE, SLATE, -0.3, 0.12)
		under(Transform3D(Basis.IDENTITY, Vector3.ZERO), func() -> void: dormers(0.7, long - 1.6, deep, RISE, [2], SLATE, 1))
		chimney(Vector3(4.7, 1.9, 1.5), 2.9, 0.8))
	at_wall(Vector3(-J, EAVES, 0), "w", func() -> void:
		stepped_gable(deep, RISE, HALL)
		arched(deep / 2, 0.55, 0.62, 1.1, "lit_arch_a")
		hoist(deep / 2, 2.35, 1.4, 5.0))
	at_wall(Vector3(W + J, EAVES, deep), "e", func() -> void:
		stepped_gable(deep, RISE, HALL)
		casement(Vector2(deep / 2 - 0.7, 0.5), 0.6, 0.9, 0)
		casement(Vector2(deep / 2 + 0.7, 0.5), 0.6, 0.9, 2)
		casement(Vector2(deep / 2, 1.95), 0.46, 0.65, 0))

