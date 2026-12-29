// The clear view of the ground people stand on. A pixel of a tree goes where the eye ray behind it runs onto a square
// someone can stand on, or through the air over it that a figure fills. TreeCut.cs writes these on its own copy of a material.
#include "res://assets/shaders/cutaway.gdshaderinc"

uniform bool tree_cuts = false;
// Per tile: r the lowest ground, g the highest, b the middle, a 1 where someone can stand. World metres.
uniform sampler2D tree_cut_tiles : filter_nearest, repeat_disable;
uniform vec2 tree_cut_origin = vec2(0.0); // world x, z of tile (0, 0)
uniform vec4 tree_cut_rect = vec4(0.0); // the tiles in question: first x, y, then past the last x, y
uniform vec2 tree_cut_span = vec2(0.0); // the lowest and highest height of the ground in it
uniform vec3 tree_cut_round = vec3(0.0); // world x, z and radius of the only ground that counts; radius 0: all of it
uniform float tree_cut_stump = 0.3; // metres over the ground that always stay
// Metres past the round's centre, away from the camera, where the cut ends: nothing behind the party goes.
uniform float tree_cut_rear = 0.3;
// Metres over the ground up to which the wood of this tree stays, but for holes over the figures behind it; 0: none stays.
uniform float tree_cut_wood = 0.0;
uniform vec4 tree_cut_holes[8]; // xyz a chest, w how far its hole is open
uniform int tree_cut_hole_count = 0;

const float TREE_CUT_FIGURE = 2.5; // metres over a square that stay in view
const float TREE_CUT_FULL = 0.12; // metres through that air that cut a pixel whole
const float TREE_CUT_SOFT = 0.7; // metres over which the round thins out at its rim, and at its top
const float TREE_CUT_CLOSED = 1.0; // metres the round draws in over ground nobody can stand on
const float TREE_CUT_STRIDE = 0.35;
const int TREE_CUT_STEPS = 28;

// 1 on ground someone can stand on, 0 off it, easing over the metre between two tiles' middles.
float tree_cut_open(vec2 at) {
	vec2 from_middle = at - 0.5;
	ivec2 tile = ivec2(floor(from_middle));
	ivec2 most = textureSize(tree_cut_tiles, 0) - 1;
	vec2 part = from_middle - vec2(tile);
	float north = mix(texelFetch(tree_cut_tiles, clamp(tile, ivec2(0), most), 0).a, texelFetch(tree_cut_tiles, clamp(tile + ivec2(1, 0), ivec2(0), most), 0).a, part.x);
	float south = mix(texelFetch(tree_cut_tiles, clamp(tile + ivec2(0, 1), ivec2(0), most), 0).a, texelFetch(tree_cut_tiles, clamp(tile + ivec2(1, 1), ivec2(0), most), 0).a, part.x);
	return mix(north, south, part.y);
}

// On a walked field: the round over the party, with a soft rim that is never the straight side of a tile.
float tree_cut_round_covers(vec3 world, vec3 eye) {
	vec2 to = world.xz - tree_cut_round.xy;
	if (dot(to, normalize(tree_cut_round.xy - eye.xz)) > tree_cut_rear) {
		return 0.0;
	}
	vec3 ray = normalize(world - eye);
	float way = max(dot(ray.xz, ray.xz), 1e-5);
	float half_b = dot(to, ray.xz);
	float inside = half_b * half_b - way * (dot(to, to) - tree_cut_round.z * tree_cut_round.z);
	if (inside <= 0.0) {
		return 0.0;
	}
	// Leaves that hang into a square from behind hide nobody who stands in its middle.
	float enter = max((-half_b - sqrt(inside)) / way, 0.4);
	float last = (-half_b + sqrt(inside)) / way;
	ivec2 most = textureSize(tree_cut_tiles, 0) - 1;
	float covers = 0.0;
	for (int i = 0; i < TREE_CUT_STEPS && enter < last && covers < 0.99; i++) {
		vec3 at = world + ray * enter;
		vec2 place = at.xz - tree_cut_origin;
		vec4 kind = texelFetch(tree_cut_tiles, clamp(ivec2(floor(place)), ivec2(0), most), 0);
		if (at.y < kind.r - 0.05) {
			break;
		}
		float reach = distance(at.xz, tree_cut_round.xy) + (1.0 - tree_cut_open(place)) * TREE_CUT_CLOSED;
		covers = max(covers, smoothstep(0.0, TREE_CUT_SOFT, tree_cut_round.z - reach) * smoothstep(0.0, TREE_CUT_SOFT, kind.g + TREE_CUT_FIGURE + 0.3 - at.y));
		enter += TREE_CUT_STRIDE;
	}
	return covers;
}

