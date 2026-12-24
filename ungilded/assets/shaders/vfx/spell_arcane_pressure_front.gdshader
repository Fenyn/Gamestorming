shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float age = 0.0;

void fragment() {
	float edge = abs(UV.y - 0.5);
	float end_mask = smoothstep(0.0,0.035,UV.x) * (1.0 - smoothstep(0.965,1.0,UV.x));
	float body = 1.0 - smoothstep(0.08,0.33,edge);
	vec3 color = mix(vec3(0.09,0.018,0.055),vec3(0.95,0.44,0.65),body);
	color = mix(color,vec3(1.0,0.82,0.9),(1.0 - smoothstep(0.02,0.07,edge)) * 0.5);
	ALBEDO = color;
	EMISSION = color * body * 0.65;
	ALPHA = end_mask * (1.0 - smoothstep(0.42,0.5,edge)) * (1.0 - smoothstep(0.5,1.0,age));
}
