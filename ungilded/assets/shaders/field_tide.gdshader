// The stain old water leaves on a wall (FieldTide.cs). UV.y is metres below the high water line and
// UV.x metres along the wall. A pale scum band sits at the line, weed hangs under it, and the stone
// below stays dark with wet. Edges step on the sprites' pixel grid.

shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled, shadows_disabled;

uniform vec4 scum_color : source_color = vec4(0.42, 0.43, 0.29, 0.75);
uniform vec4 weed_color : source_color = vec4(0.10, 0.20, 0.10, 0.8);
uniform vec4 wet_color : source_color = vec4(0.05, 0.10, 0.08, 0.3);
uniform float scum_metres : hint_range(0.0, 0.5) = 0.09;
uniform float weed_metres : hint_range(0.0, 2.0) = 0.55;
uniform float pixels_per_metre = 48.0;

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/cutaway.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Smooth noise along the wall, one value per pixel column.
float wander(float x, float per_metre, float salt) {
	float at = x * per_metre;
	float i = floor(at);
	return mix(hash(i + salt), hash(i + 1.0 + salt), smoothstep(0.0, 1.0, at - i));
}

void fragment() {
	vec2 at = floor(UV * pixels_per_metre) / pixels_per_metre;
	float top = wander(at.x, 2.3, 3.0) * 0.05;
	if (at.y < top || cutaway_removes(world_pos, world_normal, VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy, IN_SHADOW_PASS)) {
		discard;
	}
	float strand = weed_metres * (0.25 + 0.75 * wander(at.x, 5.0, 17.0)) * (0.55 + 0.45 * hash(floor(at.x * 24.0)));
	vec4 stain = wet_color;
	if (at.y < top + scum_metres * (0.6 + 0.4 * wander(at.x, 4.0, 9.0))) {
		stain = scum_color;
	} else if (at.y < top + scum_metres + strand) {
		stain = weed_color;
	}
	ALBEDO = look_halo_apply(stain.rgb, world_pos);
	ALPHA = look_halo_opacity(stain.a, world_pos);
	ROUGHNESS = 1.0;
}
