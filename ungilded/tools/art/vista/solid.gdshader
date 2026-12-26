// Flat-coloured faces far away: lit, greyed by the city's smog near it, then lost in the haze of distance.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec3 city;
uniform float smog_radius = 400.0;
uniform float smog_top = 100.0;
uniform float smog = 0.7;
uniform vec3 smog_colour : source_color = vec3(0.36, 0.33, 0.32);
uniform float haze_range = 3000.0;
uniform vec3 haze_colour : source_color = vec3(0.69, 0.8, 0.89);

uniform bool land = false;
uniform vec2 road[16];
uniform vec2 stream[6];
uniform vec2 pond;
uniform vec4 greens[8] : source_color;
uniform vec4 earth : source_color;
uniform vec4 water : source_color;

varying vec3 at;
varying vec3 face;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / max(dot(d, d), 0.001), 0.0, 1.0));
}

vec3 ground(vec2 p, float d) {
	// Broad steps of green, coarser with distance.
	float n = soft(p / 9.0) * 0.35 + soft(p / 46.0) * 0.4 + soft(p / 190.0) * 0.45;
	int step = clamp(int(floor(n * 5.2)) + 2, 3, 6);
	vec3 c = greens[step].rgb;
	float wob = (soft(p / 5.0) - 0.5) * 2.2;
	float r = 1e9, s = 1e9;
	for (int i = 0; i < 15; i++) r = min(r, line(p, road[i], road[i + 1]));
	for (int i = 0; i < 5; i++) s = min(s, line(p, stream[i], stream[i + 1]));
	float wide = 1.7 + d * 0.0045;
	if (s + wob < 5.0 || length((p - pond) * vec2(1.0, 0.75)) + wob < 26.0) c = water.rgb;
	if (r + wob * 0.5 < wide) c = earth.rgb * (soft(p / 2.0) > 0.5 ? 1.0 : 0.88);
	return c;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = distance(at, CAMERA_POSITION_WORLD);
	vec3 c = land ? ground(at.xz, d) : COLOR.rgb;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float near = 1.0 - smoothstep(smog_radius * 0.55, smog_radius, distance(at.xz, city.xz));
	float low = exp(-max(at.y - city.y - smog_top * 0.6, 0.0) / (smog_top * 0.25));
	float grey = smog * near * low;
	float haze = 1.0 - exp(-d / haze_range);
	ALBEDO = c * (1.0 - grey) * (1.0 - haze);
	EMISSION = mix(smog_colour * grey * 0.8, haze_colour, haze);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
