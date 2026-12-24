shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float age = 0.0;

void fragment() {
	float taper = pow(max(0.0, sin(UV.x * 3.14159)), 0.3);
	float edge = abs(UV.y - 0.5) / max(taper, 0.015);
	float mask = 1.0 - smoothstep(0.40, 0.5, edge);
	float middle = 1.0 - smoothstep(0.12, 0.34, edge);
	float travel = 1.0 - pow(1.0 - min(age / 0.33, 1.0), 3.0);
	float glint = (1.0 - smoothstep(0.025, 0.09, abs(UV.x - (0.12 + travel * 0.62)))) * middle;
	vec3 dark = vec3(0.025, 0.045, 0.075);
	vec3 body = vec3(0.48, 0.39, 0.20);
	vec3 color = mix(dark, body, middle);
	color = mix(color, vec3(0.78, 0.84, 0.68), glint * 0.8);
	float release = smoothstep(0.72, 1.0, age);
	float gaps = sin(UV.x * 29.0) * 0.5 + 0.5;
	mask *= 1.0 - smoothstep(1.0 - release, 1.12 - release, gaps);
	ALBEDO = color;
	EMISSION = color * middle * 0.45 + vec3(0.55, 0.72, 0.65) * glint * 0.6;
	ALPHA = mask * (1.0 - release);
}
