shader_type spatial;
// A big open fire seen from far off, on a flat card that turns to the camera: tongues, sparks and a thin far haze as in
// ward_far_haze.gdshader. The colours are those of the sewer's fire bowls (brazier_0.png).
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.847, 0.345, 0.047);
uniform vec3 low : source_color = vec3(0.918, 0.427, 0.047);
uniform vec3 mid : source_color = vec3(1.0, 0.565, 0.106);
uniform vec3 high : source_color = vec3(1.0, 0.733, 0.18);
uniform vec3 hot : source_color = vec3(1.0, 0.878, 0.478);
uniform vec3 fog_colour : source_color = vec3(0.13, 0.13, 0.18);
uniform float haze : hint_range(0.0, 0.6) = 0.2;
uniform float shine = 1.25;
/** The card in metres, and pixels a metre. */
uniform vec2 card = vec2(1.5, 2.4);
uniform float pixels = 32.0;
/** Pictures a second. */
uniform float rate = 12.0;
/** Taken from its place, so that no two fires move together. */
varying flat float seed;

float speck(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(speck(i), speck(i + vec2(1, 0)), f.x), mix(speck(i + vec2(0, 1)), speck(i + vec2(1, 1)), f.x), f.y);
}

// How hot one tongue is at p, over 0 inside it. foot: where it starts, wide and tall in metres.
float tongue(vec2 p, float foot, float wide, float tall, float t, float k) {
	tall *= 0.78 + 0.44 * cloud(vec2(t * 1.9 + k, k));
	float q = p.y / tall;
	if (q >= 1.0) return -1.0;
	float sway = (cloud(vec2(p.y * 1.5 - t * 2.1 + k, k + 3.0)) - 0.5) * 0.6 * q + (cloud(vec2(p.y * 3.4 - t * 3.3 + k, k + 9.0)) - 0.5) * 0.22 * q;
	float half_wide = wide * sqrt(1.0 - q) * (0.75 + 0.25 * clamp(p.y / 0.2, 0.0, 1.0));
	float lick = cloud(vec2(p.x * 4.6 + k, p.y * 2.3 - t * 3.4 + k));
	return (1.0 - abs(p.x - foot * (1.0 - 0.3 * q) + sway) / max(half_wide, 0.001)) * 1.05 - (lick - 0.28) * (0.35 + 1.25 * q) - q * 0.12 - smoothstep(0.7, 1.0, q) * 1.05;
}

void vertex() {
	seed = fract(dot(NODE_POSITION_WORLD, vec3(0.173, 0.0, 0.311)));
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec2 to = normalize(eye.xz + vec2(0.0, 0.0001));
	VERTEX = vec3(to.y, 0.0, -to.x) * VERTEX.x + vec3(0.0, VERTEX.y, 0.0) + vec3(to.x, 0.0, to.y) * 0.1;
}

void fragment() {
	vec2 p = (floor(vec2(UV.x - 0.5, 1.0 - UV.y) * card * pixels) + 0.5) / pixels;
	float t = floor(TIME * rate) / rate + seed * 31.0;
	float k = seed * 17.0;
	float heat = max(tongue(p, 0.0, 0.46, 1.5, t, k), max(tongue(p, -0.3, 0.27, 0.95, t * 1.13, k + 5.0), tongue(p, 0.31, 0.26, 0.85, t * 0.93, k + 11.0)));
	float core = heat - p.y * 0.3;
	vec3 paint = core > 0.72 ? hot : core > 0.48 ? high : core > 0.24 ? mid : core > 0.08 ? low : deep;
	bool drawn = heat > 0.0;
	for (int i = 0; i < 6; i++) {
		float n = float(i);
		float age = t * (0.4 + 0.08 * n) + speck(vec2(n + k, 2.0));
		float life = fract(age);
		vec2 at = vec2((speck(vec2(floor(age) + n * 7.0, k)) - 0.5) * 0.7 + (cloud(vec2(life * 3.0 + n, k)) - 0.5) * 0.7 * life, 0.7 + life * 1.65);
		vec2 off = abs(floor((p - at) * pixels) + 0.5);
		if (life < 0.85 && off.x < 1.0 && off.y < (life < 0.5 ? 2.0 : 1.0)) {
			drawn = true;
			paint = life < 0.4 ? high : life < 0.65 ? mid : deep;
		}
	}
	if (!drawn) discard;
	ALBEDO = paint * shine * (1.0 - haze) + fog_colour * haze;
}
