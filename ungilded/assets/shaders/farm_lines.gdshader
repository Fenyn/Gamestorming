// Lines round the farm's squares that the held item works on, fainter away from the leader.
shader_type spatial;
render_mode specular_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D squares : filter_nearest, repeat_disable;
uniform vec2 wide = vec2(1.0);
uniform vec2 leader = vec2(0.0);
uniform vec3 colour : source_color = vec3(0.93, 0.97, 1.0);
uniform float strength = 0.3;
uniform float reach = 6.0;
uniform float thick = 0.03;

varying vec2 here;

float works(vec2 at) {
	return texelFetch(squares, ivec2(clamp(floor(at), vec2(0.0), wide - 1.0)), 0).r;
}

void vertex() {
	here = VERTEX.xz;
}

void fragment() {
	vec2 near = round(here);
	vec2 off = abs(here - near);
	float line = 0.0;
	if (off.x < thick * 0.5) {
		line = max(works(vec2(near.x - 0.5, here.y)), works(vec2(near.x + 0.5, here.y)));
	}
	if (off.y < thick * 0.5) {
		line = max(line, max(works(vec2(here.x, near.y - 0.5)), works(vec2(here.x, near.y + 0.5))));
	}
	ALBEDO = colour;
	ROUGHNESS = 1.0;
	ALPHA = line * strength * (1.0 - smoothstep(reach * 0.5, reach, distance(floor(here) + 0.5, leader)));
}
