shader_type spatial;
// A sheet of falling water: long streaks that speed up on the way down, whiter toward the foot, snapped to the game's pixel size.
render_mode blend_mix, cull_back, depth_draw_never, diffuse_lambert, specular_disabled, shadows_disabled;

uniform vec2 size = vec2(6.0, 3.0);
uniform vec3 water : source_color = vec3(0.13, 0.34, 0.33);
uniform vec3 foam : source_color = vec3(0.74, 0.9, 0.86);
uniform float speed = 2.6;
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
	float down = at.y / size.y;
	float run = pow(at.y + 0.25, 0.8);
	float wide = noise(vec2(at.x * 4.0, run * 0.9 - TIME * speed * 0.6));
	float thin = noise(vec2(at.x * 13.0 + 7.0, run * 1.5 - TIME * speed));
	float streak = step(0.6, wide * 0.5 + thin * 0.55 + down * 0.06);
	float bright = step(0.74, wide * 0.4 + thin * 0.62 + down * 0.1);
	float foot = step(1.0 - 0.22 * noise(vec2(at.x * 6.0, TIME * 3.0)), down + 0.04);
	vec3 color = mix(water, mix(water, foam, 0.45), streak);
	color = mix(color, foam, max(bright, foot));
	ALBEDO = color;
	EMISSION = color * 0.07;
	ALPHA = mix(0.82, 1.0, max(streak, foot));
	ROUGHNESS = 0.6;
}
