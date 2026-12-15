extends SceneTree
## Writes the noise beds the sound director plays to res://audio/loops/ as 16-bit mono WAV.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --headless --path advance-party -s tools/assets/build_audio_loops.gd
## Fixed seed, so a rerun writes the same bytes. Each loop is filtered noise or whole-cycle sines
## whose filters run two passes round the ring, so the last sample flows into the first. The script
## reports length, peak and the join step for every file and exits 1 when a join is bigger than the
## biggest step inside the file.

const OUT_DIR: String = "res://audio/loops/"
const RATE: int = 44100
## Peak of every file in full scale. The cue table sets the playing level.
const PEAK: float = 0.7
const SEED: int = 20261212

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _failures: int = 0


func _init() -> void:
	_rng.seed = SEED
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_write("wind_thin", _wind_thin(6.0), true)
	_write("wind_full", _wind_full(8.0), true)
	_write("rain", _rain(6.0), true)
	_write("rain_helmet", _rain_helmet(4.0), true)
	_write("machine_hum", _machine_hum(4.0), true)
	_write("suit_hum", _suit_hum(4.0), true)
	_write("heater_hum", _heater_hum(4.0), true)
	_write("suit_breath", _suit_breath(4.0), false)
	print("LOOPS RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _noise(n: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in range(n):
		out[i] = _rng.randf_range(-1.0, 1.0)
	return out


## One-pole low-pass, run twice round the ring and the second pass kept.
func _lowpass(x: PackedFloat32Array, cutoff_hz: float) -> PackedFloat32Array:
	var a: float = 1.0 - exp(-TAU * cutoff_hz / float(RATE))
	var n: int = x.size()
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(n)
	var state: float = 0.0
	for pass_index: int in range(2):
		for i: int in range(n):
			state += a * (x[i] - state)
			y[i] = state
	return y


func _highpass(x: PackedFloat32Array, cutoff_hz: float) -> PackedFloat32Array:
	var low: PackedFloat32Array = _lowpass(x, cutoff_hz)
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(x.size())
	for i: int in range(x.size()):
		y[i] = x[i] - low[i]
	return y


func _bandpass(x: PackedFloat32Array, centre_hz: float, q: float) -> PackedFloat32Array:
	var f: float = 2.0 * sin(PI * centre_hz / float(RATE))
	var damp: float = 1.0 / q
	var n: int = x.size()
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(n)
	var low: float = 0.0
	var band: float = 0.0
	for pass_index: int in range(2):
		for i: int in range(n):
			low += f * band
			var high: float = x[i] - low - damp * band
			band += f * high
			y[i] = band
	return y


## Gain that swells and fades `cycles` whole times over the loop, between 1 - depth and 1.
func _swell(n: int, cycles: int, phase: float, depth: float) -> PackedFloat32Array:
	var g: PackedFloat32Array = PackedFloat32Array()
	g.resize(n)
	for i: int in range(n):
		var s: float = 0.5 + 0.5 * sin(TAU * float(cycles) * float(i) / float(n) + phase)
		g[i] = 1.0 - depth + depth * s
	return g


func _mul(x: PackedFloat32Array, g: PackedFloat32Array) -> PackedFloat32Array:
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(x.size())
	for i: int in range(x.size()):
		y[i] = x[i] * g[i]
	return y


func _add(a: PackedFloat32Array, b: PackedFloat32Array, wb: float) -> PackedFloat32Array:
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(a.size())
	for i: int in range(a.size()):
		y[i] = a[i] + b[i] * wb
	return y


func _normalised(x: PackedFloat32Array) -> PackedFloat32Array:
	var peak: float = 0.0
	for v: float in x:
		peak = maxf(peak, absf(v))
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(x.size())
	if peak <= 0.0:
		return y
	var k: float = PEAK / peak
	for i: int in range(x.size()):
		y[i] = x[i] * k
	return y


func _wind_thin(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var whistle: PackedFloat32Array = _bandpass(_noise(n), 1500.0, 4.0)
	var hiss: PackedFloat32Array = _highpass(_lowpass(_noise(n), 4000.0), 800.0)
	var mixed: PackedFloat32Array = _add(whistle, hiss, 0.5)
	var gust: PackedFloat32Array = _mul(_swell(n, 2, 0.0, 0.5), _swell(n, 5, 1.3, 0.25))
	return _normalised(_mul(mixed, gust))


func _wind_full(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var rumble: PackedFloat32Array = _lowpass(_lowpass(_noise(n), 350.0), 500.0)
	var body: PackedFloat32Array = _bandpass(_noise(n), 800.0, 1.2)
	var mixed: PackedFloat32Array = _add(rumble, body, 0.6)
	var gust: PackedFloat32Array = _mul(_swell(n, 2, 0.7, 0.55), _swell(n, 7, 0.2, 0.2))
	return _normalised(_mul(mixed, gust))


func _rain(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var hiss: PackedFloat32Array = _lowpass(_highpass(_noise(n), 1800.0), 9000.0)
	var patter: PackedFloat32Array = _bandpass(_noise(n), 3500.0, 0.8)
	var mixed: PackedFloat32Array = _add(hiss, patter, 0.5)
	return _normalised(_mul(mixed, _swell(n, 3, 0.0, 0.2)))


## Sparse drops on the visor: a short damped burst at a random place, wrapping round the ring.
func _rain_helmet(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(n)
	var drops: int = int(seconds * 22.0)
	var burst: int = int(0.012 * RATE)
	for d: int in range(drops):
		var at: int = _rng.randi_range(0, n - 1)
		var amp: float = _rng.randf_range(0.3, 1.0)
		var ring: float = _rng.randf_range(1200.0, 2600.0)
		for k: int in range(burst):
			var env: float = exp(-float(k) / (0.0025 * RATE))
			var v: float = amp * env * (sin(TAU * ring * float(k) / RATE) * 0.7 + _rng.randf_range(-0.3, 0.3))
			y[(at + k) % n] += v
	return _normalised(y)


## Sines on whole cycles of the loop so they close exactly, plus a little low noise.
func _machine_hum(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var hum: PackedFloat32Array = PackedFloat32Array()
	hum.resize(n)
	var partials: Array[Vector2] = [Vector2(60.0, 1.0), Vector2(120.0, 0.6), Vector2(180.0, 0.35), Vector2(240.0, 0.2)]
	for p: Vector2 in partials:
		var cycles: float = round(p.x * seconds)
		for i: int in range(n):
			hum[i] += p.y * sin(TAU * cycles * float(i) / float(n))
	var grit: PackedFloat32Array = _lowpass(_noise(n), 600.0)
	return _normalised(_add(hum, grit, 2.5))


## Low heater hum with a soft hiss over it.
func _heater_hum(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var hum: PackedFloat32Array = PackedFloat32Array()
	hum.resize(n)
	var partials: Array[Vector2] = [Vector2(50.0, 1.0), Vector2(100.0, 0.5), Vector2(150.0, 0.15)]
	for p: Vector2 in partials:
		var cycles: float = round(p.x * seconds)
		for i: int in range(n):
			hum[i] += p.y * sin(TAU * cycles * float(i) / float(n))
	var hiss: PackedFloat32Array = _lowpass(_highpass(_noise(n), 1500.0), 5000.0)
	return _normalised(_add(hum, hiss, 0.9))


func _suit_hum(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var hum: PackedFloat32Array = PackedFloat32Array()
	hum.resize(n)
	var partials: Array[Vector2] = [Vector2(110.0, 1.0), Vector2(220.0, 0.4), Vector2(330.0, 0.15)]
	for p: Vector2 in partials:
		var cycles: float = round(p.x * seconds)
		for i: int in range(n):
			hum[i] += p.y * sin(TAU * cycles * float(i) / float(n))
	var air: PackedFloat32Array = _lowpass(_noise(n), 900.0)
	return _normalised(_add(hum, air, 1.5))


## One breath: an inhale that swells, a short pause, an exhale that fades. Starts and ends silent.
func _suit_breath(seconds: float) -> PackedFloat32Array:
	var n: int = int(seconds * RATE)
	var air: PackedFloat32Array = _bandpass(_noise(n), 700.0, 0.9)
	var env: PackedFloat32Array = PackedFloat32Array()
	env.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var inhale: float = 0.0
		if t < 0.4:
			inhale = pow(sin(PI * t / 0.4), 2.0)
		var exhale: float = 0.0
		if t >= 0.5 and t < 0.95:
			exhale = 0.8 * pow(sin(PI * (t - 0.5) / 0.45), 2.0)
		env[i] = inhale + exhale
	return _normalised(_mul(air, env))


func _write(label: String, samples: PackedFloat32Array, looped: bool) -> void:
	var n: int = samples.size()
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 2)
	var peak_value: int = 0
	var max_step: int = 0
	var previous: int = 0
	var first: int = 0
	var step_sum: float = 0.0
	for i: int in range(n):
		var v: int = clampi(roundi(samples[i] * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, v)
		peak_value = maxi(peak_value, absi(v))
		if i == 0:
			first = v
		else:
			max_step = maxi(max_step, absi(v - previous))
			step_sum += float(absi(v - previous))
		previous = v
	var join_step: int = absi(first - previous)
	var mean_step: float = step_sum / float(n - 1)
	var ok: bool = join_step <= max_step
	if not ok:
		_failures += 1

	var path: String = OUT_DIR + label + ".wav"
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("cannot write " + path)
		_failures += 1
		return
	var smpl_size: int = 60 if looped else 0
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(4 + 24 + 8 + data.size() + (8 + smpl_size if looped else 0))
	f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(RATE)
	f.store_32(RATE * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data.size())
	f.store_buffer(data)
	if looped:
		f.store_buffer("smpl".to_ascii_buffer())
		f.store_32(smpl_size)
		f.store_32(0)
		f.store_32(0)
		f.store_32(int(1.0e9 / float(RATE)))
		f.store_32(60)
		f.store_32(0)
		f.store_32(0)
		f.store_32(0)
		f.store_32(1)
		f.store_32(0)
		f.store_32(0)
		f.store_32(0)
		f.store_32(0)
		f.store_32(n - 1)
		f.store_32(0)
		f.store_32(0)
	f.close()
	print("%s  %s  length %.2f s  peak %.1f dBFS  join step %d  largest step %d  mean step %.1f  %s" % [
		"PASS" if ok else "FAIL", label + ".wav", float(n) / RATE,
		20.0 * log(float(peak_value) / 32767.0) / log(10.0), join_step, max_step, mean_step,
		"looped" if looped else "one-shot"])
