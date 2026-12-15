// Heat shimmer on particle billboards: bends what is behind it with drifting noise and tints it a
// little. The PFC emitter's column. Faint by design; at night it keeps a dim violet glow so the
// column is still there to see. Seen from far off, where bending shows nothing, it widens and its
// tint deepens toward far_tint_mix so the column still reads.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/machines/fx_common.gdshaderinc"

global uniform float planet_pressure;
global uniform float sun_factor;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.78, 0.62, 1.0, 1.0);
uniform float tint_mix : hint_range(0.0, 1.0) = 0.12;
uniform float bend = 0.012;
uniform float night_glow = 0.2;
uniform float air_lo = 0.6;
uniform float air_hi = 6.3;
uniform float thick_spread = 0.6;
uniform float far_from = 30.0;
uniform float far_to = 140.0;
uniform float far_grow = 0.0;
uniform float far_tint_mix : hint_range(0.0, 1.0) = 0.12;

varying float v_age;
varying float v_seed;
varying float v_far;

void vertex() {
	v_age = fx_age(INSTANCE_CUSTOM);
	v_seed = fx_seed(INSTANCE_CUSTOM);
	v_far = fx_far(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD, far_from, far_to);
	float grow = (1.0 + v_age * thick_spread * fx_thick(planet_pressure, air_lo, air_hi)) * (1.0 + far_grow * v_far);
	MODELVIEW_MATRIX = fx_billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, INSTANCE_CUSTOM.x, grow, vec3(0.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float mask = (1.0 - smoothstep(0.25, 1.0, length(p))) * COLOR.a;
	vec2 q = UV * 2.5 + vec2(v_seed * 13.0, TIME * 0.7 + v_seed * 5.0);
	vec2 off = vec2(fx_fbm(q), fx_fbm(q + vec2(5.2, 1.3))) - 0.5;
	vec3 bg = textureLod(screen_tex, SCREEN_UV + off * bend * mask, 0.0).rgb;
	float lum = dot(bg, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(bg, tint.rgb * max(lum, 0.08) * 1.6, mix(tint_mix, far_tint_mix, v_far) * mask);
	col += tint.rgb * night_glow * mask * (1.0 - clamp(sun_factor, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(mask, 0.0, 1.0);
}
