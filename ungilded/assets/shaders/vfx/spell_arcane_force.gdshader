shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float age = 0.0;
uniform float seed = 0.0;
uniform float lobes = 5.0;
uniform float variation = 0.0;
uniform float opening_start = 0.2;
uniform float opening_end = 0.88;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float spoke = pow(max(0.0, cos(angle * lobes + seed)), 7.0);
	spoke *= 1.0 - variation * (sin(angle + seed) * 0.5 + 0.5);
	float uneven = sin(angle * 3.0 + seed) * 0.07 + sin(angle * 8.0 - seed) * 0.035;
	float boundary = 0.51 + spoke * 0.32 + uneven;
	float edge = radius / boundary;
	float mask = 1.0 - smoothstep(0.94, 1.0, edge);
	float opening = smoothstep(opening_start, opening_end, age) * 0.89;
	mask *= smoothstep(opening - 0.12, opening + 0.06, edge);
	float breaks = sin(angle * 7.0 + seed) * 0.5 + 0.5;
	mask *= 1.0 - smoothstep(0.66, 0.94, age) * smoothstep(0.38, 0.64, breaks);
	float body = 1.0 - smoothstep(0.72, 0.9, edge);
	float facet = step(0.1, sin(angle * lobes + seed));
	vec3 dark = vec3(0.018, 0.014, 0.075);
	vec3 blue = mix(vec3(0.16, 0.19, 0.66), vec3(0.36, 0.43, 1.0), facet);
	float core = (1.0 - smoothstep(0.09, 0.24, abs(p.x) + abs(p.y))) * (1.0 - smoothstep(0.1, 0.4, age));
	vec3 color = mix(dark, blue, body);
	color = mix(color, vec3(0.88, 0.94, 1.0), core);
	ALBEDO = color;
	EMISSION = blue * body * 0.5 + vec3(0.88, 0.94, 1.0) * core * 1.4;
	ALPHA = mask * (1.0 - smoothstep(0.72, 1.0, age));
}
