extends RefCounted
## One entry per composition. at: middle of the city's floor. look: what the camera points at.

## The Hollow's trees beside the lookout: model, place, turn, size. The same ones stand on assets/world/screens/o1_hollow.txt round (30, 11):
## a place here is (row - 11, 0, 30 - column) there.
const RIDGE := [
	["tree_round_a", Vector3(-7.9, 0, -2.0), Vector3(0, 1.4, 0), 1.2], ["conifer_a", Vector3(-9.9, 0, -0.4), Vector3(0, 0.4, 0), 1.2], ["tree_round_b", Vector3(-10.6, 0, -3.4), Vector3(0, 2.4, 0), 1.15],
	["conifer_b", Vector3(8.3, 0, -2.2), Vector3(0, 0.7, 0), 1.2], ["tree_round_b", Vector3(9.9, 0, -0.6), Vector3(0, 3.1, 0), 1.2], ["conifer_a", Vector3(10.8, 0, -3.4), Vector3(0, 1.1, 0), 1.15],
	["boulder_a", Vector3(6.6, 0, -0.4), Vector3(0, 0.4, 0), 1.0], ["bush", Vector3(-6.4, 0, -1.4), Vector3(0, 0.4, 0), 0.7]]

const ALL := {
	# 1: long lens over a cliff, the city right of the middle, an old arch on the left.
	"t1": {at = Vector3(260, -330, -2700), eye = Vector3(0, 3.4, 24), look = Vector3(60, -105, -2700), fov = 26.0, lip = 5.0, fall = 170.0, valley = 1100.0,
		road = Vector2(60, -260), river = Vector2(420, -500), boys = [Vector3(-2.3, 0, 0.0), Vector3(-0.9, 0, 0.4)], aqueduct = Vector2(-560, -760), arch = Vector3(-8.6, 0, 6)},
	# 2: Midgar. The road runs from the boys' feet to the gate across stripped ground. Low camera.
	"t2": {at = Vector3(-60, -70, -2300), eye = Vector3(0, 2.2, 17), look = Vector3(-10, 250, -2300), fov = 30.0, lip = 14.0, fall = 420.0, soft = 1.0, valley = 900.0,
		road = Vector2(0, 40), river = Vector2(1500, -900), boys = [Vector3(-1.4, 0, 0.0), Vector3(-0.2, 0, 0.5)], bend = 40.0, land = {blight = 1500.0}},
	# 3: the crown leaves the frame.
	"t3": {at = Vector3(240, -260, -1750), eye = Vector3(0, 2.6, 19), look = Vector3(60, 60, -1750), fov = 27.0, lip = 4.0, fall = 130.0, valley = 1100.0,
		road = Vector2(60, -260), river = Vector2(420, -400), boys = [Vector3(-3.4, 0, 0.0), Vector3(-2.0, 0, 0.4)], aqueduct = Vector2(-620, -560)},
	# 4: from high behind the boys, the whole valley laid out.
	"t4": {at = Vector3(200, -420, -3000), eye = Vector3(3, 11, 34), look = Vector3(40, -330, -3000), fov = 28.0, lip = 4.0, fall = 200.0, valley = 1100.0,
		road = Vector2(60, -260), river = Vector2(420, -500), boys = [Vector3(-0.6, 0, 0.0), Vector3(0.8, 0, 0.4)], aqueduct = Vector2(-700, -900)},
	# 5: city hard to the left, open sky and the edge of the stain on the right.
	"t5": {at = Vector3(-380, -330, -2500), eye = Vector3(0, 3.2, 22), look = Vector3(40, -60, -2500), fov = 27.0, lip = 4.0, fall = 170.0, valley = 1100.0,
		road = Vector2(-20, -260), river = Vector2(700, -500), boys = [Vector3(3.0, 0, 0.0), Vector3(4.4, 0, 0.4)], aqueduct = Vector2(700, -760)},
	# 6: wide lens, looking up at it from low in the valley.
	"t6": {at = Vector3(120, -40, -1250), eye = Vector3(0, 1.6, 11), look = Vector3(60, 300, -1250), fov = 42.0, lip = 8.0, fall = 160.0, soft = 1.0, valley = 1000.0,
		road = Vector2(0, 40), river = Vector2(900, -300), boys = [Vector3(-3.0, 0, 0.0), Vector3(-1.7, 0, 0.4)], bend = 60.0},
	# 7: very long lens. Boys tiny on the lip, the city a wall behind them.
	"t7": {at = Vector3(120, -300, -3400), eye = Vector3(0, 5, 52), look = Vector3(40, 30, -3400), fov = 17.0, lip = 5.0, fall = 170.0, valley = 1100.0,
		road = Vector2(60, -260), river = Vector2(420, -500), boys = [Vector3(-5.4, 0, 0.0), Vector3(-4.0, 0, 0.4)], aqueduct = Vector2(-560, -1000)},
	# 8: a tree leans over the left, the boys under it.
	"t8": {at = Vector3(330, -300, -2350), eye = Vector3(0, 3.0, 22), look = Vector3(30, -35, -2350), fov = 27.0, lip = 5.0, fall = 170.0, valley = 1100.0,
		road = Vector2(60, -260), river = Vector2(300, -500), boys = [Vector3(-3.6, 0, 0.0), Vector3(-2.2, 0, 0.4)], aqueduct = Vector2(-560, -760),
		things = [["tree_round_b", Vector3(-7.4, -0.4, 3.0), Vector3(0.05, 0.6, -0.3), 1.9], ["boulder_a", Vector3(6.4, 0, 1), Vector3(0, 0.4, 0), 1.5]]},
	# Finalist 1: the edge of the world they knew. A cliff, the whole valley, the city across it.
	"edge": {at = Vector3(250, -440, -2480), eye = Vector3(0.5, 7.7, 20.5), look = Vector3(40, -192, -2480), fov = 30.0, lip = 4.6, fall = 150.0, valley = 1150.0, arm = 330.0, arm_at = 74.0, arm_left = 60.0,
		road = Vector2(300, -600), river = Vector2(420, -760), bend = 210.0, boys = [Vector3(-2.9, 0, -2.6), Vector3(-1.65, 0, -2.3)], aqueduct = Vector2(-820, -980), farms = 60, path = -1.0, grass = 900,
		land = {blight = 720.0}, air = {haze_range = 9500.0, smog = 0.5, smog_high = 45.0, shaft_wide = 250.0, ridge_sun = 0.12, gloom_reach = 1120.0, gloom = 0.42},
		sky = {stain = Vector4(3, 11.5, 5.0, 26), glow_at = Vector2(-9, 3), cover = 0.72}, key = 0.45,
		from = [Vector3(-1.25, 1.0, 3.3), Vector3(-1.25, 0.97, 0.3)],
		birds = [[Vector3(-90, 150, -2300), 110.0, 40, 8.0]],
		things = [["tree_round_b", Vector3(-10.4, -0.5, -1.0), Vector3(0.05, 0.6, -0.26), 1.75], ["boulder_a", Vector3(6.4, 0, -1.6), Vector3(0, 0.4, 0), 1.5], ["boulder_b", Vector3(8.2, 0, -0.6), Vector3(0, 1.4, 0), 1.3]]},
	# Finalist 2: leaving Midgar. The road from their feet to the gate, over stripped ground.
	"road": {at = Vector3(-330, -75, -2350), eye = Vector3(0.2, 3.7, 19), look = Vector3(-223, 166, -2350), fov = 31.0, lip = 7.0, fall = 900.0, slope = 620.0, valley = 1000.0,
		road = Vector2(-2.6, 60), river = Vector2(1700, -900), bend = 60.0, boys = [Vector3(-1.9, 0, -1.8), Vector3(-0.65, 0, -1.4)], boy_tone = Color(0.95, 0.95, 0.95), key = 0.8, carts_from = 260.0, path = -1.6, grass = 420, spread = 1.7, ruins = true,
		veils = [
			{ring = 1.17, arc = Vector2(0.2, 2.95), foot = -22.0, tall = 62.0, tint = Color(0.36, 0.3, 0.23, 0.5)},
			{ring = 0.9, arc = Vector2(-0.4, 3.55), foot = 4.0, tall = 190.0, tint = Color(0.46, 0.34, 0.17, 0.2)},
			{ring = 0.755, arc = Vector2(-0.3, 3.45), foot = 40.0, tall = 200.0, tint = Color(0.47, 0.36, 0.2, 0.36)},
			{ring = 0.565, arc = Vector2(-0.2, 3.35), foot = 130.0, tall = 190.0, tint = Color(0.5, 0.42, 0.27, 0.36)},
			{at = Vector3(-100, 60, -330), size = Vector2(3000, 330), tint = Color(0.36, 0.41, 0.47, 0.4)},
			{kind = 1, at = Vector3(480, -30, 210), size = Vector2(600, 290), tint = Color(1.0, 0.42, 0.12, 0.5)},
			{kind = 1, at = Vector3(-480, 40, 300), size = Vector2(420, 240), tint = Color(1.0, 0.42, 0.12, 0.36)},
			{kind = 1, at = Vector3(60, 50, 425), size = Vector2(380, 200), tint = Color(1.0, 0.45, 0.14, 0.36)},
			{kind = 2, at = Vector3(-330, 655, -250), size = Vector2(330, 84), tint = Color(0.2, 0.235, 0.3, 0.96)},
			{kind = 2, at = Vector3(-110, 625, -40), size = Vector2(230, 66), tint = Color(0.23, 0.26, 0.32, 0.94)},
			{kind = 2, at = Vector3(-240, 690, -260), size = Vector2(760, 150), tint = Color(0.12, 0.15, 0.2, 0.96)}],
		motes = [
			{at = Vector3(300, 100, -2100), spread = Vector3(330, 300, 60), many = 90, size = 1.5, rise = 1.1, tint = Color(1.0, 0.5, 0.16)},
			{at = Vector3(-60, 30, -900), spread = Vector3(420, 200, 200), many = 36, size = 0.34, rise = 0.3, tint = Color(0.05, 0.045, 0.05)},
			{at = Vector3(0, 0, -40), spread = Vector3(26, 16, 24), many = 46, size = 0.035, rise = 0.2, tint = Color(0.07, 0.065, 0.07)}],
		land = {blight = 1330.0, farm_from = 99999.0, wild = 1.0, shine = Color(0.17, 0.2, 0.24)}, air = {haze_range = 9500.0, smog = 0.34, wear = 1.0, smog_high = 45.0, shaft_wide = 300.0, gloom = 0.6, rim = 0.85, fore = 0.0, beam_power = 1.22, embers = 1.7, gloom_reach = 1650.0, ridge_sun = 0.75},
		sky = {stain = Vector4(-4, 24, 9, 46), bank = Vector4(8, 13.5, 4.0, 20), glow_at = Vector2(-9, 6), cover = 0.72, storm = 0.95},
		from = [Vector3(-1.25, 1.0, 3.3), Vector3(-1.25, 0.97, 0.3)],
		birds = [[Vector3(95, 400, -1900), 95.0, 11, 9.0]],
		things = RIDGE},
	# The same place through a longer lens: the wall and the lower wards.
	"low": {at = Vector3(-330, -75, -2350), eye = Vector3(0.2, 3.7, 19), look = Vector3(-20, 150, -2350), fov = 15.0, lip = 7.0, fall = 900.0, slope = 620.0, valley = 1000.0,
		road = Vector2(-2.6, 60), river = Vector2(1700, -900), bend = 60.0, boys = [Vector3(-1.9, 0, -1.8), Vector3(-0.65, 0, -1.4)], boy_tone = Color(0.95, 0.95, 0.95), key = 0.8, carts_from = 260.0, path = -1.6, grass = 420, spread = 1.7, ruins = true,
		veils = [
			{ring = 1.17, arc = Vector2(0.2, 2.95), foot = -22.0, tall = 62.0, tint = Color(0.36, 0.3, 0.23, 0.5)},
			{ring = 0.9, arc = Vector2(-0.4, 3.55), foot = 4.0, tall = 190.0, tint = Color(0.46, 0.34, 0.17, 0.2)},
			{ring = 0.755, arc = Vector2(-0.3, 3.45), foot = 40.0, tall = 200.0, tint = Color(0.47, 0.36, 0.2, 0.36)},
			{ring = 0.565, arc = Vector2(-0.2, 3.35), foot = 130.0, tall = 190.0, tint = Color(0.5, 0.42, 0.27, 0.36)},
			{at = Vector3(-100, 60, -330), size = Vector2(3000, 330), tint = Color(0.36, 0.41, 0.47, 0.4)},
			{kind = 1, at = Vector3(480, -30, 210), size = Vector2(600, 290), tint = Color(1.0, 0.42, 0.12, 0.5)},
			{kind = 1, at = Vector3(-480, 40, 300), size = Vector2(420, 240), tint = Color(1.0, 0.42, 0.12, 0.36)},
			{kind = 1, at = Vector3(60, 50, 425), size = Vector2(380, 200), tint = Color(1.0, 0.45, 0.14, 0.36)},
			{kind = 2, at = Vector3(-330, 655, -250), size = Vector2(330, 84), tint = Color(0.2, 0.235, 0.3, 0.96)},
			{kind = 2, at = Vector3(-110, 625, -40), size = Vector2(230, 66), tint = Color(0.23, 0.26, 0.32, 0.94)},
			{kind = 2, at = Vector3(-240, 690, -260), size = Vector2(760, 150), tint = Color(0.12, 0.15, 0.2, 0.96)}],
		motes = [
			{at = Vector3(300, 100, -2100), spread = Vector3(330, 300, 60), many = 90, size = 1.5, rise = 1.1, tint = Color(1.0, 0.5, 0.16)},
			{at = Vector3(-60, 30, -900), spread = Vector3(420, 200, 200), many = 36, size = 0.34, rise = 0.3, tint = Color(0.05, 0.045, 0.05)},
			{at = Vector3(0, 0, -40), spread = Vector3(26, 16, 24), many = 46, size = 0.035, rise = 0.2, tint = Color(0.07, 0.065, 0.07)}],
		land = {blight = 1330.0, farm_from = 99999.0, wild = 1.0, shine = Color(0.17, 0.2, 0.24)}, air = {haze_range = 9500.0, smog = 0.34, wear = 1.0, smog_high = 45.0, shaft_wide = 300.0, gloom = 0.6, rim = 0.85, fore = 0.0, beam_power = 1.22, embers = 1.7, gloom_reach = 1650.0, ridge_sun = 0.75},
		sky = {stain = Vector4(-4, 24, 9, 46), bank = Vector4(8, 13.5, 4.0, 20), glow_at = Vector2(-9, 6), cover = 0.72, storm = 0.95},
		birds = [[Vector3(95, 400, -1900), 95.0, 11, 9.0]],
		things = RIDGE},
	"bare": {at = Vector3(-330, -75, -2350), eye = Vector3(0.2, 3.7, 19), look = Vector3(30, 166, -2350), fov = 31.0, lip = 7.0, fall = 900.0, slope = 620.0, valley = 1000.0,
		road = Vector2(-2.6, 60), river = Vector2(1700, -900), bend = 60.0, boys = [Vector3(-1.9, 0, -1.8), Vector3(-0.65, 0, -1.4)], boy_tone = Color(0.95, 0.95, 0.95), key = 0.8, carts_from = 260.0, path = -1.6, grass = 420, spread = 1.7, ruins = true,
		land = {blight = 1330.0, farm_from = 99999.0, wild = 1.0, shine = Color(0.17, 0.2, 0.24)}, air = {haze_range = 9500.0, smog = 0.34, wear = 1.0, smog_high = 45.0, shaft_wide = 300.0, gloom = 0.6, rim = 0.85, fore = 0.0, beam_power = 1.22, embers = 1.7, gloom_reach = 1650.0, ridge_sun = 0.75},
		sky = {stain = Vector4(-4, 24, 9, 46), bank = Vector4(8, 13.5, 4.0, 20), glow_at = Vector2(-9, 6), cover = 0.72, storm = 0.95},
		birds = [[Vector3(95, 400, -1900), 95.0, 11, 9.0]],
		things = RIDGE},
	# The same city from the south-west, higher up, to show how it sits on the hill.
	"side": {at = Vector3(0, -120, -1950), eye = Vector3(900, 420, -380), look = Vector3(-60, 60, -1950), fov = 40.0, lip = -400.0, fall = 900.0, valley = 1300.0,
		road = Vector2(0.4, 60), river = Vector2(1700, -900), bend = 60.0, boys = [Vector3(-1.5, 0, 2.6), Vector3(-0.3, 0, 3.0)], grass = 0, ruins = true,
		land = {blight = 1180.0, farm_from = 99999.0}, air = {haze_range = 9500.0, smog = 0.5, wear = 1.0, smog_high = 45.0, gloom = 0.6, rim = 0.85, fore = 0.45, beam_power = 1.22, embers = 1.7, gloom_reach = 1650.0},
		sky = {stain = Vector4(4, 24, 9, 46), cover = 0.72, storm = 0.95}},
}


