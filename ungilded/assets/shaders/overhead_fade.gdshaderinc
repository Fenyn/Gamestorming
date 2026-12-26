// A StandardMaterial3D surface that thins out in the dot pattern of scenery.gdshader. OverheadPiece.cs puts it on a
// piece only while the piece is faded, with the values of the surface's own material. The shadow stays whole. No dots are
// drawn over a figure, because dots of white cloth on a body look like a fault.
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform float scissor = 0.0;
uniform bool vertex_colour = false;

// The figures on the screen: middle, then half the size, both 0 to 1. FieldSegment.Overhead.cs sets them.
uniform vec4 bodies[16];
uniform int body_count = 0;

// A piece that stays whole but for an opening round each figure it hides. How far each opening is open, 0 to 1.
uniform bool in_part = false;
uniform float openings[16];

// The slot scenery.gdshader gives it, so one mesh can mix the two.
instance uniform float shown : instance_index(3) = 1.0;

float dot_threshold(vec2 at) {
	const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 cell = ivec2(mod(at, 4.0));
	return (bayer[cell.y * 4 + cell.x] + 0.5) / 16.0;
}

// How much of a figure's picture is here: 1 on it, 0 beside it.
float on_body(vec2 screen) {
	float most = 0.0;
	for (int i = 0; i < body_count; i++) {
		vec2 off = (screen - bodies[i].xy) / max(bodies[i].zw, vec2(0.0001));
		most = max(most, 1.0 - smoothstep(0.9, 1.3, length(off * off)));
	}
	return most;
}

// How much of a piece that opens in part is drawn here. The opening ends in dots.
float round_openings(vec2 screen) {
	float open = 0.0;
	for (int i = 0; i < body_count; i++) {
		vec2 off = (screen - bodies[i].xy) / max(bodies[i].zw, vec2(0.0001));
		open = max(open, openings[i] * (1.0 - smoothstep(1.0, 2.0, length(off * off))));
	}
	return 1.0 - open;
}

bool is_drawn(vec2 at, vec2 screen) {
	if (in_part) {
		return shown * round_openings(screen) >= dot_threshold(at);
	}
	return shown >= 1.0 || shown - 0.5 * (1.0 - shown) * on_body(screen) >= dot_threshold(at);
}

// The surface's colour. Alpha under 0 is a dot or a hole that is not drawn.
vec4 overhead_colour(vec2 uv, vec4 painted, vec2 at, vec2 screen, bool shadow) {
	vec4 colour = texture(albedo_texture, uv) * albedo;
	if (vertex_colour) {
		colour *= painted;
	}
	if (colour.a < scissor || (!shadow && !is_drawn(at, screen))) {
		colour.a = -1.0;
	}
	return colour;
}
