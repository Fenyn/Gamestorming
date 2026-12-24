shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
uniform vec4 body_color : source_color = vec4(0.035, 0.4, 0.64, 1.0);
uniform vec4 foam_color : source_color = vec4(0.65, 0.88, 0.95, 1.0);
uniform float age : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float wave = sin(UV.y * 19.0 - age * 6.0) * 0.035;
	float edge = smoothstep(0.0, 0.10, UV.x + wave) * (1.0 - smoothstep(0.90, 1.0, UV.x + wave));
	float grain = 0.5 + sin(UV.x * 21.0 + sin(UV.y * 27.0)) * 0.22 + sin(UV.y * 38.0 - age * 8.0) * 0.2;
	float erosion = smoothstep(0.38, 1.0, age);
	float body = smoothstep(erosion - 0.10, erosion + 0.10, grain);
	float crest = pow(0.5 + 0.5 * sin(UV.y * 20.0 - age * 9.0 + sin(UV.x * 5.0)), 12.0);
	float side_value = smoothstep(0.04, 0.3, UV.x) * (1.0 - smoothstep(0.72, 0.96, UV.x));
	vec3 water = body_color.rgb * mix(0.28, 1.0, side_value);
	ALBEDO = mix(water, foam_color.rgb, crest * 0.72);
	EMISSION = foam_color.rgb * crest * 0.2;
	float tip = 1.0 - smoothstep(0.88, 1.0, UV.y);
	ALPHA = edge * tip * body * body_color.a;
}
