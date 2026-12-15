// Lit vapour puff for GPUParticles3D draw passes. The emitter billboards the quad.
// COLOR.rgb tints the puff. COLOR.a erodes it from its thin edges inward, so a ramp that falls
// to 0 breaks the puff up instead of fading it evenly. INSTANCE_CUSTOM.x (the particle's angle)
// seeds its noise, which stays with the particle under any draw order.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, diffuse_lambert_wrap;

uniform vec3 albedo : source_color = vec3(0.92, 0.93, 0.95);
uniform sampler2D shape_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.55;
// 0 keeps a plain soft disc, 1 lets the noise cut deep into it.
uniform float noise_cut : hint_range(0.0, 1.0) = 0.6;
uniform float edge_soft : hint_range(0.01, 1.0) = 0.35;
uniform float opacity : hint_range(0.0, 1.0) = 0.85;
// How much the puff shades like a ball lit from one side.
uniform float roundness : hint_range(0.0, 1.0) = 0.7;
uniform float backlight : hint_range(0.0, 1.0) = 0.3;
// Metres over which the puff fades where it meets the ground or a machine.
uniform float soft_distance = 1.2;
// The puff fades out when the camera is inside or right next to it.
uniform float near_fade_start = 0.4;
uniform float near_fade_end = 2.5;
uniform float churn_speed = 0.02;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

varying flat vec3 v_rand;

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	v_rand = vec3(cos(a), sin(a), fract(sin(a * 12.9898 + 0.731) * 43758.5453));
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r2 = dot(c, c);
	vec2 rc = vec2(v_rand.x * c.x - v_rand.y * c.y, v_rand.y * c.x + v_rand.x * c.y);
	vec2 off = vec2(v_rand.z, fract(v_rand.z * 7.13)) + vec2(TIME * churn_speed, 0.0);
	float n1 = texture(shape_noise, rc * noise_scale + off).r;
	float n2 = texture(shape_noise, rc * noise_scale * 2.3 + off.yx + 0.37).r;
	float noise = n1 * 0.65 + n2 * 0.35;
	float body = clamp(1.0 - r2, 0.0, 1.0);
	float shape = body * mix(1.0, noise * 1.7, noise_cut);
	float cut = 1.0 - clamp(COLOR.a, 0.0, 1.0);
	float a = smoothstep(cut, cut + edge_soft, shape);

	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_dist = -view.z / view.w;
	float frag_dist = -VERTEX.z;
	float soft = clamp((scene_dist - frag_dist) / soft_distance, 0.0, 1.0);
	float near = smoothstep(near_fade_start, near_fade_end, frag_dist);

	float z = sqrt(max(1.0 - r2, 0.0));
	vec3 n = TANGENT * c.x * roundness - BINORMAL * c.y * roundness + NORMAL * mix(1.0, z, roundness);
	NORMAL = normalize(n + NORMAL * 0.15);
	ALBEDO = albedo * COLOR.rgb;
	BACKLIGHT = albedo * backlight;
	ALPHA = a * opacity * soft * near;
}
