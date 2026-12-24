shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.43, 0.48, 0.19, 1.0);
uniform float age : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float vein = 1.0 - smoothstep(0.025, 0.10, across);
	float grain = sin(UV.x * 83.0 + sin(UV.y * 19.0)) * sin(UV.y * 41.0);
	float edge = smoothstep(0.73, 0.99, across);
	vec3 body = tint.rgb * (0.78 + grain * 0.12);
	ALBEDO = mix(body, vec3(0.065, 0.055, 0.018), max(edge, vein * 0.50));
	EMISSION = tint.rgb * 0.07;
	float erosion = smoothstep(age * 1.24 - 0.14, age * 1.24 + 0.12,
		1.0 - UV.x * 0.33 + grain * 0.18);
	ALPHA = tint.a * erosion * (1.0 - smoothstep(0.62, 1.0, age));
}
