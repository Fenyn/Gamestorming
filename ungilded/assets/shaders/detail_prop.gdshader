// The sewer's room details (scenes/props/sewer): a model with its paint in one atlas, some of it borrowed from the lower
// ward. It draws the atlas with nearest filtering times the shade baked in the model's vertex colours, drops the holes of
// the flat marks, and takes the look's halo per pixel like the floor, so a detail in a dimmed room dims with it.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
// Sewer damp over paint mixed for daylight.
uniform vec3 tint : source_color = vec3(1.0);
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;

#include "res://assets/shaders/look_halo.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 paint = texture(albedo_tex, UV);
	if (paint.a < 0.5) {
		discard;
	}
	vec3 color = paint.rgb * COLOR.rgb * tint;
	color = mix(color, vec3(dot(color, vec3(0.299, 0.587, 0.114))), grey);
	ALBEDO = look_halo_apply(color, world_pos);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.15;
}
