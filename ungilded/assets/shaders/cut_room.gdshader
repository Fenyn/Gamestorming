// The boards and wall stubs a cut house shows (CutHouse): worn planks that grow dim away from the ground the party walks, and darkest where no walked ground is near.
shader_type spatial;
render_mode specular_disabled, fog_disabled;

// HouseSkins.cs defines DISSOLVES in the copy that a part of a cut house wears while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif

uniform vec3 albedo : source_color = vec3(0.1);
uniform vec3 far_colour : source_color = vec3(0.012, 0.012, 0.011);
uniform sampler2D planks : source_color, filter_nearest, repeat_enable;

// The closed top of a cut house (CutHouse.ClosedTops.cs): this colour alone, with no planks and no fall-off.
uniform bool closed = false;
uniform vec3 closed_colour : source_color = vec3(0.105, 0.102, 0.096);

// Below 1 the albedo colour itself shows, with this much of the plank streaks on it.
uniform float grain = 1.0;

// Bedding: the pale sacking of the household atlas in the albedo colour, in place of the planks.
uniform bool woven = false;
uniform sampler2D cloth : source_color, filter_nearest;
uniform vec4 cloth_part = vec4(224.0, 160.0, 64.0, 64.0);
uniform float cloth_mean = 0.123;

// Metres to the nearest walked ground, over the whole map: white is reach_most metres.
uniform sampler2D reach : filter_linear, repeat_disable;
uniform vec2 map_metres = vec2(47.0, 40.0);
uniform float reach_most = 6.0;
uniform float dark_from = 0.2;
uniform float dark_at = 3.0;

// Share of the boards still seen at dark_at, and at reach_most and beyond.
uniform float dim_part = 0.4;
uniform float far_part = 0.2;

// Metres from the walked ground within which this part is left out.
uniform float hidden_within = 0.0;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
#ifdef DISSOLVES
	if (house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) {
		discard;
	}
#endif
	vec2 at = spot.xz / map_metres;
	bool on_map = at == clamp(at, vec2(0.0), vec2(1.0));
	float away = on_map ? texture(reach, at).r * reach_most : reach_most;
	if (away < hidden_within) {
		discard;
	}
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 boards = up.y > 0.5 ? texture(planks, spot.zx * vec2(0.5, 1.0)).rgb : texture(planks, vec2(spot.x + spot.z, spot.y)).rgb;
	if (woven) {
		vec2 weave = up.y > 0.5 ? spot.xz : vec2(spot.x + spot.z, spot.y);
		vec2 pixel = cloth_part.xy + floor(fract(weave) * cloth_part.zw) + 0.5;
		boards = vec3(textureLod(cloth, pixel / 512.0, 0.0).g / cloth_mean);
	} else if (grain < 1.0) {
		boards = mix(vec3(1.0), vec3(boards.g * 40.0), grain);
	}
	float seen = mix(1.0, dim_part, smoothstep(dark_from, dark_at, away)) * mix(1.0, far_part / dim_part, smoothstep(dark_at, reach_most, away));
	ALBEDO = closed ? closed_colour : mix(far_colour, albedo * boards, seen);
	ROUGHNESS = 1.0;
}
