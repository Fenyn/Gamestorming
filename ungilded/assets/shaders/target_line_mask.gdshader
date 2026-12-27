// Marks what a thing covers on screen, so that target_line_mesh.gdshader, its next pass, draws the line
// outside it only. Draws nothing itself.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 2;

void fragment() {
	ALPHA = 0.0;
}
