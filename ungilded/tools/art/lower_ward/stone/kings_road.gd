extends "res://tools/art/lower_ward/stone/gate_parts.gd"
## The old king's road above the stair, in the map's metres: two flights of steps with paved landings. Nobody walks here.

const X0 := 17.0
const X1 := 34.0
const FOOT := 1.5
const RISE := 0.15
const TREAD := 0.42
## Each flight: the z of its lowest step and how many steps it has.
const FLIGHTS := [[-1.3, 8], [-8.0, 8]]
const END := -30.0
## The upper flight is seen from below, where only its risers show, so their worn edges are broader.
const FACES := ["riser", "far"]


func body() -> void:
	var y := FOOT
	var z := 0.0
	paved(z, FLIGHTS[0][0], y)
	for f in FLIGHTS.size():
		z = FLIGHTS[f][0]
		for i in int(FLIGHTS[f][1]):
			y += RISE
			slab_row(X0 + k.rnd.randf_range(0.0, 0.4), X1, y, z, z - TREAD - 0.04, RISE, FACES[f])
			z -= TREAD
		paved(z, FLIGHTS[f + 1][0] if f + 1 < FLIGHTS.size() else END, y)
	# Kerbs along the last two houses, up to the city wall.
	for e in [[18.7, -21.0, -16.0], [26.58, -21.0, -14.5]]: k.block(Vector3(e[0], y - 0.1, e[1]), Vector3(e[0] + 0.32, y + 0.14, e[2]), ["ptrim"], "eswu")
	# The side that shows beside the stair, down to the drop.
	k.surf(Vector3(X0, 0, 0), RIGHT, Vector3.DOWN, box(0, X1 - X0, -0.2, FOOT), OUT, FOUL)


func paved(z0: float, z1: float, y: float) -> void:
	k.surf(Vector3(X0, y, z1), RIGHT, OUT, [Vector2.ZERO, Vector2(X1 - X0, 0), Vector2(X1 - X0, z0 - z1), Vector2(0, z0 - z1)], UP, PAVE)
