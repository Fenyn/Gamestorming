extends SceneTree
## Writes the visor's glass map, assets/ui/visor/visor_glass.res: an Image resource that
## scenes/ui/visor.tscn wraps in an ImageTexture, so no import pass is needed. RGBA8, stretched
## over the screen:
##   R  frost crystal density
##   G  frost growth time: a texel shows once the frost uniform passes it. 0 at the screen
##      edge, 1 at the inner limit, 1 where frost never grows.
##   B  a random value per 2x2 block, for sun glints
##   A  dust film variation
## With mipmaps. Also writes channel previews to scenes/dev/visor/sheets/tex/.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --headless --path advance-party -s res://tools/assets/build_visor_textures.gd

const OUT: String = "res://assets/ui/visor/visor_glass.res"
const PREVIEW_DIR: String = "res://scenes/dev/visor/sheets/tex/"
const W: int = 1024
const H: int = 576
const SEED: int = 61211

## Frost never grows inside this ellipse, in half-screen units (1 touches the mid-edges).
const LIMIT: float = 0.7
const GROWTH_CURVE: float = 0.6
## Mean gap in texels between fern roots along the screen edge.
const ROOT_GAP: float = 22.0
## Extra fern roots placed in each corner.
const CORNER_ROOTS: int = 14
const STARS: int = 200
## Growth time a side barb adds per texel of its own length.
const BARB_G: float = 0.0035

var _dens: PackedFloat32Array = PackedFloat32Array()
var _grow: PackedFloat32Array = PackedFloat32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	var t0: int = Time.get_ticks_msec()
	_rng.seed = SEED
	_dens.resize(W * H)
	_grow.resize(W * H)
	_dens.fill(0.0)
	_grow.fill(2.0)
	_rime()
	_ferns()
	_stars()
	var img: Image = _pack()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	_previews(img)
	# The shader reads a blurred mip for the frost's soft body.
	img.generate_mipmaps()
	var err: int = ResourceSaver.save(img, OUT, ResourceSaver.FLAG_COMPRESS)
	print("visor glass map %s err=%d" % [OUT, err])
	print("built in %d ms" % (Time.get_ticks_msec() - t0))
	quit(0 if err == OK else 1)


## 0 at the screen edge, 1 at the LIMIT ellipse and inside it.
func _g_pos(x: float, y: float) -> float:
	var vx: float = x / float(W) * 2.0 - 1.0
	var vy: float = y / float(H) * 2.0 - 1.0
	var de: float = sqrt(vx * vx + vy * vy)
	if de <= LIMIT:
		return 1.0
	var edge: float = maxf(minf(minf(x, float(W) - x), minf(y, float(H) - y)), 0.0)
	var hx: float = vx * float(W) * 0.5
	var hy: float = vy * float(H) * 0.5
	var to_limit: float = (1.0 - LIMIT / de) * sqrt(hx * hx + hy * hy)
	var share: float = clampf(edge / maxf(edge + to_limit, 0.0001), 0.0, 1.0)
	# Low frost stays a thin crust at the edge; the reach widens toward full frost.
	return pow(share, GROWTH_CURVE)


func _inward(x: float, y: float) -> float:
	return atan2(float(H) * 0.5 - y, float(W) * 0.5 - x)


func _stamp(x: float, y: float, r: float, v: float, g: float) -> void:
	var x0: int = maxi(int(x - r), 0)
	var x1: int = mini(int(x + r) + 1, W - 1)
	var y0: int = maxi(int(y - r), 0)
	var y1: int = mini(int(y + r) + 1, H - 1)
	for py: int in range(y0, y1 + 1):
		var dy: float = float(py) + 0.5 - y
		var row: int = py * W
		for px: int in range(x0, x1 + 1):
			var dx: float = float(px) + 0.5 - x
			var a: float = r - sqrt(dx * dx + dy * dy)
			if a <= 0.0:
				continue
			a = v * minf(a, 1.0)
			var i: int = row + px
			if a > _dens[i]:
				_dens[i] = a
			if a > 0.2 and g < _grow[i]:
				_grow[i] = g


## A grainy crust along the edge that thins inward, under the ferns.
func _rime() -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = SEED
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.09
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var lumps: FastNoiseLite = FastNoiseLite.new()
	lumps.seed = SEED + 1
	lumps.frequency = 0.012
	lumps.fractal_octaves = 3
	for y: int in range(H):
		for x: int in range(W):
			var g: float = _g_pos(float(x) + 0.5, float(y) + 0.5)
			if g >= 0.6:
				continue
			var grain: float = clampf(noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5, 0.0, 1.0)
			var lump: float = lumps.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var reach: float = 0.18 + 0.42 * lump
			if g >= reach:
				continue
			var v: float = (1.0 - g / reach) * (0.18 + 0.5 * grain)
			var i: int = y * W + x
			_dens[i] = v
			_grow[i] = clampf(g * 0.85 + (0.5 - lump) * 0.08, 0.0, 1.0)


