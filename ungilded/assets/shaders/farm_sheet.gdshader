// The road and the old fields' earth of the farm. squares holds one byte a square: 0 nothing, 1 road, 2 field.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D squares : filter_nearest, repeat_disable;
uniform vec2 wide = vec2(1.0);
uniform vec3 road[4] : source_color;
// The wheel tracks, one to each side of the road's middle.
uniform vec3 rut : source_color;
uniform float rut_wide = 0.2;
uniform vec3 field[4] : source_color;
uniform vec3 stubble : source_color;
// Metres the edge sways.
uniform float road_sway = 0.28;
uniform float field_sway = 0.1;

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/farm_ground.gdshaderinc"

varying vec3 world_pos;
varying vec2 here;

int kind_at(vec2 at) {
	return int(round(texelFetch(squares, ivec2(clamp(floor(at), vec2(0.0), wide - 1.0)), 0).r * 255.0));
}

// Whether a wheel track of a road that runs along the other way passes here. side is one square across the road.
bool in_rut(vec2 at, vec2 side) {
	float across = dot(at, side);
	float edge = floor(across + 0.5);
	vec2 on = at + side * (edge - across);
	float off = abs(across - edge + (farm_noise(at * 1.7) - 0.5) * 0.16);
	bool pair = kind_at(on + side * 0.5) == 1 && kind_at(on - side * 0.5) == 1;
	// Only a road of three squares has them.
	bool right = kind_at(on + side * 1.5) == 1, left = kind_at(on - side * 1.5) == 1;
	bool three = right != left && kind_at(on + side * (right ? 2.5 : -2.5)) != 1;
	return pair && three && off < rut_wide * 0.5 && farm_noise(at * 4.0 + 17.0) > 0.28;
}

void vertex() {
	here = VERTEX.xz;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = farm_pixel(here);
	vec2 sway = vec2(farm_noise(at * 3.0), farm_noise(at * 3.0 + 41.0)) - 0.5;
	int kind = kind_at(at + sway * road_sway) == 1 ? 1 : 0;
	if (kind == 0 && kind_at(at + sway * field_sway) == 2) {
		kind = 2;
	}
	if (kind == 0) {
		discard;
	}
	float broad = farm_noise(at * vec2(1.3, 2.1)) * 0.6 + farm_noise(at * 5.0) * 0.4;
	int tone = int(clamp(floor(broad * 4.0), 0.0, 3.0));
	vec3 colour;
	if (kind == 1) {
		colour = in_rut(at, vec2(1.0, 0.0)) || in_rut(at, vec2(0.0, 1.0)) ? rut : road[tone];
	} else {
		colour = field[tone];
		// Short straws in four rows to a square.
		float row = floor(at.y * 4.0);
		float along = at.x * 5.0 + farm_hash(vec2(row, 3.0)) * 7.0;
		vec2 straw = vec2(floor(along), row);
		if (farm_hash(straw) < 0.5 && fract(along) < 0.45 && abs(fract(at.y * 4.0) - 0.5) < 0.1) {
			colour = stubble;
		}
	}
	ALBEDO = look_halo_apply(colour, world_pos);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
