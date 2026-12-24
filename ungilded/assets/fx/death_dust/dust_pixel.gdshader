// Lit pixel square for the death dust (scenes/fx/death_dust.tscn): one texel of a dying sprite
// leaving the body. ParticleProcessMaterial gives each particle its texel's colour (the emission
// colour texture, sRGB values) and the colour ramp's alpha. The square is the texel's own colour
// with the erosion edge's ember glowing on it, which cools over ember_life of its life; then the
// colour cools toward ash. It is lit as lit_sprite.gdshader lights the body (the normal leans from up toward the
// camera, wrapped diffuse), so a square matches the texel it left. depth_pull moves it toward the
// camera along its view ray, so a square born on the sprite draws over the body.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_disabled, shadows_disabled;

uniform vec4 ember : source_color = vec4(1.0, 0.816, 0.541, 1.0);
uniform float ember_energy = 2.0;
// Share of the life over which the ember cools to the texel's colour.
uniform float ember_life : hint_range(0.0, 1.0) = 0.2;
uniform vec4 ash : source_color = vec4(0.29, 0.251, 0.227, 1.0);
// Shares of the life where the cooling toward ash starts and ends, and how far toward ash it goes.
uniform vec2 ash_life = vec2(0.3, 1.0);
uniform float ash_share : hint_range(0.0, 1.0) = 0.6;
uniform float face_camera : hint_range(0.0, 1.0) = 0.5;
uniform float wrap : hint_range(0.0, 1.0) = 0.35;
uniform float depth_pull = 0.05;

// Life phase 0..1 (ParticleProcessMaterial: elapsed over lifetime, over the lifetime factor).
varying flat float v_life;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	v_life = clamp(INSTANCE_CUSTOM.y / max(INSTANCE_CUSTOM.w, 0.001), 0.0, 1.0);
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.xyz -= normalize(view_pos.xyz) * depth_pull;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	float cool = smoothstep(0.0, ember_life, v_life);
	vec3 own = mix(srgb_to_linear(COLOR.rgb), ash.rgb, ash_share * smoothstep(ash_life.x, ash_life.y, v_life));
	// born as the burning edge texel it was (no lit colour, only the glow), then its own colour shows
	ALBEDO = own * cool;
	EMISSION = ember.rgb * ember_energy * (1.0 - cool);
	ALPHA = COLOR.a;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(up, vec3(0.0, 0.0, 1.0), face_camera));
	ROUGHNESS = 1.0;
}

void light() {
	float facing = (dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap);
	DIFFUSE_LIGHT += clamp(facing, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}
