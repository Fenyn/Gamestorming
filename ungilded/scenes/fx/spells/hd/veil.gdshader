// Darkens the board around a point, under every spell effect and over everything else.
shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec2 focus = vec2(0.5);
uniform float clear_radius = 0.12;
uniform vec3 shade : source_color = vec3(0.32, 0.34, 0.5);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	// Shaded as if at the lens. At the unit it picks up the board's decals in screen tiles.
	VERTEX = vec3(VERTEX.xy * 0.01, -0.06);
}

void fragment() {
	vec2 away = SCREEN_UV - focus;
	away.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	float edge = smoothstep(clear_radius, clear_radius + 0.45, length(away));
	ALBEDO = mix(vec3(1.0), shade, amount * mix(0.45, 1.0, edge));
}
