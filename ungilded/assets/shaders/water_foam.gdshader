shader_type spatial;
// Foam on the water under a fall: thick at the fall, breaking into flecks that drift away from it.
render_mode blend_mix, cull_back, depth_draw_never, diffuse_lambert, specular_disabled, shadows_disabled;

uniform vec2 size = vec2(6.0, 1.5);
uniform vec3 foam : source_color = vec3(0.74, 0.9, 0.86);
uniform float strength = 1.0;
uniform float pixels = 32.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = floor(UV * size * pixels) / pixels;
	float away = at.y / size.y;
	float drift = noise(vec2(at.x * 5.0, at.y * 5.0 - TIME * 1.1)) * 0.6 + noise(vec2(at.x * 12.0 + TIME * 0.3, at.y * 11.0 - TIME * 1.7)) * 0.4;
	float edge = min(1.0, min(UV.x, 1.0 - UV.x) * size.x * 2.5);
	float thick = step(0.28 + away * 0.62, drift * (0.55 + 0.45 * edge));
	ALBEDO = foam;
	EMISSION = foam * 0.05;
	ALPHA = thick * strength * mix(0.95, 0.5, away);
	ROUGHNESS = 0.8;
}
