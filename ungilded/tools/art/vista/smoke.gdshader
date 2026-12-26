// Smoke that rises from each chimney and leans with one wind. Every ball walks the same path; INSTANCE_CUSTOM is its place on
// the path, its own offset (y, z) and its size. The instance's origin is the chimney's mouth.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform vec3 wind = vec3(1.0, 0.0, -0.15);
uniform float tall = 300.0;
uniform float reach = 700.0;
uniform float seconds = 90.0;
uniform float thick = 0.55;
uniform vec3 fresh : source_color = vec3(0.13, 0.115, 0.115);
uniform vec3 stale : source_color = vec3(0.47, 0.44, 0.44);

varying float age;
varying vec3 up;
varying vec3 at;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

float soft(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	float t = fract(INSTANCE_CUSTOM.x + TIME / seconds);
	float s = pow(t, 1.55);
	float wide = mix(5.0, tall * 0.2, pow(s, 0.75)) * INSTANCE_CUSTOM.w;
	// Hot smoke climbs fast, then the wind has it: a lean that steadies, never a hook.
	vec3 path = vec3(0.0, tall * (1.0 - exp(-3.2 * s)), 0.0) + normalize(wind) * reach * (s * 0.75 + s * s * 0.25);
	path += (vec3(INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.y * INSTANCE_CUSTOM.z) - vec3(0.5, 0.5, 0.25)) * tall * 0.3 * s;
	up = VERTEX;
	VERTEX = VERTEX * wide * vec3(1.0, mix(1.0, 0.6, s), 1.0) + path;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	age = s;
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float body = soft(at / mix(9.0, 42.0, age) - vec3(TIME * 0.05, TIME * 0.09, 0.0));
	float lit = up.y * 0.35 + body * 0.75 - up.x * 0.15;
	// Three broad tones, as painted.
	lit = floor(clamp(lit, 0.0, 0.99) * 3.0) / 2.0;
	ALBEDO = mix(fresh, stale, sqrt(age)) * mix(0.78, 1.25, lit);
	ALPHA = thick * mix(1.5, 0.35, sqrt(age)) * smoothstep(0.0, 0.03, age) * (1.0 - smoothstep(0.72, 1.0, age)) * smoothstep(0.12, 0.75, face - body * 0.35 * age);
}
