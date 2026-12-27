// The air of an old room. Dust, smoke, flames, ivy, cloth and webs all read the same slow draught here.
// scripts/living/RoomAir.cs sets clock and draught. LivingAir math there matches gust() and flame_gutter() here: change both.
// The clock is a uniform and not TIME, so leaves and cloth that move do not make Godot draw the shadow maps again each frame.
uniform float clock = 0.0;
uniform float draught = 1.0;
// Where the room stands. All places in these looks (wicks, lamps, the beam) are the room's own. RoomAir sets it.
uniform vec3 room = vec3(0.0);

// How hard the draught blows at p, 0 to 1. It comes in at the west and takes a second or so to cross.
float gust(vec3 p, float t) {
	float w = t - p.x * 0.8;
	return smoothstep(-0.5, 2.5, sin(w * 0.41) + sin(w * 0.263 + 1.7) + sin(w * 0.117 + 4.1));
}

// How far the draught has carried a light thing at p: a slow swing, never a jump.
vec3 carried(vec3 p, float t) {
	float w = t - p.x * 0.8;
	return vec3(0.92, 0.1, -0.3) * -(cos(w * 0.41) / 0.41 + cos(w * 0.263 + 1.7) / 0.263 + 0.5 * cos(w * 0.117 + 4.1) / 0.117);
}

// Slow turning air. No part depends on its own axis, so motes never bunch up or thin out by it.
vec3 curl(vec3 p, float t) {
	return vec3(
		sin(p.y * 2.3 + t * 0.23) + 0.5 * sin(p.z * 4.1 - t * 0.37 + 1.0) + 0.22 * sin(p.y * 9.0 + t * 0.61),
		sin(p.z * 2.0 + t * 0.19 + 2.0) + 0.5 * sin(p.x * 4.4 + t * 0.31) + 0.22 * sin(p.z * 8.0 - t * 0.53),
		sin(p.x * 2.6 - t * 0.21 + 4.0) + 0.5 * sin(p.y * 3.9 + t * 0.29) + 0.22 * sin(p.x * 8.6 + t * 0.57));
}

float cell(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cell(i), cell(i + vec2(1.0, 0.0)), f.x), mix(cell(i + vec2(0.0, 1.0)), cell(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How far flame number id has guttered at t, 0 to 1. Each flame has its own beat and its moment in it wanders.
float flame_gutter(float id, float t) {
	float every = 17.0 + id * 3.1;
	float turns = t / every + id * 0.37;
	float n = floor(turns);
	float start = 0.1 + 0.6 * fract(n * 0.7548777 + id * 0.5698403);
	float k = (turns - n - start) * every / 2.6;
	if (k <= 0.0 || k >= 1.0) return 0.0;
	return smoothstep(0.0, 0.18, k) * smoothstep(1.0, 0.45, k) * (0.8 + 0.2 * sin(k * 21.0));
}

// How far a flame's axis has moved at t, up from its foot (0) to its tip (1). The flame and its smoke both take it from here, so
// the smoke always starts at the tip. candle: x and z, the foot, the flame's height.
vec3 flame_move(vec4 candle, float id, float t, float up) {
	float g = flame_gutter(id, t);
	float wind = gust(vec3(candle.x, 0.0, 0.0), t) * draught;
	float quick = sin(t * 5.3 + id * 1.7) * 0.6 + sin(t * 8.7 + id * 2.9) * 0.4;
	float tall = 0.07 * quick + 0.05 * sin(t * 1.3 + id) - 0.13 * wind - 0.36 * g;
	float side = wind * (0.33 + 0.08 * quick) + 0.06 * sin(t * 2.3 + id * 2.0) + 0.23 * g * sin(t * 9.0 + id);
	// The thin top third goes along with what is under it.
	up = min(up * 1.55, 1.0);
	return candle.w * vec3(up * up * side, up * tall, up * up * 0.065 * sin(t * 1.9 + id * 3.0));
}
