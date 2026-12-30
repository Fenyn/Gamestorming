// The board while a hero goes down or dies (scenes/combat/fallen_moment.tscn, FallenMoment.cs): the picture
// darkens and loses color, and a pool of light stays on each fallen hero until lit reaches 0. 2D draws in
// linear light (hdr_2d), so dim 0.7 leaves about 0.58 of the brightness on the screen.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
uniform float dim : hint_range(0.0, 1.0) = 0.0;
uniform float drain : hint_range(0.0, 1.0) = 0.0;
uniform float lit : hint_range(0.0, 1.0) = 1.0;
// 1 for a death: the pool is pale and cold, and keeps little of its color.
uniform float cold : hint_range(0.0, 1.0) = 0.0;
// Place on the screen from 0 to 1, then the radius as a share of its height.
uniform vec3 pools[4];
uniform int pool_count = 0;
uniform float pool_core = 0.35;
uniform float pool_flatten = 1.35;
uniform vec3 gray_tint = vec3(0.82, 0.93, 1.1);
uniform float cold_drain = 0.75;
uniform float cold_gain = 0.7;

void fragment() {
	vec3 color = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float pool = 0.0;
	for (int i = 0; i < pool_count; i++) {
		vec2 off = (SCREEN_UV - pools[i].xy) * vec2(aspect, pool_flatten);
		pool = max(pool, 1.0 - smoothstep(pools[i].z * pool_core, pools[i].z, length(off)));
	}
	vec3 gray = vec3(dot(color, vec3(0.2126, 0.7152, 0.0722))) * gray_tint;
	vec3 around = mix(color, gray, drain) * (1.0 - dim);
	vec3 near = mix(color, gray, drain * cold * cold_drain) * (1.0 + cold * cold_gain * dim);
	COLOR = vec4(mix(around, near, pool * lit), 1.0);
}
