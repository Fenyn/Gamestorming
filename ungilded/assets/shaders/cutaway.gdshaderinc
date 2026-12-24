// The cutaway: a wall tile that stands between the camera and open floor draws only up to a low
// stub, so no wall hides a unit. TerrainCutaway writes one texel per terrain tile, the height in
// world metres the tile is drawn up to (its stub, or 1e6 while it stands). state.w = 0 switches the cut off (biomes without it, dungeon rooms).
global uniform sampler2D cutaway_map;
global uniform vec4 cutaway_rect; // world x, z of tile (0, 0); width and height in tiles
global uniform vec4 cutaway_state; // x, y: the camera's side along x and z, -1 or 1; w: enabled

// The height the tile under world xz is drawn up to, or a height nothing reaches while it stands.
float cutaway_limit(vec2 xz) {
	if (cutaway_state.w < 0.5) {
		return 1e6;
	}
	ivec2 tile = ivec2(floor(xz - cutaway_rect.xy));
	if (tile.x < 0 || tile.y < 0 || tile.x >= int(cutaway_rect.z) || tile.y >= int(cutaway_rect.w)) {
		return 1e6;
	}
	return texelFetch(cutaway_map, tile, 0).r;
}

// True for a fragment the cut removes. The normal steps a wall face back into the tile that owns it.
bool cutaway_removes(vec3 world, vec3 world_normal) {
	return world.y > cutaway_limit(world.xz - world_normal.xz * 0.05) + 0.002;
}
