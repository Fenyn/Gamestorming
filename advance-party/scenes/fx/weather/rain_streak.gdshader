// Lit rain streak for GPUParticles3D draw passes aligned to velocity (Y along the fall). The
// streak takes the sun, the sky, the moon and the helmet lamp, and glints toward a light behind
// it. COLOR.a fades it. It thins out near the camera and toward the edge of the rain volume, so
// the volume has no visible box.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, shadows_disabled;

uniform vec3 albedo : source_color = vec3(0.78, 0.82, 0.88);
uniform float opacity : hint_range(0.0, 1.0) = 0.35;
// Light the streak gives off by itself, as a share of albedo, so it never goes fully black.
uniform float glow : hint_range(0.0, 1.0) = 0.04;
uniform float backlight : hint_range(0.0, 1.0) = 0.6;
uniform float roughness : hint_range(0.0, 1.0) = 0.25;
uniform float near_fade_start = 0.4;
uniform float near_fade_end = 1.6;
uniform float far_fade_start = 14.0;
uniform float far_fade_end = 19.0;
// Fraction of the length that tapers at each end.
uniform float taper = 0.3;

void fragment() {
	float across = 1.0 - smoothstep(0.15, 1.0, abs(UV.x * 2.0 - 1.0));
	float along = smoothstep(0.0, taper, UV.y) * (1.0 - smoothstep(1.0 - taper, 1.0, UV.y));
	float dist = -VERTEX.z;
	float fade = smoothstep(near_fade_start, near_fade_end, dist) * (1.0 - smoothstep(far_fade_start, far_fade_end, dist));
	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.5;
	BACKLIGHT = albedo * backlight;
	EMISSION = albedo * glow;
	ALPHA = across * along * opacity * COLOR.a * fade;
}