## The names of the two boys' sprites, from left to right. The text box looks for the one who speaks by name.
const SPEAKERS := ["The Player", "The Friend"]

## The move that opens the view, in seconds. It starts low behind the boys and draws back and up until the crown stands clear.
## The talk runs meanwhile.
const LENGTH := 19.0
## Seconds the last framing stands before the view counts as arrived.
const STAND := 0.5

static func move(shot: Dictionary, seconds: float) -> Transform3D:
	var t := clampf((seconds - 0.35) / (LENGTH - 0.9), 0.0, 1.0)
	t = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
	var a: Vector3 = shot.from[0]
	var b: Vector3 = shot.eye
	# Draw back by ratio, so the boys shrink at an even rate.
	var boys: float = shot.boys[0].z
	var far := (a.z - boys) * pow((b.z - boys) / (a.z - boys), t)
	var k := (far + boys - a.z) / (b.z - a.z)
	var way: Vector3 = (shot.from[1] - a).normalized().slerp((shot.look - b).normalized(), t)
	return Transform3D(Basis.looking_at(way), a.lerp(b, k))


## The same move for an AnimationPlayer beside a node named Camera.
static func arrive(shot: Dictionary) -> Animation:
	var path := Animation.new()
	path.length = LENGTH + STAND
	var at := path.add_track(Animation.TYPE_POSITION_3D)
	var turn := path.add_track(Animation.TYPE_ROTATION_3D)
	for k in [at, turn]:
		path.track_set_path(k, "Camera")
	for k in int(LENGTH * 15) + 1:
		var place := move(shot, k / 15.0)
		path.position_track_insert_key(at, k / 15.0, place.origin)
		path.rotation_track_insert_key(turn, k / 15.0, place.basis.get_rotation_quaternion())
	return path
