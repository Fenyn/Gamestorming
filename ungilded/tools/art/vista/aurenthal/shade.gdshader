// A soft dark patch where something meets the ground.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.006, 0.007, 0.009);
	ALPHA = 0.74 * (1.0 - smoothstep(0.35, 1.0, d));
}
