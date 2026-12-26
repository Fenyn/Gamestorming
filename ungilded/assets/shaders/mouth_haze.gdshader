shader_type spatial;
// Daylight lying on the ground at the open side of a hall. It is gone when the camera looks in from outside.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 light : source_color = vec4(0.93, 0.95, 0.88, 1.0);

void fragment() {
	float inside = smoothstep(-0.05, 0.1, INV_VIEW_MATRIX[2].x);
	ALBEDO = light.rgb;
	ALPHA = light.a * inside * mix(1.0, 0.0, smoothstep(0.0, 1.0, UV.x));
}
