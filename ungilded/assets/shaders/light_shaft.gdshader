shader_type spatial;
// Dust in a shaft of daylight: brightest along its middle, gone at the top and just above the floor.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.74, 0.86, 0.92);
uniform float strength = 0.07;

void fragment() {
	float facing = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float along = smoothstep(0.0, 0.45, UV.y * 2.0) * (1.0 - smoothstep(0.75, 1.0, UV.y * 2.0));
	ALBEDO = beam_color;
	ALPHA = strength * facing * along;
}
