// Darkens the foot of a cut house (CutHouse.FootShade), its level ledges most.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;

// HouseSkins.cs defines DISSOLVES in the copy that a part of a cut house wears while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif

uniform float level_part = 0.16;
uniform float wall_part = 0.6;

void fragment() {
#ifdef DISSOLVES
	// The shade comes in the dots in which the floor over the foot goes.
	if (!house_dots(house_gone((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz), FRAGCOORD.xy)) {
		discard;
	}
#endif
	float up = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = vec3(mix(wall_part, level_part, smoothstep(0.35, 0.7, up)));
}
