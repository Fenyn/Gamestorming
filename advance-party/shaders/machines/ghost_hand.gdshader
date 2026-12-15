// The build ghost's hologram. It writes stencil 2, not the blueprints' 1, so its outline still
// shows where it stands in front of a blueprint and a blueprint's outline where it stands behind.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
stencil_mode write, compare_always, 2;

#include "res://shaders/machines/ghost_fill.gdshaderinc"

void fragment() {
	vec4 look = ghost_look((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, NORMAL, VIEW, INV_VIEW_MATRIX, TIME);
	ALBEDO = look.rgb;
	ALPHA = look.a;
}
