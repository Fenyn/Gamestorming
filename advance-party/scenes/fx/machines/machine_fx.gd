extends Node3D
## The effects of one machine, on its scene's Fx node. The effect scenes that
## tools/fx/build_machine_fx.gd writes tag their nodes with an `fx_role`; the entity view drives
## them through drive, build_line and pulse:
##   work    particles that emit while the machine works, their amount scaled by the rate
##   cycle   a one-shot burst each time the machine finishes a cycle
##   lit     a mesh lit like the machine's lamp (instance uniforms level, power, phase)
##   strip   a lit mesh whose `fill` follows the cycle's progress
##   light   a light whose energy follows level and power
##   build   sparks along the rising build line
##   pulse   a one-shot burst and a fading light, on pulse()

## Seconds the working rate takes to ease from 0 to 1.
const EASE_SECONDS: float = 0.5
const PULSE_SECONDS: float = 1.4

## Times pulse() has run, and times the cycle burst has fired.
var pulses: int = 0
var bursts: int = 0
## The working rate as shown now, easing toward the last drive() target.
var rate: float = 0.0

var _target: float = 0.0
var _progress: float = 0.0
var _level: float = 0.0
var _power: float = 1.0
var _work: Array[GPUParticles3D] = []
var _cycle: Array[GPUParticles3D] = []
var _lit: Array[GeometryInstance3D] = []
var _strips: Array[GeometryInstance3D] = []
var _lights: Array[Light3D] = []
var _light_energy: Array[float] = []
var _build: Array[GPUParticles3D] = []
var _pulse: Array[GPUParticles3D] = []
var _pulse_lights: Array[Light3D] = []
var _pulse_energy: Array[float] = []
var _pulse_left: float = 0.0
var _collected: bool = false


## The view drives this before it enters the tree, so the parts are found on first use.
func _ensure() -> void:
	if _collected:
		return
	_collected = true
	_collect(self)


func _ready() -> void:
	_ensure()
	set_process(not is_equal_approx(rate, _target) or _pulse_left > 0.0)


func _collect(n: Node) -> void:
	for c: Node in n.get_children():
		var role: String = str(c.get_meta(&"fx_role", ""))
		match role:
			"work":
				_work.append(c as GPUParticles3D)
			"cycle":
				_cycle.append(c as GPUParticles3D)
			"lit":
				_lit.append(c as GeometryInstance3D)
			"strip":
				_strips.append(c as GeometryInstance3D)
			"light":
				var l: Light3D = c as Light3D
				_lights.append(l)
				_light_energy.append(l.light_energy)
				l.light_energy = 0.0
				l.visible = false
			"build":
				_build.append(c as GPUParticles3D)
			"pulse":
				if c is Light3D:
					var pl: Light3D = c as Light3D
					_pulse_lights.append(pl)
					_pulse_energy.append(pl.light_energy)
					pl.visible = false
				else:
					_pulse.append(c as GPUParticles3D)
		_collect(c)


## Each tick from the entity view. `target` is how hard the machine works now (0 idle, its
## satisfaction while working), `progress` its cycle (0..1); `level`, `power` and `phase` are what
## its lit parts show (see machine_glow.gdshader).
func drive(target: float, progress: float, level: float, power: float, phase: float) -> void:
	_ensure()
	target = clampf(target, 0.0, 1.0)
	if progress + 0.5 < _progress and _target > 0.0 and not _cycle.is_empty():
		bursts += 1
		for p: GPUParticles3D in _cycle:
			p.amount_ratio = maxf(_target, 0.2)
			p.restart()
	_progress = progress
	_level = level
	_power = power
	for g: GeometryInstance3D in _lit:
		g.set_instance_shader_parameter(&"level", level)
		g.set_instance_shader_parameter(&"power", power)
		g.set_instance_shader_parameter(&"phase", phase)
	for g: GeometryInstance3D in _strips:
		g.set_instance_shader_parameter(&"level", level)
		g.set_instance_shader_parameter(&"power", power)
		g.set_instance_shader_parameter(&"phase", phase)
		g.set_instance_shader_parameter(&"fill", progress if target > 0.0 else 0.0)
	for i: int in range(_lights.size()):
		var e: float = _light_energy[i] * level * clampf(power, 0.0, 1.0)
		_lights[i].light_energy = e
		_lights[i].visible = e > 0.001
	if not is_equal_approx(target, _target):
		_target = target
		set_process(true)


## While a machine builds: sparks along the line at `height` metres above the scene's origin.
func build_line(height: float, on: bool) -> void:
	_ensure()
	for p: GPUParticles3D in _build:
		p.position.y = height
		p.emitting = on


## One flash and ring, as when a lab finishes its research.
func pulse() -> void:
	_ensure()
	pulses += 1
	for p: GPUParticles3D in _pulse:
		p.restart()
	for l: Light3D in _pulse_lights:
		l.visible = true
	_pulse_left = PULSE_SECONDS
	set_process(true)


## Shows or hides every effect; hidden, nothing emits.
func set_enabled(on: bool) -> void:
	_ensure()
	visible = on
	if on:
		return
	_target = 0.0
	rate = 0.0
	_pulse_left = 0.0
	for p: GPUParticles3D in _work + _cycle + _build + _pulse:
		p.emitting = false
	for l: Light3D in _lights + _pulse_lights:
		l.visible = false
	set_process(false)


## True while any working particles are emitting.
func is_emitting() -> bool:
	_ensure()
	for p: GPUParticles3D in _work + _cycle:
		if p.emitting:
			return true
	return false


## The brightest lit part as the shader scales it before flicker: level times power.
func lit_level() -> float:
	_ensure()
	if _lit.is_empty() and _strips.is_empty() and _lights.is_empty():
		return 0.0
	return _level * clampf(_power, 0.0, 1.0)


func has_working_effect() -> bool:
	_ensure()
	return not (_work.is_empty() and _cycle.is_empty() and _lit.is_empty() and _strips.is_empty() and _lights.is_empty())


func _process(delta: float) -> void:
	rate = move_toward(rate, _target, delta / EASE_SECONDS)
	for p: GPUParticles3D in _work:
		p.amount_ratio = maxf(rate, 0.05)
		p.emitting = rate > 0.01 and _target > 0.0
	if _pulse_left > 0.0:
		_pulse_left = maxf(_pulse_left - delta, 0.0)
		var k: float = _pulse_left / PULSE_SECONDS
		for i: int in range(_pulse_lights.size()):
			_pulse_lights[i].light_energy = _pulse_energy[i] * k * k
			_pulse_lights[i].visible = _pulse_left > 0.0
	if is_equal_approx(rate, _target) and _pulse_left <= 0.0:
		set_process(false)
