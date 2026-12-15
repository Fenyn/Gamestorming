// The edge of a pole's reach (power_reach.gdshaderinc), drawn where no ring's wash marked stencil 4.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 4;

#include "res://shaders/machines/power_reach.gdshaderinc"

void fragment() {
	float d = reach_edge(v_from_centre, v_reach);
	float aa = max(fwidth(d), 0.00001);
	float scale = VIEWPORT_SIZE.y / 1080.0;
	if (abs(d) > reach_half_band(aa, scale) + aa) {
		discard;
	}
	vec4 line = power_line(abs(d), line_m, line_px, aa, scale);
	ALBEDO = line.rgb;
	ALPHA = line.a;
}
