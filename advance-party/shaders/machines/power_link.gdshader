// A link between two power poles: a line on the ground from one pole's centre to the other's,
// thinner than a reach ring's edge, in the same look (power_look.gdshaderinc). Drawn on a strip laid
// from one centre to the other (model x from -0.5 to 0.5) with model z across it in metres, so the
// line ends square on the two centres. The strip is INSTANCE_CUSTOM.x metres wide, or wider where
// the view needs more room for the line's least width in pixels, as on ground seen edge on.
// It draws after the rings' wash and before their edge, so a ring's edge runs on over a link.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/machines/power_look.gdshaderinc"

uniform float link_m = 0.04;
uniform float link_px = 1.5;
// The least half width of the strip on screen, in pixels on a 1080-line screen: room for the
// line's half band and a pixel of fade.
uniform float strip_px = 4.0;

varying float v_across;

void vertex() {
	vec3 axis = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, 0.0, 1.0)).xyz;
	vec3 at = (VIEW_MATRIX * vec4(axis, 1.0)).xyz;
	vec3 across = normalize(mat3(VIEW_MATRIX) * MODEL_MATRIX[2].xyz);
	bool ortho = PROJECTION_MATRIX[3][3] != 0.0;
	vec3 ray = ortho ? vec3(0.0, 0.0, -1.0) : normalize(at);
	float seen = max(length(across - dot(across, ray) * ray), 0.05);
	float depth = ortho ? 1.0 : max(-at.z, 0.05);
	float m_per_px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float half_width = max(INSTANCE_CUSTOM.x * 0.5, strip_px * VIEWPORT_SIZE.y / 1080.0 * m_per_px / seen);
	VERTEX.z = sign(VERTEX.z) * half_width;
	v_across = VERTEX.z;
}

void fragment() {
	float aa = max(fwidth(v_across), 0.00001);
	float scale = VIEWPORT_SIZE.y / 1080.0;
	float from_axis = abs(v_across);
	if (from_axis > power_half_band(link_m, link_px, aa, scale) + aa) {
		discard;
	}
	vec4 line = power_line(from_axis, link_m, link_px, aa, scale);
	ALBEDO = line.rgb;
	ALPHA = line.a;
}
