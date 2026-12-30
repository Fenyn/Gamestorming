// The earth of a tilled square. COLOR red is the share of the way from the furrow to the top of the ridge.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 ramp[5] : source_color;
// Tones the clods sway a pixel by.
uniform float rough = 1.1;

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/farm_ground.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = farm_pixel(world_pos.xz);
	float clods = farm_noise(at * vec2(7.0, 11.0)) - 0.5;
	ALBEDO = look_halo_apply(ramp[int(clamp(floor(COLOR.r * 4.0 + 0.5 + clods * rough * 2.0), 0.0, 4.0))], world_pos);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
