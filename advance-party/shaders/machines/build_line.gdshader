// Laid over a machine while it builds: the blueprint hologram (the same fill, edges and rising scan
// lines as ghost.gdshader's blueprint look) above `build_cut` (world height), nothing below it, and a
// bright line where the two meet.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float energy = 1.6;
uniform float fill : hint_range(0.0, 1.0) = 0.16;
uniform float rim : hint_range(0.0, 4.0) = 1.1;
uniform float line_spacing = 0.14;
uniform float line_speed = 0.35;
uniform float line_alpha : hint_range(0.0, 1.0) = 0.22;
uniform float max_alpha : hint_range(0.0, 1.0) = 0.8;
uniform float cut_energy = 5.0;
uniform float cut_width = 0.05;
instance uniform float build_cut = -100000.0;

void fragment() {
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float above = world_pos.y - build_cut;
	if (above < 0.0) {
		discard;
	}
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 2.0) * rim;
	float scan = smoothstep(0.7, 1.0, fract(world_pos.y / line_spacing - TIME * line_speed));
	float cut = 1.0 - smoothstep(0.0, cut_width, above);
	ALBEDO = tint.rgb * energy * (1.0 + cut * cut_energy);
	ALPHA = clamp(fill + edge + scan * line_alpha + cut, 0.0, max_alpha + cut * (1.0 - max_alpha));
}
