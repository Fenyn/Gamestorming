// One mote: a small flat square that faces the camera and adds its light. The particle shader gives its colour and size.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A mote near the lens: a pale square in a paler one.
uniform bool near_lens = false;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float shade = near_lens ? (max(q.x, q.y) < 0.5 ? 1.0 : (q.x + q.y < 1.5 ? 0.45 : 0.0)) : 1.0;
	ALBEDO = COLOR.rgb * shade;
}
