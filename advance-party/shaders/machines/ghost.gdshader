// Blueprint hologram. It writes stencil 1 where it draws, so ghost_outline.gdshader, its next pass,
// lines only the outside of the shape every blueprint makes together.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
stencil_mode write, compare_always, 1;

#include "res://shaders/machines/ghost_fill.gdshaderinc"

void fragment() {
	vec4 look = ghost_look((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, NORMAL, VIEW, INV_VIEW_MATRIX, TIME);
	ALBEDO = look.rgb;
	ALPHA = look.a;
}