float tree_cut_covers(vec3 world, vec3 eye) {
	vec3 ray = normalize(world - eye);
	ray += vec3(lessThan(abs(ray), vec3(1e-5))) * 2e-5;
	vec3 from = vec3(world.x - tree_cut_origin.x, world.y, world.z - tree_cut_origin.y);
	vec3 a = (vec3(tree_cut_rect.x, tree_cut_span.x, tree_cut_rect.y) - from) / ray;
	vec3 b = (vec3(tree_cut_rect.z, tree_cut_span.y + TREE_CUT_FIGURE, tree_cut_rect.w) - from) / ray;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	float enter = max(max(near.x, near.y), max(near.z, 0.0));
	float last = min(min(far.x, far.y), far.z);
	if (last <= enter) {
		return 0.0;
	}
	ivec2 own = ivec2(floor(from.xz));
	ivec2 tile = ivec2(floor(from.xz + ray.xz * (enter + 1e-3)));
	ivec2 side = ivec2(sign(ray.xz));
	vec2 per_tile = abs(1.0 / ray.xz);
	vec2 next = (vec2(tile) + max(vec2(side), vec2(0.0)) - from.xz) / ray.xz;
	float covers = 0.0;
	for (int i = 0; i < TREE_CUT_STEPS && enter < last && covers < 0.99; i++) {
		vec4 kind = texelFetch(tree_cut_tiles, tile, 0);
		if (from.y + ray.y * enter < kind.r - 0.05) {
			break;
		}
		float leave = min(min(next.x, next.y), last);
		if (kind.a > 0.5) {
			float over = (kind.g + TREE_CUT_FIGURE - from.y) / ray.y;
			float under = (kind.r - from.y) / ray.y;
			float metres = min(leave, max(over, under)) - max(enter, min(over, under));
			// Leaves that hang into a square from behind hide nobody who stands in its middle.
			covers = max(covers, tile == own ? smoothstep(0.4, 0.6, metres) : smoothstep(0.0, TREE_CUT_FULL, metres));
		}
		enter = min(next.x, next.y);
		if (next.x <= next.y) {
			tile.x += side.x;
			next.x += per_tile.x;
		} else {
			tile.y += side.y;
			next.y += per_tile.y;
		}
	}
	return covers;
}

bool tree_cut_removes(vec3 world, vec3 eye, vec2 pixel, bool wood) {
	ivec2 own = clamp(ivec2(floor(world.xz - tree_cut_origin)), ivec2(0), textureSize(tree_cut_tiles, 0) - 1);
	float over = world.y - texelFetch(tree_cut_tiles, own, 0).b;
	if (over < tree_cut_stump) {
		return false;
	}
	float covers = 0.0;
	if (wood && over < tree_cut_wood) {
		for (int i = 0; i < tree_cut_hole_count; i++) {
			covers = max(covers, cutaway_hole_over(tree_cut_holes[i], world, eye));
		}
	} else {
		covers = tree_cut_round.z > 0.0 ? tree_cut_round_covers(world, eye) : tree_cut_covers(world, eye);
	}
	return covers > 0.99 || (covers > 0.0 && cutaway_dithers(covers, pixel));
}
