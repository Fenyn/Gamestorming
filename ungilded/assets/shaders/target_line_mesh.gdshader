// The light round a thing the interact key works on: the thing's own shape grown by a few screen pixels.
// ShellMesh gives it normals that join at every corner, so the line has no gaps. Each pixel is drawn once,
// and someone who stands in front covers it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 2;

uniform vec4 line_color : source_color = vec4(0.980392, 0.768627, 0.341176, 0.6);
// Width of the line on a screen 1080 pixels high.
uniform float line_pixels = 2.2;
// Metres the line comes to the camera, so the wall a thing hangs on does not hide it.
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
	ALBEDO = line_color.rgb;
	ALPHA = line_color.a * shown;
}
