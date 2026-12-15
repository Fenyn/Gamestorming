class_name Grid
extends RefCounted
## Pure cell geometry shared by every module and by presentation code. A cell is Vector2i(x, z):
## 1 m square, covering world x to x+1 and z to z+1. +x is east, +z is south. Directions and
## rotations count clockwise seen from above: 0 north (-z), 1 east, 2 south, 3 west. Owner: scaffold.

const N: int = 0
const E: int = 1
const S: int = 2
const W: int = 3
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const SIDE_NAMES: Array[String] = ["n", "e", "s", "w"]


## The unit step for direction `dir` (0..3). Any int is taken mod 4.
static func dir_vec(dir: int) -> Vector2i:
	return DIRS[posmod(dir, 4)]


static func opposite(dir: int) -> int:
	return posmod(dir + 2, 4)


## `dir` turned clockwise `by` quarter turns.
static func turn(dir: int, by: int) -> int:
	return posmod(dir + by, 4)


## 0..3 for "n", "e", "s", "w"; -1 for anything else.
static func side_from_name(side: String) -> int:
	return SIDE_NAMES.find(side)


## The direction from `from` to the neighbouring cell `to`, or -1 when they are not 4-neighbours.
static func dir_between(from: Vector2i, to: Vector2i) -> int:
	return DIRS.find(to - from)


## Footprint size after rotation: quarter turns 1 and 3 swap width and depth.
static func rotated_size(size: Vector2i, rotation: int) -> Vector2i:
	if posmod(rotation, 2) == 1:
		return Vector2i(size.y, size.x)
	return size


## The world cell of footprint cell `local` (given at rotation 0) for a machine of `size` placed
## with its rotated footprint's smallest corner at `origin`.
static func to_world(local: Vector2i, size: Vector2i, origin: Vector2i, rotation: int) -> Vector2i:
	var w: int = size.x
	var h: int = size.y
	var r: Vector2i = local
	match posmod(rotation, 4):
		1:
			r = Vector2i(h - 1 - local.y, local.x)
		2:
			r = Vector2i(w - 1 - local.x, h - 1 - local.y)
		3:
			r = Vector2i(local.y, w - 1 - local.x)
	return origin + r


## Every cell of the footprint in reading order: z first (north to south), then x (west to east).
static func footprint(size: Vector2i, origin: Vector2i, rotation: int) -> Array[Vector2i]:
	var rs: Vector2i = rotated_size(size, rotation)
	var out: Array[Vector2i] = []
	for z: int in range(rs.y):
		for x: int in range(rs.x):
			out.append(origin + Vector2i(x, z))
	return out


## World ports for port definitions given at rotation 0 (`{cell, side, dir, fluid}` as GameData
## stores them). Each result is `{cell, side, outside, dir, fluid}`: `cell` is the footprint cell,
## `side` the world direction the port faces, `outside` the neighbouring cell it serves.
static func place_ports(ports: Array[Dictionary], size: Vector2i, origin: Vector2i, rotation: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in ports:
		var local: Vector2i = p["cell"]
		var local_side: int = p["side"]
		var cell: Vector2i = to_world(local, size, origin, rotation)
		var side: int = turn(local_side, rotation)
		out.append({"cell": cell, "side": side, "outside": cell + dir_vec(side), "dir": p["dir"], "fluid": p.get("fluid", &"")})
	return out


## Squared distance between the centres of two cells.
static func dist2(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return d.x * d.x + d.y * d.y


## The smallest squared centre distance from any of `cells` to `to`.
static func nearest_dist2(cells: Array[Vector2i], to: Vector2i) -> int:
	var best: int = -1
	for c: Vector2i in cells:
		var d: int = dist2(c, to)
		if best < 0 or d < best:
			best = d
	return best


## True when the centre of `cell` (x + 0.5, z + 0.5) lies within `radius` metres of `centre`.
static func cell_in_disc(cell: Vector2i, centre: Vector2, radius: float) -> bool:
	var c: Vector2 = Vector2(cell.x + 0.5, cell.y + 0.5)
	return c.distance_squared_to(centre) <= radius * radius


## The cells of a `size` block centred on world point `centre`: x from floor(cx - w / 2) for w
## cells, and the same on z. Reading order.
static func block(centre: Vector2, size: Vector2i) -> Array[Vector2i]:
	var lo: Vector2i = Vector2i(floori(centre.x - size.x / 2.0), floori(centre.y - size.y / 2.0))
	return footprint(size, lo, 0)


## Vector2i from a Vector2i or a two-number array (the JSON form); null for anything else.
static func cell_from(v: Variant) -> Variant:
	if v is Vector2i:
		return v
	if v is Array:
		var a: Array = v
		if a.size() != 2:
			return null
		if not is_whole(a[0]) or not is_whole(a[1]):
			return null
		return Vector2i(int(a[0]), int(a[1]))
	return null


## The JSON form of a cell.
static func cell_to_array(cell: Vector2i) -> Array:
	return [cell.x, cell.y]


## True for an int, or a finite float with no fraction (JSON gives every number as a float).
static func is_whole(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		var f: float = v
		return is_finite(f) and f == floorf(f)
	return false
