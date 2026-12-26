// Darkens the foot of a cut house (CutHouse.FootShade), its level ledges most.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;

uniform float level_part = 0.16;
uniform float wall_part = 0.6;

void fragment() {
	float up = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = vec3(mix(wall_part, level_part, smoothstep(0.35, 0.7, up)));
}
