// The halo treatment: terrain outside the board darkens and loses colour with distance, so the
// fight reads as the lit stage. TerrainStage writes the board rect; the active LookScene writes
// the strength, and turns it off (w = 0) where there is no halo, such as dungeon rooms.
global uniform vec4 look_board_rect; // x0, z0, x1, z1 in world metres
global uniform vec4 look_halo; // desaturate 0..1, darken 0..1, falloff metres, enabled

// Crawl fog of war: the room the party stands in is 1, visited rooms dimmer, unvisited darker.
instance uniform float room_light : hint_range(0.0, 1.0) = 1.0;

// 0 on the board, rising to 1 a falloff's width outside it; 0 with the halo off.
float look_halo_t(vec3 world) {
	if (look_halo.w < 0.5) {
		return 0.0;
	}
	vec2 outside = max(look_board_rect.xy - world.xz, world.xz - look_board_rect.zw);
	return smoothstep(0.0, max(look_halo.z, 0.01), length(max(outside, vec2(0.0))));
}

vec3 look_halo_apply(vec3 color, vec3 world) {
	color *= room_light;
	float t = look_halo_t(world);
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(color, vec3(luma), look_halo.x * t);
	return color * (1.0 - look_halo.y * t);
}

// For a translucent overlay: darkening its colour alone still adds light over a dark surface, so
// its opacity fades with the halo too.
float look_halo_opacity(float alpha, vec3 world) {
	return alpha * room_light * (1.0 - look_halo.y * look_halo_t(world));
}
