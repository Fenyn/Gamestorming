extends "workshops.gd"
## The timber houses apart from the tavern. One table says how each is put together from the same ground floors, upper floors and roofs.

const FLOOR := 2.5
## size, storeys, height of the eaves and of the ridge; axis: the way the ridge runs; open: metres each street side has come out by at the top;
## plain: sides that only show over a neighbour or from behind; from: the first floor that shows there; walls: tiles for the upper floors in turn;
## kinds: the pattern for each upper floor; door: [side, metres from the wall's left end]; lean: how far it leans for each metre up.
## loft: [side, kind, from, to] is an open drying loft on floors 2 and 3; pent: [side, from, width] a lean-to roof over the street;
## flue: [side, middle] a chimney up the outside; keep: [side, from, to] a stretch of the first floor with no windows, because something stands before it.
const HOUSES := {
	"C": {"size": [4.0, 7.0], "storeys": 5, "eaves": 12.5, "ridge": 15.5, "axis": "z", "open": {"e": 0.7}, "plain": "s", "from": 4, "ground": "shop", "wood": "beam_blue",
		"walls": [PLASTER], "kinds": [4, 1, 0, 4], "tiles": SLATE, "lean": [0.0, 0.035], "bay": ["e", 3.4, 1.9, 2, 3], "cross": [1.5, 4.0], "dormers": []},
	"G": {"size": [5.0, 8.0], "storeys": 4, "eaves": 10.0, "ridge": 13.5, "axis": "z", "open": {"e": 0.6, "s": 0.6}, "plain": "", "from": 1, "ground": "home", "wood": "beam_dark",
		"walls": [BOARDS, PLASTER, CLAP], "kinds": [7, 6, 2], "tiles": SHINGLE, "lean": [0.02, -0.04], "closet": ["e", 1.2, 2], "hoist": true, "dormers": [2], "mend": 2, "chimney": [3.6, 4.25, 3.4, 0.8, 2],
		# What stands inside the door in w5_neighbour, in the same places: HOME in tools/art/lower_ward/rooms/make_scenes.py, 4 m further south.
		"inside": [["crate_c", Vector3(1.46, 0.02, 7.72), 0.035], ["rag_heap", Vector3(1.46, 0.02, 7.72), 0.035], ["crate_b", Vector3(0.76, 0.02, 7.72), -0.087], ["sewing_box", Vector3(0.76, 0.34, 7.72), -0.175],
			["rug", Vector3(1.2, 0.02, 6.34), 0.052], ["clothes_cord", Vector3(0.15, 1.9, 6.6), 0.0]]},
	"J": {"size": [7.0, 8.0], "storeys": 1, "eaves": 3.0, "ridge": 5.0, "axis": "z", "open": {"s": 0.0}, "plain": "", "from": 1, "ground": "forge", "wood": "beam",
		"walls": [CLAP], "kinds": [], "tiles": SHINGLE, "lean": [0.0, 0.0], "dormers": [], "mend": 4, "chimney": [4.4, 5.0, 2.5, 1.2]},
	"B": {"size": [6.0, 7.0], "storeys": 4, "eaves": 10.0, "ridge": 14.5, "axis": "z", "open": {}, "plain": "w", "from": 1, "ground": "back", "wood": "beam_dark",
		"walls": [CLAP, PLASTER], "kinds": [], "tiles": SLATE, "lean": [0.02, 0.0], "dormers": [3], "chimney": [2.4, 2.2, 5.6, 1.3, 3]},
	"K": {"size": [5.0, 7.0], "storeys": 5, "eaves": 12.5, "ridge": 16.0, "axis": "z", "open": {"e": 0.6}, "plain": "s", "from": 4, "ground": "cooper", "wood": "beam",
		"walls": [CLAP, PLASTER], "kinds": [0, 7, 5, 1], "tiles": CLAY, "lean": [0.02, 0.04], "pent": ["e", 2.55, 4.1], "bay": ["e", 2.4, 2.0, 2, 3], "dormers": [2, 1], "chimney": [1.6, 5.4, 4.4, 0.7, 1]},
	"L": {"size": [4.0, 2.0], "storeys": 4, "eaves": 10.0, "ridge": 13.0, "axis": "x", "open": {"e": 0.6, "w": 0.4}, "plain": "", "from": 1, "ground": "stone", "wood": "beam_dark", "door": ["e", 1.0],
		"walls": [BOARDS, PLASTER], "kinds": [1, 5, 2], "tiles": TIN, "lean": [0.0, 0.045], "hoist": true, "dormers": [], "chimney": [1.0, 0.8, 2.6, 0.55, 1]},
	"M": {"size": [5.0, 8.0], "storeys": 5, "eaves": 12.5, "ridge": 16.0, "axis": "z", "open": {"s": 0.7, "e": 0.2}, "plain": "", "from": 1, "ground": "chapel", "wood": "beam_dark",
		"walls": [CLAP, BRICK, PLASTER, CLAP, BOARDS, BOARDS], "kinds": [4, 0, 2, 3], "keep": ["s", 0.0, 2.7], "tiles": SHINGLE, "lean": [-0.03, 0.0], "tower": 1.05, "dormers": [2], "chimney": [1.6, 2.4, 3.6, 0.9, 2]},
	"N": {"size": [8.0, 9.0], "storeys": 5, "eaves": 12.5, "ridge": 18.5, "axis": "z", "open": {"w": 0.4, "s": 0.6}, "plain": "e", "from": 3, "ground": "stone", "wood": "beam_dark", "door": ["w", 6.5],
		"walls": [BRICK, PLASTER], "kinds": [0, 3, 4, 7], "tiles": SLATE, "lean": [0.02, 0.0], "bay": ["s", 2.6, 2.1, 2, 3], "hoist": true, "dormers": [3, 2], "chimney": [5.4, 3.0, 7.0, 1.5], "shed": [4.6, 2.2, 0]},
	"O": {"size": [7.0, 7.0], "storeys": 6, "eaves": 15.0, "ridge": 20.0, "axis": "x", "open": {"w": 0.7}, "plain": "s", "from": 4, "ground": "stone", "wood": "beam_blue", "door": ["w", 6.0],
		"walls": [PLASTER, SLATE, CLAP], "kinds": [0, 5, 4, 1, 2], "tiles": SHINGLE, "lean": [0.0, 0.03], "bay": ["w", 3.2, 2.2, 2, 4], "dormers": [2, 1], "corner": true, "chimney": [5.0, 2.6, 5.6, 0.75, 1]},
	"Q": {"size": [6.0, 6.0], "storeys": 4, "eaves": 10.0, "ridge": 14.5, "axis": "x", "open": {"n": 0.6, "w": 0.35, "s": 0.6}, "plain": "e", "from": 1, "ground": "stone", "wood": "beam", "door": ["n", 3.8],
		"walls": [PLASTER, BRICK, CLAP], "kinds": [1, 4, 6], "tiles": CLAY, "lean": [0.03, 0.0], "loft": ["s", "hides", 0.3, 5.7], "dormers": [3, 1], "mend": 2, "chimney": [4.6, 2.0, 4.6, 1.1, 2]},
	"S": {"size": [4.0, 3.0], "storeys": 3, "eaves": 7.5, "ridge": 10.5, "axis": "x", "open": {"n": 0.5, "w": 0.35, "s": 0.5}, "plain": "e", "from": 1, "ground": "boards", "wood": "beam_dark", "door": ["n", 1.2],
		"walls": [BOARDS, PLASTER], "kinds": [7, 3], "tiles": TIN, "lean": [-0.045, 0.0], "closet": ["s", 1.2, 2], "dormers": [1], "chimney": [0.9, 0.9, 2.2, 0.5, 1]},
	"T": {"size": [7.0, 4.0], "storeys": 4, "eaves": 10.0, "ridge": 13.0, "axis": "x", "open": {"n": 0.6, "e": 0.7}, "plain": "s", "from": 1, "ground": "wash", "wood": "beam", "door": ["n", 2.0],
		"walls": [BOARDS, PLASTER], "kinds": [2, 4, 0], "tiles": SHINGLE, "lean": [0.03, 0.0], "loft": ["e", "sheets", 0.3, 3.7], "hoist": true, "dormers": [3], "chimney": [1.2, 1.6, 3.4, 0.8, 2]},
	"U": {"size": [5.0, 6.0], "storeys": 5, "eaves": 12.5, "ridge": 16.0, "axis": "z", "open": {"n": 0.7, "e": 0.35}, "plain": "s", "from": 1, "ground": "oven", "wood": "beam_blue", "door": ["n", 1.6],
		"walls": [SLATE, PLASTER], "kinds": [4, 2, 1, 0], "tiles": SLATE, "lean": [-0.025, 0.02], "flue": ["e", 4.5], "dormers": [2], "cross": [1.4, 3.2], "chimney": [1.4, 1.4, 4.6, 0.65, 1]},
	"V": {"size": [3.0, 4.0], "storeys": 3, "eaves": 7.5, "ridge": 10.5, "axis": "z", "open": {"n": 0.5, "w": 0.6}, "plain": "s", "from": 1, "ground": "boards", "wood": "beam_dark", "door": ["w", 1.4],
		"walls": [BOARDS, TIN], "kinds": [3, 7], "tiles": SLATE, "lean": [-0.05, 0.0], "dormers": [1], "mend": 1, "chimney": [2.2, 3.0, 2.0, 0.6, 1]},
	"Y": {"size": [2.0, 8.0], "storeys": 4, "eaves": 10.0, "ridge": 13.0, "axis": "z", "open": {"n": 0.5, "e": 0.4}, "plain": "s", "from": 1, "ground": "stone", "wood": "beam", "door": ["e", 5.6],
		"walls": [BRICK, PLASTER, CLAP], "kinds": [6, 1, 3], "tiles": CLAY, "lean": [0.02, 0.0], "closet": ["e", 2.2, 2], "dormers": [3], "chimney": [0.8, 5.6, 3.2, 0.7, 2]},
	"Z": {"size": [9.0, 6.0], "storeys": 4, "eaves": 10.0, "ridge": 14.5, "axis": "x", "open": {"n": 0.7, "e": 0.6}, "plain": "s", "from": 1, "ground": "stone", "wood": "beam_dark", "door": ["n", 5.5],
		"walls": [CLAP, PLASTER, BRICK], "kinds": [0, 5, 7], "tiles": SLATE, "lean": [0.02, 0.0], "hoist": true, "dormers": [4, 2], "mend": 3, "chimney": [3.0, 2.4, 5.0, 1.2], "shed": [5.6, 2.4, 2]},
}
## The eight upper floors: letters as in framed, repeated to fill the wall.
const KINDS := ["XWX/", "KDO.", "W/\\W", "=WX.", "OWOX", "/D\\X", "BWBX", "W.=K"]

