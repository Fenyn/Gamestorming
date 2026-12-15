// Laid over a machine while it builds: the blueprint hologram (ghost_fill.gdshaderinc) above
// `build_cut` (world height), nothing below it, and a bright line where the two meet. Like a
// blueprint it leaves stencil 1 where it draws, so its next pass, the outline, lines the hologram
// part and goes as the line rises. It takes the place of build_line.gdshader.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
stencil_mode write, compare_always, 1;

#include "res://shaders/machines/ghost_fill.gdshaderinc"

uniform float cut_energy = 5.0;
uniform float cut_width = 0.05;
// Slot 0, as build_dissolve.gdshader and the outline have it on the same mesh.
instance uniform float build_cut : instance_index(0) = -100000.0;

void fragment() {
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float above = world_pos.y - build_cut;
	if (above < 0.0) {
		discard;
	}
	vec4 look = ghost_look(world_pos, NORMAL, VIEW, INV_VIEW_MATRIX, TIME);
	float cut = 1.0 - smoothstep(0.0, cut_width, above);
	ALBEDO = look.rgb * (1.0 + cut * cut_energy);
	ALPHA = clamp(look.a + cut, 0.0, max_alpha + cut * (1.0 - max_alpha));
}
