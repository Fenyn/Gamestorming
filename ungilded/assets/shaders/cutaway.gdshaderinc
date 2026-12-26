// The cutaway: no wall hides the floor the party needs to see. TerrainCutaway writes the globals.
// state.w picks the rule: 0 none (biomes without it, dungeon rooms), 1 whole tiles, 2 the open room.
//
// Whole tiles: a texel per terrain tile holds the height in world metres the tile is drawn up to (its
// stub, or 1e6 while it stands).
//
// The open room: a wall fragment over its stub goes where the eye ray behind it runs through the room
// in view, over its floor. Pillars take round holes over the heroes behind them instead.
global uniform sampler2D cutaway_map;
global uniform vec4 cutaway_rect; // world x, z of tile (0, 0); width and height in tiles
global uniform vec4 cutaway_state; // x, y: the camera's side along x and z, -1 or 1; z: holes; w: the rule

// Per tile: r the stub top (1e6 for a tile that is never cut), g the floor, or a wall's foot, b the kind
// (0 a wall, 1 a pillar, 2 dug out: always cut above r), a 1 where the room is open: floor or a pillar on it.
global uniform sampler2D cutaway_tiles;
// Per tile, how much its floor is kept in view, 0 to 1.
global uniform sampler2D cutaway_show;
// Per hole: xyz the hero's chest, w how far the hole is open.
global uniform sampler2D cutaway_holes;

// The camera's position: in a shadow pass the view is the lamp's, but light goes where the cut shows.
global uniform vec3 cutaway_eye;

const float CUTAWAY_FIRST = 0.12; // metres behind the fragment the ray starts
const int CUTAWAY_TILES = 16;
const float CUTAWAY_FULL = 0.12; // metres through a tile in view that cut a fragment whole
const float CUTAWAY_HOLE = 1.75; // metres
const float CUTAWAY_HOLE_FEATHER = 0.55;
const float CUTAWAY_HOLE_GAP = 0.45; // metres nearer the camera than the hero

// The height the tile under world xz is drawn up to while it is cut, or a height nothing reaches.
float cutaway_limit(vec2 xz) {
	if (cutaway_state.w < 0.5) {
		return 1e6;
	}
	ivec2 tile = ivec2(floor(xz - cutaway_rect.xy));
	if (tile.x < 0 || tile.y < 0 || tile.x >= int(cutaway_rect.z) || tile.y >= int(cutaway_rect.w)) {
		return 1e6;
	}
	return cutaway_state.w > 1.5 ? texelFetch(cutaway_tiles, tile, 0).r : texelFetch(cutaway_map, tile, 0).r;
}

// How much a wall fragment covers the room in view, 0 to 1. Mirrored by TerrainCutaway.Covers.
// The ray goes tile by tile. A tile in view counts by how far the ray runs through it above its floor.
float cutaway_covers(vec3 world, vec3 ray) {
	vec3 from = vec3(world.x - cutaway_rect.x, world.y, world.z - cutaway_rect.y);
	ray += vec3(equal(ray, vec3(0.0))) * 1e-6;
	vec3 start = from + ray * CUTAWAY_FIRST;
	ivec2 tile = ivec2(floor(start.xz));
	ivec2 side = ivec2(sign(ray.xz));
	vec2 per_tile = abs(1.0 / ray.xz);
	vec2 next = (vec2(tile) + max(vec2(side), vec2(0.0)) - from.xz) / ray.xz;
	float enter = CUTAWAY_FIRST;
	float covers = 0.0;
	for (int i = 0; i < CUTAWAY_TILES && covers < 0.99; i++) {
		if (tile.x < 0 || tile.y < 0 || tile.x >= int(cutaway_rect.z) || tile.y >= int(cutaway_rect.w)) {
			break;
		}
		vec4 kind = texelFetch(cutaway_tiles, tile, 0);
		if (from.y + ray.y * enter < kind.g) {
			break;
		}
		float leave = min(next.x, next.y);
		if (kind.a > 0.5) {
			float ends = ray.y < 0.0 ? min(leave, (kind.g - from.y) / ray.y) : leave;
			covers = max(covers, texelFetch(cutaway_show, tile, 0).r * smoothstep(0.0, CUTAWAY_FULL, ends - enter));
		}
		enter = leave;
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

// How far a fragment lies inside one hole, 0 to 1. The houses of the ward use it too.
float cutaway_hole_over(vec4 hole, vec3 world, vec3 eye) {
	float far = length(hole.xyz - eye);
	vec3 axis = (hole.xyz - eye) / far;
	float along = dot(world - eye, axis);
	if (along > far - CUTAWAY_HOLE_GAP) {
		return 0.0;
	}
	float radius = CUTAWAY_HOLE * hole.w;
	return 1.0 - smoothstep(radius - CUTAWAY_HOLE_FEATHER, radius, length(world - eye - axis * along));
}

// How far a pillar fragment lies inside a hole over a hero, 0 to 1.
float cutaway_hole(vec3 world, vec3 ray, float from_eye) {
	vec3 eye = world - ray * from_eye;
	float open = 0.0;
	for (int i = 0; i < int(cutaway_state.z); i++) {
		open = max(open, cutaway_hole_over(texelFetch(cutaway_holes, ivec2(i, 0), 0), world, eye));
	}
	return open;
}

// 4x4 ordered dither in cells of two pixels.
bool cutaway_dithers(float amount, vec2 pixel) {
	ivec2 c = ivec2(pixel * 0.5) & ivec2(3);
	int low = ((c.x ^ c.y) & 1) * 2 + (c.y & 1);
	int high = (((c.x >> 1) ^ (c.y >> 1)) & 1) * 2 + ((c.y >> 1) & 1);
	return amount > (float(low * 4 + high) + 0.5) / 16.0;
}

// True for a fragment the cut removes. The normal steps a wall face back into the tile that owns it.
// view_pos is VERTEX in the fragment stage. A wall cut away casts no shadow; a pillar with a hole casts its whole one.
bool cutaway_removes(vec3 world, vec3 world_normal, vec3 view_pos, mat4 inv_view, vec2 pixel, bool in_shadow) {
	vec2 own = world.xz - world_normal.xz * 0.05;
	if (cutaway_state.w < 1.5) {
		return world.y > cutaway_limit(own) + 0.002;
	}
	ivec2 tile = ivec2(floor(own - cutaway_rect.xy));
	if (tile.x < 0 || tile.y < 0 || tile.x >= int(cutaway_rect.z) || tile.y >= int(cutaway_rect.w)) {
		return false;
	}
	vec4 kind = texelFetch(cutaway_tiles, tile, 0);
	if (world.y <= kind.r + 0.002) {
		return false;
	}
	if (kind.b > 1.5) {
		return true;
	}
	if (in_shadow) {
		return kind.b < 0.5 && cutaway_covers(world, normalize(world - cutaway_eye)) > 0.5;
	}
	float from_eye = length(view_pos);
	vec3 ray = mat3(inv_view) * (view_pos / from_eye);
	float cut = kind.b > 0.5 ? cutaway_hole(world, ray, from_eye) : cutaway_covers(world, ray);
	return cut > 0.99 || (cut > 0.0 && cutaway_dithers(cut, pixel));
}