var id := ""
var row := {}
var storeys := 1
var eaves := 2.5
var size := Vector2.ONE


func take(letter: String) -> void:
	id = letter
	row = HOUSES[id]
	storeys = row.storeys
	eaves = row.eaves
	size = Vector2(row.size[0], row.size[1])
	wood = row.wood


## How far the side stands out on a floor. The first step is the biggest.
func out(side: String, floor: int) -> float:
	if not row.open.has(side) or floor == 0: return 0.0
	return row.open[side] * lerpf(0.4, 1.0, float(floor - 1) / maxi(1, storeys - 2))


## Runs body for a side's wall in its own frame, at the height of a floor. body takes the width.
func side_wall(side: String, floor: int, body: Callable) -> void:
	var x0 := -out("w", floor)
	var x1 := size.x + out("e", floor)
	var z0 := -out("n", floor)
	var z1 := size.y + out("s", floor)
	var y := floor * FLOOR if storeys > 1 else eaves * floor
	var foot := Vector3({"e": x1, "s": x0, "w": x0, "n": x1}[side], y, {"e": z1, "s": z1, "w": z0, "n": z0}[side])
	at_wall(foot, side, body.bind(x1 - x0 if side in "sn" else z1 - z0))


## Above the ground floor the house leans.
func leaning(body: Callable) -> void:
	var t := Vector3(row.lean[0], 1, row.lean[1])
	under(Transform3D(Basis(RIGHT, t, OUT), -Vector3(t.x, 0, t.z) * FLOOR if storeys > 1 else Vector3.ZERO), body)