func _ferns() -> void:
	var roots: Array[Vector3] = []
	var walk: float = _rng.randf_range(0.0, ROOT_GAP)
	var perimeter: float = 2.0 * float(W + H)
	while walk < perimeter:
		roots.append(_perimeter_point(walk))
		walk += _rng.randf_range(0.4, 1.6) * ROOT_GAP
	for c: int in range(4):
		var cx: float = 0.0 if c % 2 == 0 else float(W)
		var cy: float = 0.0 if c < 2 else float(H)
		for i: int in range(CORNER_ROOTS):
			var along: float = _rng.randf_range(0.0, 1.0)
			along = along * along * 140.0
			var on_x: bool = _rng.randf() < 0.5
			var x: float = absf(cx - along) if on_x else cx
			var y: float = cy if on_x else absf(cy - along * 0.6)
			roots.append(Vector3(clampf(x, 0.5, float(W) - 0.5), clampf(y, 0.5, float(H) - 0.5), 0.0))
	for root: Vector3 in roots:
		var angle: float = _inward(root.x, root.y) + _rng.randfn(0.0, 0.5)
		var speed: float = _rng.randf_range(0.8, 1.2)
		var length: float = _rng.randf_range(25.0, 140.0)
		var barb_max: float = clampf(length * _rng.randf_range(0.2, 0.34), 4.0, 28.0)
		_feather(root.x, root.y, angle, speed, length, barb_max, 1.1, 0.9, 2)


## A straight stem with kinks and dense barbs on both sides that shorten toward the tip, as
## window frost grows. It may fork into a new feather at about 60 degrees.
func _feather(x: float, y: float, angle: float, speed: float, length: float, barb_max: float, width: float, value: float, forks: int) -> void:
	var a: float = angle
	var px: float = x
	var py: float = y
	var travelled: float = 0.0
	var next_barb: float = _rng.randf_range(1.5, 3.0)
	var next_kink: float = _rng.randf_range(12.0, 40.0)
	while travelled < length:
		var gp: float = _g_pos(px, py)
		var g: float = gp * speed
		if gp >= 1.0 or g > 1.0:
			return
		var t: float = travelled / length
		_stamp(px, py, lerpf(width, width * 0.7, t), value * (1.0 - 0.3 * t), g)
		if travelled >= next_barb:
			next_barb += _rng.randf_range(1.8, 3.0)
			var profile: float = pow(1.0 - t, 0.7) * smoothstep(0.0, 0.06, t)
			for side: float in [1.0, -1.0]:
				var len_b: float = barb_max * profile * _rng.randf_range(0.6, 1.0)
				if len_b >= 1.5:
					_barb(px, py, a + side * _rng.randf_range(0.92, 1.12), g, len_b, width * 0.7, value * 0.85)
		if forks > 0 and travelled > 10.0 and _rng.randf() < 0.008:
			var turn: float = 1.05 * (1.0 if _rng.randf() < 0.5 else -1.0)
			_feather(px, py, a + turn, speed * _rng.randf_range(1.0, 1.1), (length - travelled) * _rng.randf_range(0.4, 0.8), barb_max * 0.8, width * 0.9, value * 0.9, forks - 1)
		if travelled >= next_kink:
			next_kink += _rng.randf_range(12.0, 40.0)
			a += _rng.randfn(0.0, 0.2)
		a += _rng.randfn(0.0, 0.012)
		a = lerp_angle(a, _inward(px, py), 0.006)
		px += cos(a)
		py += sin(a)
		travelled += 1.0
		if px < 0.0 or py < 0.0 or px >= float(W) or py >= float(H):
			return


## A straight side barb, with a few short sub-barbs on the longer ones.
func _barb(x: float, y: float, angle: float, g_root: float, length: float, width: float, value: float) -> void:
	var a: float = angle + _rng.randfn(0.0, 0.04)
	var px: float = x
	var py: float = y
	var travelled: float = 0.0
	var next_sub: float = _rng.randf_range(2.0, 3.5) if length > 6.0 else length + 1.0
	var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
	while travelled < length:
		var g: float = g_root + travelled * BARB_G
		if g > 1.0 or _g_pos(px, py) >= 1.0:
			return
		var t: float = travelled / length
		_stamp(px, py, lerpf(width, width * 0.75, t), value * (1.0 - 0.45 * t), g)
		if travelled >= next_sub:
			next_sub += _rng.randf_range(2.0, 3.5)
			var sub_len: float = _rng.randf_range(1.0, 3.0) * (1.0 - t)
			var sa: float = a + side * 1.05
			for s: int in range(int(sub_len) + 1):
				_stamp(px + cos(sa) * float(s), py + sin(sa) * float(s), width * 0.8, value * 0.6, g + float(s) * BARB_G)
			side = -side
		px += cos(a)
		py += sin(a)
		travelled += 1.0


