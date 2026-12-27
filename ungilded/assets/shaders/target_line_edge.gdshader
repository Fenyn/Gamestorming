// A thin dark edge outside the light of target_line_mesh.gdshader, whose next pass this is, for pale ground.
// The light has marked its own pixels, so the edge is drawn outside them only.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 2;

uniform vec4 edge_color : source_color = vec4(0.06, 0.045, 0.03, 0.0);
// The light and the edge together, on a screen 1080 pixels high.
uniform float line_pixels = 3.6;
uniform float toward_camera = 0.12;
uniform float shown : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 facing = MODELVIEW_NORMAL_MATRIX * NORMAL;
	at *= max(1.0 - toward_camera / max(length(at), 0.001), 0.0);
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
	vec2 way = vec2(PROJECTION_MATRIX[0][0] * facing.x, PROJECTION_MATRIX[1][1] * facing.y) * VIEWPORT_SIZE;
	float far = length(way);
	if (far > 0.0001) {
		POSITION.xy += way / far * line_pixels * (VIEWPORT_SIZE.y / 1080.0) * 2.0 / VIEWPORT_SIZE * POSITION.w;
	}
}

void fragment() {
	ALBEDO = edge_color.rgb;
	ALPHA = edge_color.a * shown;
}
