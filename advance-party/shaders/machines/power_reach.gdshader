// The wash inside a pole's reach (power_reach.gdshaderinc). It draws only where no ring has drawn
// its wash yet and marks those pixels stencil 4, so overlapping rings wash the ground once and the
// line pass, its next pass, leaves out every edge that runs inside another ring. The wash is lit
// like the ground under it, so it shifts the ground's colour by the same share at dawn, noon and
// under the lamp at night.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
stencil_mode read, write, compare_not_equal, 4;

#include "res://shaders/machines/power_reach.gdshaderinc"

void fragment() {
	float d = reach_edge(v_from_centre, v_reach);
	float aa = max(fwidth(d), 0.00001);
	if (d > -reach_half_band(aa, VIEWPORT_SIZE.y / 1080.0) - aa) {
		discard;
	}
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = wash_alpha;
}