## A point `walk` texels along the screen edge, clockwise from the top-left corner.
func _perimeter_point(walk: float) -> Vector3:
	var w: float = float(W)
	var h: float = float(H)
	if walk < w:
		return Vector3(walk, 0.5, 0.0)
	walk -= w
	if walk < h:
		return Vector3(w - 0.5, walk, 0.0)
	walk -= h
	if walk < w:
		return Vector3(w - walk, h - 0.5, 0.0)
	walk -= w
	return Vector3(0.5, h - walk, 0.0)


## Small six-armed crystals scattered through the frost zone, thicker toward the edge.
func _stars() -> void:
	var placed: int = 0
	var tries: int = 0
	while placed < STARS and tries < STARS * 40:
		tries += 1
		var x: float = _rng.randf_range(2.0, float(W) - 2.0)
		var y: float = _rng.randf_range(2.0, float(H) - 2.0)
		var gp: float = _g_pos(x, y)
		if gp >= 0.95 or _rng.randf() > 1.0 - gp:
			continue
		placed += 1
		var size: float = _rng.randf_range(1.5, 4.0) * (1.0 - 0.5 * gp)
		var turn: float = _rng.randf_range(0.0, TAU)
		var g: float = clampf(gp * _rng.randf_range(0.85, 1.1), 0.0, 1.0)
		for arm: int in range(6):
			var a: float = turn + float(arm) * TAU / 6.0
			var steps: int = int(size)
			for s: int in range(steps + 1):
				var f: float = float(s)
				_stamp(x + cos(a) * f, y + sin(a) * f, 0.85, 0.75 * (1.0 - 0.4 * f / maxf(size, 1.0)), g + f * BARB_G)


func _pack() -> Image:
	var film_a: FastNoiseLite = FastNoiseLite.new()
	film_a.seed = SEED + 2
	film_a.frequency = 0.008
	film_a.fractal_octaves = 4
	var film_b: FastNoiseLite = FastNoiseLite.new()
	film_b.seed = SEED + 3
	film_b.frequency = 0.035
	film_b.fractal_octaves = 2
	var blocks: PackedByteArray = PackedByteArray()
	blocks.resize((W / 2) * (H / 2))
	for i: int in range(blocks.size()):
		blocks[i] = _rng.randi_range(0, 255)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(W * H * 4)
	for y: int in range(H):
		for x: int in range(W):
			var i: int = y * W + x
			var d: float = clampf(_dens[i], 0.0, 1.0)
			var g: float = clampf(_grow[i], 0.0, 1.0) if d > 0.0 else 1.0
			var fa: float = film_a.get_noise_2d(float(x), float(y) * 1.6) * 0.5 + 0.5
			var fb: float = film_b.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var film: float = clampf(fa * 0.75 + fb * 0.25, 0.0, 1.0)
			var o: int = i * 4
			bytes[o] = int(round(d * 255.0))
			bytes[o + 1] = int(round(g * 255.0))
			bytes[o + 2] = blocks[(y / 2) * (W / 2) + x / 2]
			bytes[o + 3] = int(round(film * 255.0))
	return Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, bytes)


## Frost at 0.3, 0.6 and 1 on black, and the growth-time and film channels, for a look by eye.
func _previews(img: Image) -> void:
	var dir: String = ProjectSettings.globalize_path(PREVIEW_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var levels: Array[float] = [0.3, 0.6, 1.0]
	var tw: int = 620
	var th: int = 349
	var sheet: Image = Image.create_empty(tw * 3, th * 2, false, Image.FORMAT_RGB8)
	for k: int in range(3):
		var f: float = levels[k]
		var one: Image = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
		for y: int in range(H):
			for x: int in range(W):
				var c: Color = img.get_pixel(x, y)
				var v: float = c.r * smoothstep(c.g, c.g + 0.05, f)
				one.set_pixel(x, y, Color(v, v, v))
		one.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(one, Rect2i(0, 0, tw, th), Vector2i(k * tw, 0))
	for k: int in range(3):
		var one: Image = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
		for y: int in range(H):
			for x: int in range(W):
				var c: Color = img.get_pixel(x, y)
				var v: float = c.g if k == 0 else (c.a if k == 1 else c.r)
				one.set_pixel(x, y, Color(v, v, v))
		one.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(one, Rect2i(0, 0, tw, th), Vector2i(k * tw, th))
	sheet.save_png(dir.path_join("glass_map.png"))
	var crop: Image = img.get_region(Rect2i(0, 0, 512, 288))
	var crop_rgb: Image = Image.create_empty(512, 288, false, Image.FORMAT_RGB8)
	for y: int in range(288):
		for x: int in range(512):
			var c: Color = crop.get_pixel(x, y)
			crop_rgb.set_pixel(x, y, Color(c.r, c.r, c.r))
	crop_rgb.resize(1024, 576, Image.INTERPOLATE_NEAREST)
	crop_rgb.save_png(dir.path_join("corner_x2.png"))
	print("previews in ", dir)