func fill(floor: int) -> Array:
	return row.walls[floor % row.walls.size()]


# ---------------------------------------------------------------- ground floors

func ground() -> void:
	var h := FLOOR if storeys > 1 else eaves
	var stone: bool = row.ground not in ["home", "forge", "boards"]
	var chapel: bool = row.ground == "chapel"
	var tiles := KING if chapel else STONE if stone else CLAP
	var foot := KING if chapel else STONE_FOOT if stone else BOARDS_FOOT
	for side in ["e", "s", "w", "n"]:
		side_wall(side, 0, func(w: float) -> void:
			var own: bool = has_method(row.ground + "_" + side)
			if own: call(row.ground + "_" + side, w, h)
			else: k.sheet(w, 0, h, tiles, foot)
			if row.has("corner") and side == "s": corner_foot(h)
			if not row.open.has(side): return
			if chapel or row.ground + "_" + side == "wash_e" or row.ground + "_" + side == "cooper_e": return
			if stone: k.block(Vector3(0, 0, 0), Vector3(w, 0.3, 0.1), STONE_FOOT, "su", ["stone_b"])
			else: post(0.0, h, 1)
			if not own: street_floor(w, h, side, stone))


## House O: big corner stones and a small barred window on the metre of south wall that ends the tavern street.
func corner_foot(h: float) -> void:
	var y := 0.0
	var i := 0
	while y < h - 0.05:
		var tall := minf(0.42, h - y)
		k.block(Vector3(0, y + 0.012, 0), Vector3([0.62, 0.4][i % 2], y + tall, [0.14, 0.1][i % 2]), ["stone_pier"], "esu")
		y += tall
		i += 1
	k.block(Vector3(0, 0, 0), Vector3(2.0, 0.3, 0.1), STONE_FOOT, "su", ["stone_b"])
	casement(Vector2(0.88, 1.2), 0.45, 0.7, 2, 0.03)
	timber(Vector2(0, h - 0.13), Vector2(2.0, h - 0.13), 0.25, 0.07)


