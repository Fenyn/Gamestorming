// Lit low-poly prop (chest, ladder) on a field: the material override DecorPainter sets on each
// MeshInstance3D of a prop model. It draws the model's atlas with nearest filtering, as its own
// StandardMaterial3D does, and takes the look's halo per pixel like the floor, so a prop in a
// dimmed room dims with it.
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;
uniform float specular_value : hint_range(0.0, 1.0) = 0.2;

// Drop everything behind the model's wall plane (model z above 0), for a wall prop built with a
// passage the solid wall mesh would cut through (the stair mouth).
uniform bool clip_behind_wall = false;

#include "res://assets/shaders/look_halo.gdshaderinc"

varying vec3 world_pos;
varying float model_z;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	model_z = VERTEX.z;
}

void fragment() {
	if (clip_behind_wall && model_z > 0.005) {
		discard;
	}
	ALBEDO = look_halo_apply(texture(albedo_tex, UV).rgb, world_pos);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}
