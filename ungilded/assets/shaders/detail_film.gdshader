// Thin marks on the sewer's stone (scenes/props/sewer): grease, worn paving, webs, foam. It is detail_prop.gdshader, but the
// paint's alpha lets the stone show through.
shader_type spatial;
render_mode cull_disabled, depth_draw_never;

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
	if (paint.a < 0.02) {
		discard;
	}
	vec3 color = paint.rgb * COLOR.rgb * tint;
	color = mix(color, vec3(dot(color, vec3(0.299, 0.587, 0.114))), grey);
	ALPHA = paint.a;
	ALBEDO = look_halo_apply(color, world_pos);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.15;
}