## A door if this side has it, and small windows.
func street_floor(w: float, h: float, side: String, stone: bool) -> void:
	var at := -9.0
	if row.has("door") and row.door[0] == side:
		at = row.door[1]
		if stone: arched_door(at, 0.95, 1.75)
		else: plank_door(at, 0.9, 1.7)
	var n := maxi(1, roundi(w / 2.2))
	for i in n:
		var x := (i + 0.5) * w / n + k.rnd.randf_range(-0.2, 0.2)
		if absf(x - at) < 1.05: continue
		casement(Vector2(x, k.rnd.randf_range(1.0, 1.3)), 0.65, 0.8, 2 if k.rnd.randf() < 0.3 else 0, 0.03)
	timber(Vector2(0, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.07)


## A leaf in an arch of rough stone, on the wall's own face.
func arched_door(x: float, w: float, h: float) -> void:
	var line := Kit.arch(w, h, 4)
	var outer := Kit.arch(w + 0.36, h + 0.18, 4)
	k.surf(Vector3(x, 0, 0.01), RIGHT, Vector3.DOWN, line.map(func(q: Vector2) -> Vector2: return q * Vector2(1, -1)), OUT, ["dark_boards_a"])
	for i in line.size() - 1:
		var p := [outer[i], outer[i + 1], line[i + 1], line[i]].map(func(q: Vector2) -> Vector3: return Vector3(x + q.x, q.y, 0.09))
		k.patch(p[0], p[1], p[2], p[3], OUT, ["stone_c"])
		k.patch(p[3], p[2], p[2] - OUT * 0.09, p[3] - OUT * 0.09, Vector3(x, 0.9, 0) - (p[2] + p[3]) / 2, ["stone_shade_a"])
	for y in [0.35, 1.15]: k.strip(Vector3(x - w * 0.42, y, 0.02), Vector3(x + w * 0.36, y, 0.02), UP, 0.08, OUT, "iron")
	k.block(Vector3(x - w / 2 - 0.15, 0, 0), Vector3(x + w / 2 + 0.15, 0.11, 0.28), ["stone_c"], "esuw")


func plank_door(x: float, w: float, h: float) -> void:
	k.sheet(w, 0.02, h, ["boards_b"], [], 0.02, x - w / 2)
	for s in [-1, 1]: timber(Vector2(x + s * (w / 2 + 0.07), 0), Vector2(x + s * (w / 2 + 0.07), h + 0.1), 0.17, 0.08, "beam")
	timber(Vector2(x - w / 2 - 0.25, h + 0.09), Vector2(x + w / 2 + 0.25, h + 0.06), 0.27, 0.1, "beam")
	for y in [0.3, h - 0.35]: k.strip(Vector3(x - w * 0.46, y, 0.035), Vector3(x + w * 0.4, y + 0.02, 0.035), UP, 0.09, OUT, "iron")


## House C, on the wide stair: the stair's side rises over all but the south two metres. The pass clerk's hatch stands at the south end, clear of the stair's pier, and the door beside it.
func shop_e(w: float, h: float) -> void:
	pierced(w, h, 0.3, 1.3, 1.1, 2.05, STONE, STONE_FOOT)
	arched_door(2.04, 0.84, 1.72)
	clerk_hatch(0.3, 1.3, 1.1, 2.05)
	k.beam(Vector3(1.53, 2.25, 0), Vector3(1.53, 2.22, 0.21), 0.03, 0.04, "iron", UP, "soud")
	k.lantern(Vector3(1.53, 2.2, 0.18))
	for q in [[4.6, 0], [6.1, 0]]: casement(Vector2(q[0], 1.45), 0.6, 0.75, q[1], 0.03)
	timber(Vector2(0, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.07)
	k.pipe([Vector3(3.15, 0, 0.14), Vector3(3.15, 2.3, 0.14), Vector3(3.15, 2.8, 0.42)], 0.09, "copper", 1.6)


## House K, the cooper: his door, and beside it the shop, open to the alley.
func cooper_e(w: float, h: float) -> void:
	var a := 2.85
	var b := 6.35
	pierced(w, h, a, b, 0, 2.2, STONE, STONE_FOOT)
	for q in [[0.0, 1.0], [2.2, a], [b, w]]: k.block(Vector3(q[0], 0, 0), Vector3(q[1], 0.3, 0.1), STONE_FOOT, "esuw", ["stone_b"])
	arched_door(1.6, 0.95, 1.75)
	casement(Vector2(0.55, 1.15), 0.6, 0.78, 2, 0.03)
	cooper_shop(a, b, 2.2)
	timber(Vector2(0, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.07)


## House T, the washhouse.
func wash_e(w: float, h: float) -> void:
	wash_front(w, h, 2.1, 3.45, 2.1)
	for q in [[0.0, 0.58], [3.7, w]]: k.block(Vector3(q[0], 0, 0), Vector3(q[1], 0.3, 0.1), STONE_FOOT, "esuw", ["stone_b"])
	timber(Vector2(0, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.07)


## House U, the common bakehouse. The oven is the model ward_oven and stays when the house is cut away; only the flue above it is here.
func oven_e(w: float, h: float) -> void:
	k.sheet(w, 0, h, STONE, STONE_FOOT)
	for q in [[0.95, 1.2, 0], [2.35, 1.05, 2]]: casement(Vector2(q[0], q[1]), 0.65, 0.8, q[2], 0.03)
	flue(row.flue[1], 1.74, h)
	peel(1.3, 2.02)
	timber(Vector2(0, h - 0.13), Vector2(4.2, h - 0.13), 0.25, 0.07)
	timber(Vector2(4.8, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.07)


## House M: the walls of the old chapel, with four poor floors built on them.
func chapel_s(w: float, h: float) -> void:
	k.sheet(w, 0, h, KING)
	damp(2.45, w)
	lancet(3.25, 0.85, 0.46, 1.4, "lit_arch_a")
	lancet(4.15, 0.85, 0.46, 1.4, "brick")
	buttress(4.78, 0.4, 2.3)
	chapel_porch(1.55)
	timber(Vector2(2.5, h - 0.11), Vector2(w, h - 0.11), 0.22, 0.09)


func chapel_e(w: float, h: float) -> void:
	k.sheet(w, 0, h, KING)
	damp(0, w)
	for x in [0.22, 2.75, 5.3]: buttress(x, 0.4, 2.3)
	for q in [[1.5, "brick"], [4.02, "dark"], [6.6, "brick"]]: lancet(q[0], 0.85, 0.5, 1.42, q[1])
	for y in [1.25, 1.62]: timber(Vector2(3.66, y), Vector2(4.4, y + 0.06), 0.18, 0.07, "beam")
	timber(Vector2(0, h - 0.11), Vector2(w, h - 0.11), 0.22, 0.09)


## House B, the tavern's back room: one metre of its west wall shows, with the door.
func back_w(w: float, h: float) -> void:
	k.sheet(w, 0, h, STONE, STONE_FOOT)
	plank_door(6.45, 0.9, 1.7)
	k.block(Vector3(5.95, 0, 0), Vector3(6.95, 0.1, 0.28), ["stone_pier"], "esuw")
	k.lantern(Vector3(6.45, 2.24, 0.16))
	timber(Vector2(5.7, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.07)


## House G: the one-room home. Its door stands open, 2.5 m from the west end, with a metre and a half of the lit room behind it.
func home_s(w: float, h: float) -> void:
	var a := 2.05
	var b := 2.95
	var top := 1.7
	k.sheet(a, 0, h, CLAP, BOARDS_FOOT)
	k.sheet(w - b, 0, h, CLAP, BOARDS_FOOT, 0, b)
	k.sheet(b - a, top, h, CLAP, [], 0, a)
	var l := 0.12
	var r := 3.9
	var d := 1.6
	# The room is lit, so its walls and floor glow. The camera looks in from the south-east and sees the west half.
	k.alight = true
	at_wall(Vector3(l, 0, -d), "s", func() -> void: k.sheet(r - l, 0, 2.2, ["plaster_a"]))
	at_wall(Vector3(l, 0, 0), "e", func() -> void: k.sheet(d, 0, 2.2, ["boards_c"]))
	at_wall(Vector3(r, 0, -d), "w", func() -> void: k.sheet(d, 0, 2.2, ["boards_c"]))
	k.block(Vector3(l, 0, -d), Vector3(r, 0.02, 0.1), ["boards_c"], "u")
	for y in [0.62, 2.1]: k.beam(Vector3(l, y, -d + 0.03), Vector3(r, y, -d + 0.03), 0.09, 0.06, "beam", UP, "sou")
	k.alight = false
	k.block(Vector3(l, 2.19, -d), Vector3(r, 2.2, 0), DARK, "d")
	# The shelf of jars on the back wall and the lamp. The crates, the rug and the washing are models of their own.
	k.block(Vector3(1.98, 1.28, -d), Vector3(2.78, 1.32, -d + 0.17), ["beam"], "sud")
	for x in [2.06, 2.24, 2.4]: k.block(Vector3(x, 1.32, -d + 0.04), Vector3(x + 0.11, 1.48, -d + 0.14), ["copper"], "swu")
	k.lantern(Vector3(2.3, 1.72, -0.75))
	# A lamp beside the door, and a frame of paler wood.
	k.beam(Vector3(1.66, 1.86, 0), Vector3(1.66, 1.82, 0.2), 0.035, 0.04, "iron", UP, "soud")
	k.lantern(Vector3(1.66, 1.8, 0.18))
	for x in [a - 0.07, b + 0.07]: k.beam(Vector3(x, 0, 0.03), Vector3(x, top + 0.1, 0.03), 0.17, 0.14, "edge", OUT, "sou")
	k.beam(Vector3(a - 0.3, top + 0.08, 0.05), Vector3(b + 0.3, top + 0.04, 0.05), 0.19, 0.2, "edge", UP, "soude")
	# The door leaf, swung out against the wall.
	k.block(Vector3(b + 0.16, 0.04, 0.03), Vector3(b + 0.98, 1.68, 0.09), ["boards_b"], "ewsu")
	for y in [0.35, 1.3]: k.strip(Vector3(b + 0.18, y, 0.1), Vector3(b + 0.85, y, 0.1), UP, 0.08, OUT, "iron")
	k.block(Vector3(a - 0.15, 0, 0), Vector3(b + 0.15, 0.08, 0.29), ["stone_pier"], "esuw")
	casement(Vector2(0.95, 1.05), 0.62, 0.8, 2, 0.03)
	timber(Vector2(0, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.07)
	post(w, h, -1)


## House J: a store by the look of it. Its plank door is half behind a stack of firewood, and only the east four metres face the alley.
func forge_s(w: float, h: float) -> void:
	k.sheet(w, 0, h, CLAP, BOARDS_FOOT)
	plank_door(5.5, 0.95, 1.75)
	k.sheet(0.8, 1.9, h, BRICK, [], 0.015, 6.2)
	for q in [[2.9, 4.6, 2.15, 0.05], [3.0, 4.75, 2.42, -0.04], [4.55, 6.3, 2.2, 0.03]]: timber(Vector2(q[0], q[2] - q[3]), Vector2(q[1], q[2] + q[3]), 0.24, 0.06, "beam")
	casement(Vector2(4.42, 1.42), 0.55, 0.6, 2, 0.03)
	for x in [2.75, 4.05, 6.35]: timber(Vector2(x, 0), Vector2(x - 0.05, h), 0.2, 0.06, "beam")
	timber(Vector2(0, h - 0.13), Vector2(w, h - 0.13), 0.25, 0.08, "beam")
	# Forge light through the gaps of the door, round its edges and under it. The door stands in a paler frame.
	for q in [[5.17, 0.12, 1.1], [5.36, 0.5, 1.62], [5.56, 0.1, 0.85], [5.55, 1.1, 1.66], [5.76, 0.35, 1.5]]: glint(Vector3(q[0], q[1], 0.03), Vector3(q[0] + 0.01, q[2], 0.03), RIGHT, 0.028)
	for x in [5.035, 5.965]: glint(Vector3(x, 0.04, 0.03), Vector3(x, 1.72, 0.03), RIGHT, 0.03)
	glint(Vector3(5.03, 0.125, 0.036), Vector3(5.97, 0.125, 0.036), UP, 0.06)
	glint(Vector3(5.03, 1.74, 0.03), Vector3(5.97, 1.74, 0.03), UP, 0.03)
	for x in [4.95, 6.05]: timber(Vector2(x, 0), Vector2(x, 1.85), 0.14, 0.11, "edge")
	timber(Vector2(4.78, 1.86), Vector2(6.22, 1.83), 0.16, 0.12, "edge")
	k.lamps.append(k.xf * Vector3(5.5, 0.6, 0.35))
	# The step, worn down in the middle.
	for q in [[4.95, 0.11, 5.3, 0.06], [5.3, 0.06, 5.7, 0.06], [5.7, 0.06, 6.05, 0.11]]:
		k.patch(Vector3(q[0], q[1] + 0.01, 0), Vector3(q[2], q[3] + 0.01, 0), Vector3(q[2], q[3], 0.29), Vector3(q[0], q[1], 0.29), UP, ["stone_pier"], Vector2(q[0], 0))
		k.patch(Vector3(q[0], q[1], 0.29), Vector3(q[2], q[3], 0.29), Vector3(q[2], 0, 0.29), Vector3(q[0], 0, 0.29), OUT, ["stone_c"], Vector2(q[0], 0))
	# Firewood beside the door: a face of round ends, with logs that stick out by different lengths.
	for line in 6:
		for i in 3:
			var deep := k.rnd.randf_range(0.2, 0.29)
			log_end(Vector3(4.2 + i * 0.215 + (line % 2) * 0.08, 0.11 + line * 0.185, deep), 0.1, deep)
	k.block(Vector3(4.12, 0, 0), Vector3(4.8, 1.1, 0.15), ["dark"], "ewsu")
	for x in [4.05, 4.86]: k.beam(Vector3(x, 0, 0.15), Vector3(x, 1.25, 0.13), 0.07, 0.08, "beam", OUT, "soue")
	# Boards nailed over a hole in the gable.
	for i in 3: timber(Vector2(1.5 + i * 0.1, h + 0.2 + i * 0.24), Vector2(2.6 + i * 0.05, h + 0.24 + i * 0.22), 0.22, 0.07, "beam")
	# A loft hatch in the gable, half open, with a beam over it and a sack on the rope.
	k.sheet(0.8, h + 0.1, h + 0.95, DARK, [], 0.03, 4.1)
	k.patch(Vector3(4.9, h + 0.95, 0.04), Vector3(5.45, h + 0.9, 0.5), Vector3(5.45, h + 0.1, 0.5), Vector3(4.9, h + 0.1, 0.04), Vector3(-0.6, 0, 1), ["dark_boards_a"])
	k.patch(Vector3(4.9, h + 0.95, 0.04), Vector3(5.45, h + 0.9, 0.5), Vector3(5.45, h + 0.1, 0.5), Vector3(4.9, h + 0.1, 0.04), Vector3(0.6, 0, -1), ["dark_boards_a"])
	k.beam(Vector3(4.5, h + 1.08, 0), Vector3(4.5, h + 1.12, 0.95), 0.16, 0.18, "beam", UP, "soude")
	k.pipe([Vector3(4.5, h + 1.05, 0.8), Vector3(4.5, h - 0.1, 0.8)], 0.02, "sack", 0.0, 3)
	k.block(Vector3(4.32, h - 0.55, 0.64), Vector3(4.68, h - 0.1, 0.96), ["sack"], "neswd", ["sack"])
	# A tin patch over the door.
	k.patch(Vector3(4.95, 2.12, 0.02), Vector3(6.1, 2.16, 0.02), Vector3(6.14, 1.98, 0.29), Vector3(4.9, 1.95, 0.29), Vector3(0, 1, 0.6), TIN)


## A thin line of light.
func glint(a: Vector3, b: Vector3, across: Vector3, wide: float) -> void:
	k.alight = true
	k.picture(a - across * wide / 2 if across == RIGHT else a + across * wide / 2, across * wide if across == RIGHT else b - a, b - a if across == RIGHT else -across * wide, "lamp")
	k.alight = false


func log_end(c: Vector3, r: float, long: float) -> void:
	var ring := range(6).map(func(i: int) -> Vector3: return c + Vector3(cos(TAU * i / 6), sin(TAU * i / 6), 0) * r)
	k.fan(ring, ring.map(func(p: Vector3) -> Vector2: return Vector2(16, 16) + Vector2(p.x - c.x, c.y - p.y) * 90), OUT, "edge")
	for i in [0, 1, 2, 5]:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 6]
		k.patch(a, b, b - OUT * long, a - OUT * long, (a + b) / 2 - c, ["beam_dark"])


# ---------------------------------------------------------------- upper floors

func upper(floor: int) -> void:
	leaning(func() -> void:
		for side in ["e", "s", "w", "n"]:
			side_wall(side, floor, func(w: float) -> void:
				if row.open.has(side): street_wall(side, floor, w)
				elif side in row.plain and floor >= row.from: plain_wall(w, FLOOR, fill(floor), [w * 0.3, w * 0.72] if w > 3.5 else [w * 0.5], 0 if floor % 3 == 1 else -1, "/.\\.")
				else: k.sheet(w, 0, FLOOR, fill(floor)))
		# House O: its south-west corner shows on the tavern street for a metre, so the west front's timbers go round it.
		if row.has("corner"): side_wall("s", floor, func(_w: float) -> void:
			timber(Vector2(0, 0.13), Vector2(1.9, 0.13), 0.3, 0.12)
			post(0.0, FLOOR, 1)
			for x in [1.12, 1.8]: timber(Vector2(x, 0), Vector2(x, FLOOR), 0.22)
			timber(Vector2(0.2, 2.42), Vector2(1.8, 2.42), 0.16, 0.06)
			if floor % 2:
				timber(Vector2(0.3, 0.86), Vector2(1.05, 0.86), 0.15, 0.05)
				for q in [[0.3, 0.78], [0.78, 0.3]]: timber(Vector2(0.3, q[0]), Vector2(1.05, q[1]), 0.14, 0.05)
				casement(Vector2(0.67, 0.92), 0.6, 1.2, 2 if floor == 3 else 0)
			else:
				timber(Vector2(0.3, 0.3), Vector2(1.05, 2.35), 0.2, 0.05)
				timber(Vector2(0.3, 2.35), Vector2(1.05, 0.3), 0.2, 0.045))
		if row.has("tower") and floor >= 2:
			var c := Vector3(size.x + out("e", floor) - 0.1, 0, size.y + out("s", floor) - 0.1)
			var y := floor * FLOOR
			if floor == 2: rings(c, [[y - 0.95, 0.25, 0.0], [y - 0.3, row.tower * 0.72, 0.0], [y + 0.06, row.tower + 0.09, 0.0]], ["dark_boards_ab"])
			turret_floor(c, row.tower, y, y + FLOOR, ["plaster_a"] if floor % 2 else ["boards_a"], ["DX.---.W", ".W.---XD", "WDW---.W"][floor % 3]))


func street_wall(side: String, floor: int, w: float) -> void:
	var step := out(side, floor) - out(side, floor - 1)
	if row.has("loft") and row.loft[0] == side and floor in [2, 3]:
		jetty(w, step, maxi(2, roundi(w / 1.7)), 0.26, 0.45)
		if row.loft[1] == "sheets": wash_loft(w, FLOOR, row.loft[2], row.loft[3], floor == 2, fill(floor))
		else: hide_loft(w, FLOOR, row.loft[2], row.loft[3], 2 if floor == 2 else -1, fill(floor))
		return
	over_walk = floor == 1
	# House G has only two brackets over its doorway, one at each corner.
	jetty(w, step, 2 if floor == 1 and row.ground + "_" + side in ["home_s", "chapel_s"] else maxi(2, roundi(w / (1.7 if side in "es" else 2.6))), 0.26, 0.85)
	over_walk = false
	var kind: String = KINDS[row.kinds[floor - 1]]
	var n := maxi(2 if w > 2.4 else 1, roundi(w / 1.4))
	if side in "wn": n = maxi(1, n - 1)
	var spec := ""
	for i in n: spec += kind[(i + floor + (2 if side in "sn" else 0)) % 4]
	var ends := ("l" if side in "es" or not row.open.has("s") else "") + "r"
	var blank := []
	if row.has("flue") and row.flue[0] == side: blank = [row.flue[1] - 0.3, row.flue[1] + 0.3]
	if row.has("keep") and row.keep[0] == side and floor == 1: blank = [row.keep[1], row.keep[2]]
	if blank.is_empty(): framed(w, FLOOR, fill(floor), spec, ends)
	else: framed_round(w, fill(floor), spec, ends, blank[0], blank[1])
	if row.has("flue") and row.flue[0] == side: flue(row.flue[1], 0, FLOOR)
	if row.has("pent") and row.pent[0] == side and floor == 1: pent(row.pent[1], row.pent[2], -0.14, 1.0 - step, 0.52)
	if row.ground == "chapel" and floor == 1: chapel_rest(side, w)
	if row.has("bay") and row.bay[0] == side and floor >= row.bay[3] and floor <= row.bay[4]:
		bay(row.bay[1], row.bay[2], floor == row.bay[3], fill(floor + 1), 2 if floor == row.bay[3] else 0)
	if row.has("bay") and row.bay[0] == side and floor == row.bay[4] + 1: bay_roof(row.bay[1], row.bay[2], out(side, floor) - out(side, floor - 1))
	if row.has("closet") and row.closet[0] == side and floor == row.closet[2]: closet(row.closet[1])


## A framed wall that leaves x a to b without windows or braces.
func framed_round(w: float, tiles: Array, spec: String, ends: String, a: float, b: float) -> void:
	k.sheet(b - a, 0, FLOOR, tiles, [], 0, a)
	timber(Vector2(a, 0.13), Vector2(b, 0.13), 0.3, 0.12)
	var n := spec.length()
	if a > 0.6: framed(a, FLOOR, tiles, spec.left(maxi(1, roundi(n * a / w))), "l" if "l" in ends else "")
	elif "l" in ends: post(0.0, FLOOR, 1)
	under(Transform3D(Basis.IDENTITY, Vector3(b, 0, 0)), func() -> void: framed(w - b, FLOOR, tiles, spec.right(maxi(1, roundi(n * (w - b) / w))), "r" if "r" in ends else ""))


## The upper part of the chapel's porch, and the stones of its walls that the builders of the first floor left standing.
func chapel_rest(side: String, w: float) -> void:
	if side == "e": stump(w - 3.4, [[0.6, 0.5], [0.6, 1.0], [0.9, 1.5], [0.7, 1.0], [0.6, 2.0]], 0.13)
	if side != "s": return
	stump(2.5, [[0.8, 0.64], [0.5, 0.32]], 0.13)
	var was := k.low
	k.low = FLOOR
	var frame := k.xf
	k.xf = Transform3D.IDENTITY
	at_wall(Vector3(0, 0, size.y), "s", chapel_porch.bind(1.55))
	k.xf = frame
	k.low = was


## One floor of a room that hangs out over the street on a carved corbel.
func bay(x: float, w: float, first: bool, tiles: Array, lit: int) -> void:
	var d := 0.42
	under(Transform3D(Basis.IDENTITY, Vector3(x - w / 2, 0, 0)), func() -> void:
		k.sheet(w, 0, FLOOR, tiles, [], d)
		for s in [0, 1]:
			at_wall(Vector3(w * s, 0, d if s == 1 else 0.0), "e" if s == 1 else "w", func() -> void: k.sheet(d, 0, FLOOR, tiles))
		under(Transform3D(Basis.IDENTITY, Vector3(0, 0, d)), func() -> void:
			for px in [0.08, w - 0.08]: timber(Vector2(px, 0), Vector2(px, FLOOR), 0.28, 0.06)
			timber(Vector2(-0.05, 0.13), Vector2(w + 0.05, 0.13), 0.3, 0.1)
			timber(Vector2(0, 0.86), Vector2(w, 0.86), 0.16, 0.05)
			for s in [-1, 1]: timber(Vector2(w / 2, 0.25), Vector2(w / 2 + s * w * 0.4, 0.8), 0.15, 0.045)
			for q in [-1, 1]: casement(Vector2(w / 2 + q * w * 0.21, 0.92), w * 0.4, 1.25, lit if q == 1 else 0, 0.05))
		if first:
			var steps := [[0.0, 0.0, d], [0.35, 0.12, d * 0.8], [0.8, 0.34, d * 0.4], [1.2, w * 0.42, 0.0]]
			for i in 3:
				var a: Array = steps[i]
				var b: Array = steps[i + 1]
				k.patch(Vector3(a[1], -a[0], a[2]), Vector3(w - a[1], -a[0], a[2]), Vector3(w - b[1], -b[0], b[2]), Vector3(b[1], -b[0], b[2]), Vector3(0, -0.4, 1), ["dark_boards_a"])
				for s in [0, 1]:
					var m := func(q: Array) -> float: return q[1] if s == 0 else w - q[1]
					k.patch(Vector3(m.call(a), -a[0], 0), Vector3(m.call(a), -a[0], a[2]), Vector3(m.call(b), -b[0], b[2]), Vector3(m.call(b), -b[0], 0), Vector3(-1 if s == 0 else 1, -0.3, 0), ["dark_boards_b"]))


## The little roof over such a room. It belongs to the floor above, so that it goes when that floor does.
func bay_roof(x: float, w: float, back: float) -> void:
	under(Transform3D(Basis.IDENTITY, Vector3(x - w / 2, 0, -back)), func() -> void:
		var d := 0.42
		var peak := Vector3(w / 2, 1.5, 0)
		var a := Vector3(-0.18, 0.02, d + 0.22)
		var b := Vector3(w + 0.18, 0.02, d + 0.22)
		for q in [[a, b, Vector3(0, 0.5, 1)], [b, Vector3(b.x, b.y, 0), Vector3(1, 0.5, 0)], [Vector3(a.x, a.y, 0), a, Vector3(-1, 0.5, 0)]]: k.patch(peak, peak, q[1], q[0], q[2], row.tiles)
		k.strip(a - UP * 0.05, b - UP * 0.05, UP, 0.12, OUT, wood))


## A privy of boards that hangs from the wall on two struts.
func closet(x: float) -> void:
	shack(Vector3(x, 0.15, 0), Vector3(1.4, 1.85, 0.62), CLAP, 0, -1)
	for px in [x + 0.15, x + 1.25]: k.beam(Vector3(px, -0.75, 0), Vector3(px, 0.2, 0.55), 0.13, 0.13, "beam", UP, "sod")


# ---------------------------------------------------------------- roofs

func roof() -> void:
	var rise: float = row.ridge - eaves
	var top := storeys - 1
	var along_x: bool = row.axis == "x"
	leaning(func() -> void:
		for side in (["e", "w"] if along_x else ["s", "n"]):
			side_wall(side, storeys if storeys > 1 else 1, func(w: float) -> void:
				under(Transform3D(Basis.IDENTITY, Vector3(0, 0, out(side, top) - out(side, storeys))), func() -> void:
					gable(w, rise, [fill(top + 1), fill(top + 2)], not row.open.has(side) or side in "wn", row.get("hoist", false) and side in "es", 2 if row.open.has(side) else 0)))
		var x0 := -out("w", top)
		var x1 := size.x + out("e", top)
		var z0 := -out("n", top)
		var z1 := size.y + out("s", top)
		var long := x1 - x0 if along_x else z1 - z0
		var deep := z1 - z0 if along_x else x1 - x0
		# On the roof's own frame the ridge runs along x and the side that the camera sees faces +z.
		under(Transform3D(Basis.IDENTITY, Vector3(x0, eaves, z0)) if along_x else Transform3D(Basis(UP, PI / 2), Vector3(x0, eaves, z1)), func() -> void:
			steep_roof(long, deep, rise + 0.08, row.tiles, 0.36, 0.22, 0.0)
			if not row.dormers.is_empty(): dormers(0.4, long - 0.8, deep, rise, row.dormers, row.tiles, 0)
			if row.has("mend"): mend(long, deep, rise, row.mend)
			if row.has("shed"):
				# A room of boards added on the roof, held up by two props.
				var a: Array = row.shed
				var y := rise * 0.3
				var z := deep - deep / 2 * (y / rise)
				shack(Vector3(a[0], y, z - 1.0), Vector3(a[1], 1.6, 1.5), CLAP, 0, a[2])
				for x in [0.25, a[1] - 0.25]: k.beam(Vector3(a[0] + x, y - rise * 0.2, z + 0.2), Vector3(a[0] + x, y + 0.02, z + 0.4), 0.13, 0.13, "beam", UP, "sod")
			if row.has("cross"): cross_gable(row.cross[0], row.cross[1], deep, rise))
		if row.has("tower"):
			var c := Vector3(size.x + out("e", top) - 0.1, eaves, size.y + out("s", top) - 0.1)
			turret_floor(c, row.tower, 0.0, 0.7, ["dark_boards_a"], "...---..")
			rings(c, [[0.55, row.tower + 0.36, 0.0], [1.3, row.tower * 0.8, 0.2], [3.4, row.tower * 0.4, 1.0], [5.6, 0.03, 2.6]], row.tiles, Vector3(0.08, 0, 0.08))
			rings(c, [[0.59, row.tower - 0.05, 0.0], [0.55, row.tower + 0.36, 0.0]], ["dark_boards_a"], Vector3.ZERO, -99.0)
		if row.has("flue"): side_wall(row.flue[0], storeys, func(_w: float) -> void:
			under(Transform3D(Basis.IDENTITY, Vector3(row.flue[1], 0, out(row.flue[0], top) - out(row.flue[0], storeys))), func() -> void:
				flue(0, 0, 2.7)
				at_wall(Vector3(0.3, 0, 0), "n", func() -> void: k.sheet(0.6, 0.3, 2.7, BRICK))
				k.block(Vector3(-0.38, 2.7, -0.08), Vector3(0.38, 2.84, 0.36), ["stone_c"], "neswud", ["coal"])
				soot(0, 2.68, 0.55, 1.7, 0.31)))
		if row.has("chimney"):
			var c: Array = row.chimney
			chimney(Vector3(c[0], eaves + (0.3 if storeys == 1 else rise * 0.35), c[1]), c[2], c[3], Vector3(k.rnd.randf_range(0.05, 0.13) * (1 if k.rnd.randf() < 0.5 else -1), 0, 0.05), c[4] if c.size() > 4 else 1)
		else: chimney(Vector3(lerpf(x0, x1, 0.4), eaves + rise * 0.4, lerpf(z0, z1, 0.3)), rise * 0.75 + 1.0, 0.8, Vector3(k.rnd.randf_range(-0.14, 0.14), 0, k.rnd.randf_range(-0.1, 0.1))))


## A second gable that looks to the street from the middle of a roof. x: where it starts along the ridge, w: its width.
func cross_gable(x: float, w: float, deep: float, rise: float) -> void:
	under(Transform3D(Basis.IDENTITY, Vector3(x, 0, deep + 0.12)), func() -> void:
		jetty(w, 0.12, 3, 0.26, 0.6)
		gable(w, rise - 0.05, [fill(1)], false, false, 2))
	under(Transform3D(Basis(UP, PI / 2), Vector3(x, 0, deep + 0.12)), func() -> void: steep_roof(deep / 2 + 0.1, w, rise + 0.03, row.tiles, 0.36, 0.05))


## Boards nailed over holes in the side of a roof that faces local +z.
func mend(long: float, deep: float, rise: float, count: int) -> void:
	var way := Vector3(0, rise, -deep / 2).normalized()
	var n := Vector3(0, deep / 2, rise).normalized()
	for s in count:
		var x := (s + 0.5) * long / count + k.rnd.randf_range(-0.4, 0.4)
		var up := k.rnd.randf_range(0.3, 0.6)
		for i in 3:
			var foot := Vector3(x + i * 0.24, rise * up, deep - deep / 2 * up) + n * 0.08 + way * k.rnd.randf_range(-0.1, 0.1)
			k.beam(foot, foot + way * k.rnd.randf_range(0.6, 0.9), 0.21, 0.04, "beam", n, "sou")
