// The save point's brass sun: lit like any prop, with a little light of its own so it reads in a dark room.
shader_type spatial;
render_mode cull_back;

#include "res://assets/shaders/look_halo.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform float glow = 0.12;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 gold = texture(albedo_tex, UV).rgb;
	// A glint that crosses the faces as they turn past the camera.
	float glint = step(0.93, dot(normalize(NORMAL), normalize(vec3(0.35, 0.45, 0.82))));
	ALBEDO = look_halo_apply(gold, world);
	EMISSION = look_halo_apply(gold * glow + vec3(1.0, 0.92, 0.70) * (glint * 0.12 + flash * 0.4), world);
	ROUGHNESS = 0.6;
	SPECULAR = 0.5;
}
