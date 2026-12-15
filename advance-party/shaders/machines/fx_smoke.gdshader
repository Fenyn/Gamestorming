// Soft puffs of smoke, steam and dust drawn on particle billboards, lit by the scene. In thin air a
// puff fades early and keeps its size, so a plume rises straight and thins fast; as the air
// thickens (planet_pressure) puffs last longer, spread wider and drift downwind. `base_glow` lights
// young puffs from below, the way a fire lights its own smoke; `night_glow` keeps a plume readable
// once the sun is down (sun_factor). The far_ uniforms widen a column and keep its puffs from
// thinning as the camera backs away, so it still reads from across the basin.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, diffuse_lambert_wrap;

#include "res://shaders/machines/fx_common.gdshaderinc"

global uniform float planet_pressure;
global uniform float sun_factor;

uniform vec4 tint : source_color = vec4(0.6, 0.55, 0.5, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.6;
uniform vec4 base_glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float base_glow_energy = 0.0;
uniform float base_glow_fade = 6.0;
uniform float night_glow = 0.0;
uniform float noise_scale = 1.6;
uniform float softness : hint_range(0.0, 1.0) = 0.35;
uniform float air_lo = 0.6;
uniform float air_hi = 6.3;
uniform float thin_fade = 2.5;
uniform float thick_spread = 0.8;
uniform vec2 drift = vec2(0.0, 0.0);
uniform float far_from = 30.0;
uniform float far_to = 140.0;
uniform float far_grow = 0.0;
uniform float far_hold = 0.0;
uniform float far_alpha = 0.0;
// Far off, the puffs' colour moves toward far_tint by far_tint_mix, for a column whose near colour
// matches the ground behind it.
uniform vec4 far_tint : source_color = vec4(0.6, 0.55, 0.5, 1.0);
uniform float far_tint_mix : hint_range(0.0, 1.0) = 0.0;

varying float v_age;
varying float v_seed;
varying float v_thick;
varying float v_far;

void vertex() {
	v_age = fx_age(INSTANCE_CUSTOM);
	v_seed = fx_seed(INSTANCE_CUSTOM);
	v_thick = fx_thick(planet_pressure, air_lo, air_hi);
	v_far = fx_far(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD, far_from, far_to);
	float grow = (1.0 + v_age * thick_spread * v_thick) * (1.0 + far_grow * v_far);
	vec3 offset = vec3(drift.x, 0.0, drift.y) * v_age * v_age * v_thick;
	MODELVIEW_MATRIX = fx_billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, INSTANCE_CUSTOM.x, grow, offset);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = fx_fbm(p * noise_scale + vec2(v_seed * 31.0, v_seed * 17.0 + v_age * 1.3));
	float shape = 1.0 - smoothstep(softness, 1.0, r + (n - 0.5) * 0.7);
	float fade = pow(max(1.0 - v_age, 0.0), thin_fade * (1.0 - v_thick) * (1.0 - far_hold * v_far));
	ALBEDO = mix(tint.rgb, far_tint.rgb, far_tint_mix * v_far) * COLOR.rgb;
	float a = clamp(shape * COLOR.a * opacity * fade, 0.0, 1.0);
	ALPHA = 1.0 - pow(1.0 - a, 1.0 + far_alpha * v_far);
	float young = pow(max(1.0 - v_age, 0.0), base_glow_fade);
	EMISSION = base_glow.rgb * base_glow_energy * young + tint.rgb * night_glow * (1.0 - clamp(sun_factor, 0.0, 1.0));
}
