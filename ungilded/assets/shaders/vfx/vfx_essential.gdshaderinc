// Shared body of the VFX Essential port. Include it from a wrapper .gdshader that sets
// shader_type and render_mode (vfx_essential_mix / _add / _premul). Port of excifroge's
// VFX Essential Shader (Unity URP, MIT) to Godot 4.6.
//
// Composition order, same as the original:
//   1 distortion offset   2 diffuse 1 (+flipbook), diffuse 2   3 dissolve and mask into gate
//   4 scene depth gap     5 rim                                  6 rgb * COLOR * tint * emission
//   7 dissolve tint edge  8 rim rgb   9 soft particles / depth edge   10 saturation, contrast
//   11 depth edge tint    12 camera fade
//
// Per-particle data from a ParticleProcessMaterial arrives in INSTANCE_CUSTOM:
//   x angle (radians)   y elapsed / lifetime   z animation frame (0..1)   w lifetime factor
// Life phase = y / w. "Life curve" drives sample a CurveTexture at that phase.
// "Random" drives hash INSTANCE_ID; keep draw_order = Index so the hash stays with the particle.
//
// Wrapper defines:
//   VFX_FILTER      sampler filter of the shape textures (diffuse 1 and 2, mask, dissolve,
//                   dissolve mask). Default filter_linear_mipmap; pixel-art wrappers set
//                   filter_nearest. Distortion and vertex offset stay linear.
//   VFX_DEPTH_PULL  adds depth_pull: the vertex moves that many metres toward the camera along
//                   its view ray, so the sprite stays on the same pixels but draws over a
//                   billboard standing at the same spot.
//   VFX_PREMUL      premultiplied output (the premul wrappers).
//   VFX_LIT         the frame is lit by the scene (the wrapper leaves out `unshaded`): ALBEDO
//                   from the frame, a normal from a second flipbook with the same cells, a
//                   wrapped diffuse and a hard pixel glint in light(), and EMISSION only on
//                   texels paler than emission_luma, so a pale core still blooms while the body
//                   takes the scene light. On billboards the normal leans from world up toward
//                   the camera as lit_sprite.gdshader does for the unit sprites, so the effect
//                   and the sprite it sits on are lit the same way.

#ifndef VFX_FILTER
#define VFX_FILTER filter_linear_mipmap
#endif

group_uniforms Render;
uniform float emission_scaler : hint_range(1.0, 50.0) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float saturation : hint_range(-1.0, 1.0) = 0.0;
uniform float contrast : hint_range(-1.0, 1.0) = 0.0;
uniform int phase_source : hint_enum("Particle y/w", "Particle y", "Manual") = 0;
uniform float manual_phase : hint_range(0.0, 1.0) = 0.0;
uniform bool premultiply_in_shader = false;
// alpha below 1 drops whole texels of diffuse 1 in a 4x4 ordered pattern instead of blending
uniform bool pixel_dither = false;
#ifdef VFX_DEPTH_PULL
uniform float depth_pull = 0.0;
#endif
group_uniforms;

#ifdef VFX_LIT
group_uniforms Lit;
// a normal page per flipbook cell (x right, y up, as tools/art/sprite_normals.py writes them)
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform bool has_normal_tex = false;
uniform float normal_share : hint_range(0.0, 2.0) = 1.0;
// Billboard: the normal leans from world up (0) to the camera (1), as lit_sprite. Mesh: the mesh
// normal (flat ground quads), with the page in the mesh's tangent space.
uniform int normal_base : hint_enum("Billboard", "Mesh") = 0;
uniform float face_camera : hint_range(0.0, 1.0) = 0.5;
// share of a light that reaches past the side facing it (0 is plain Lambert), as lit_sprite
uniform float light_wrap : hint_range(0.0, 1.0) = 0.35;
// share of each light's colour replaced by its own luminance in the diffuse, so a coloured
// liquid keeps its hue under a warm torch; the glint keeps the light's colour
uniform float light_desaturate : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.05, 1.0) = 0.35;
// strength of the wet glint; it is a hard on/off per texel so it stays a pixel highlight
uniform float glint : hint_range(0.0, 4.0) = 1.0;
// texels whose sRGB luma is above emission_luma emit albedo times emission_strength
uniform float emission_luma : hint_range(0.0, 1.0) = 0.8;
uniform float emission_strength : hint_range(0.0, 8.0) = 1.5;
// share of the albedo every texel emits, so a coloured liquid keeps its own hue under warm lights
uniform float emission_base : hint_range(0.0, 1.0) = 0.0;
group_uniforms;
#endif

group_uniforms Diffuse1;
uniform sampler2D diffuse1 : source_color, VFX_FILTER, repeat_enable, hint_default_white;
uniform int diffuse1_channel : hint_enum("RGBA", "RGB", "R", "A", "R2A") = 0;
uniform int diffuse1_uv : hint_enum("UV", "UV2", "Screen") = 0;
uniform int diffuse1_wrap : hint_enum("Repeat", "Clamp", "Mirror", "Mirror once") = 0;
uniform vec4 diffuse1_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 diffuse1_scroll = vec2(0.0);
uniform float diffuse1_angle : hint_range(0.0, 360.0) = 0.0;
uniform float diffuse1_spin = 0.0;
uniform vec2 diffuse1_random_offset = vec2(0.0);
uniform bool diffuse1_distort = true;
group_uniforms;

group_uniforms Flipbook;
uniform bool flipbook_enabled = false;
uniform int flipbook_h_frames : hint_range(1, 64) = 1;
uniform int flipbook_v_frames : hint_range(1, 64) = 1;
// Whole sheet: frames run left to right, top to bottom. Random row: each particle keeps one
// row (picked by the INSTANCE_ID hash) and plays its columns over its life.
uniform int flipbook_mode : hint_enum("Whole sheet", "Random row") = 0;
uniform bool flipbook_loop = true;
uniform bool flipbook_blend = false;
group_uniforms;

group_uniforms Diffuse2;
uniform bool diffuse2_enabled = false;
uniform int diffuse2_blend : hint_enum("Multiply", "Add") = 0;
uniform sampler2D diffuse2 : source_color, VFX_FILTER, repeat_enable, hint_default_white;
uniform int diffuse2_channel : hint_enum("RGBA", "RGB", "R", "A", "R2A") = 0;
uniform int diffuse2_uv : hint_enum("UV", "UV2", "Screen") = 0;
uniform int diffuse2_wrap : hint_enum("Repeat", "Clamp", "Mirror", "Mirror once") = 0;
uniform vec4 diffuse2_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 diffuse2_scroll = vec2(0.0);
uniform float diffuse2_angle : hint_range(0.0, 360.0) = 0.0;
uniform float diffuse2_spin = 0.0;
uniform vec2 diffuse2_random_offset = vec2(0.0);
uniform float diffuse2_emission : hint_range(1.0, 50.0) = 1.0;
uniform float diffuse2_intensity : hint_range(0.0, 1.0) = 1.0;
uniform int diffuse2_intensity_drive : hint_enum("None", "Life curve") = 0;
uniform sampler2D diffuse2_intensity_curve : hint_default_black;
uniform bool diffuse2_distort = true;
group_uniforms;

group_uniforms Mask;
uniform bool mask_enabled = false;
uniform sampler2D mask_tex : VFX_FILTER, repeat_enable, hint_default_white;
uniform int mask_channel : hint_enum("R", "G", "B", "A") = 1;
uniform int mask_uv : hint_enum("UV", "UV2", "Screen") = 0;
uniform int mask_wrap : hint_enum("Repeat", "Clamp", "Mirror", "Mirror once") = 0;
uniform vec4 mask_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 mask_scroll = vec2(0.0);
uniform float mask_angle : hint_range(0.0, 360.0) = 0.0;
uniform float mask_spin = 0.0;
uniform float mask_intensity : hint_range(0.0, 1.0) = 1.0;
uniform bool mask_distort = true;
group_uniforms;

group_uniforms Dissolve;
uniform bool dissolve_enabled = false;
uniform sampler2D dissolve_tex : VFX_FILTER, repeat_enable, hint_default_white;
uniform int dissolve_channel : hint_enum("R", "G", "B", "A") = 1;
uniform int dissolve_uv : hint_enum("UV", "UV2", "Screen") = 0;
uniform int dissolve_wrap : hint_enum("Repeat", "Clamp", "Mirror", "Mirror once") = 0;
uniform vec4 dissolve_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 dissolve_scroll = vec2(0.0);
uniform float dissolve_angle : hint_range(0.0, 360.0) = 0.0;
uniform float dissolve_spin = 0.0;
uniform vec2 dissolve_random_offset = vec2(0.0);
uniform float dissolve_range : hint_range(-1.0, 1.0) = -0.1;
uniform int dissolve_range_drive : hint_enum("None", "Life curve", "Random") = 0;
uniform sampler2D dissolve_range_curve : hint_default_black;
uniform float dissolve_random : hint_range(0.0, 1.0) = 0.2;
uniform float dissolve_smooth : hint_range(0.0, 1.0) = 0.1;
uniform float dissolve_edge_width : hint_range(0.0, 1.0) = 0.05;
uniform int dissolve_edge_mode : hint_enum("Add", "Multiply", "Tint", "Select") = 0;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform bool dissolve_mask_enabled = false;
uniform sampler2D dissolve_mask : VFX_FILTER, repeat_enable, hint_default_black;
uniform int dissolve_mask_channel : hint_enum("R", "G", "B", "A") = 1;
uniform float dissolve_mask_intensity : hint_range(0.0, 1.0) = 1.0;
uniform bool dissolve_distort = true;
group_uniforms;

group_uniforms Distortion;
uniform bool distortion_enabled = false;
uniform sampler2D distortion_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform int distortion_mode : hint_enum("Single channel", "Flow map") = 0;
uniform int distortion_channel : hint_enum("R", "G", "B", "A") = 1;
uniform int distortion_channel_u : hint_enum("R", "G", "B", "A") = 0;
uniform int distortion_channel_v : hint_enum("R", "G", "B", "A") = 1;
uniform float distortion_intensity = 0.1;
uniform int distortion_intensity_drive : hint_enum("None", "Life curve") = 0;
uniform sampler2D distortion_intensity_curve : hint_default_black;
uniform float distortion_mid : hint_range(0.0, 1.0) = 0.5;
uniform float distortion_direction : hint_range(0.0, 360.0) = 0.0;
uniform int distortion_uv : hint_enum("UV", "UV2", "Screen") = 0;
uniform int distortion_wrap : hint_enum("Repeat", "Clamp", "Mirror", "Mirror once") = 0;
uniform vec4 distortion_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 distortion_scroll = vec2(0.0);
uniform float distortion_angle : hint_range(0.0, 360.0) = 0.0;
uniform float distortion_spin = 0.0;
uniform bool distortion_mask_enabled = false;
uniform sampler2D distortion_mask : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform int distortion_mask_channel : hint_enum("R", "G", "B", "A") = 1;
uniform float distortion_mask_intensity : hint_range(0.0, 1.0) = 1.0;
group_uniforms;

group_uniforms VertexOffset;
uniform bool offset_enabled = false;
uniform sampler2D offset_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform int offset_channel : hint_enum("R", "G", "B", "A") = 1;
uniform int offset_uv : hint_enum("UV", "UV2") = 0;
uniform int offset_wrap : hint_enum("Repeat", "Clamp", "Mirror", "Mirror once") = 0;
uniform vec4 offset_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 offset_scroll = vec2(0.0);
uniform float offset_angle : hint_range(0.0, 360.0) = 0.0;
uniform float offset_spin = 0.0;
uniform int offset_direction : hint_enum("Normal", "World") = 0;
uniform float offset_mid : hint_range(0.0, 1.0) = 0.0;
uniform float offset_intensity = 0.1;
uniform int offset_intensity_drive : hint_enum("None", "Life curve") = 0;
uniform sampler2D offset_intensity_curve : hint_default_black;
uniform vec3 offset_axis_scale = vec3(1.0);
uniform bool offset_mask_enabled = false;
uniform sampler2D offset_mask : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform int offset_mask_channel : hint_enum("R", "G", "B", "A") = 1;
uniform float offset_mask_intensity : hint_range(0.0, 1.0) = 1.0;
uniform bool offset_distort = true;
group_uniforms;

group_uniforms Rim;
uniform bool rim_enabled = false;
uniform int rim_output : hint_enum("RGB", "Alpha") = 0;
uniform vec4 rim_color : source_color = vec4(1.0);
uniform int rim_blend : hint_enum("Add", "Multiply", "Tint") = 0;
uniform float rim_progress : hint_range(0.0, 1.0) = 0.5;
uniform float rim_sharpness : hint_range(0.0, 1.0) = 0.5;
uniform bool rim_abs = true;
uniform bool rim_inverse = false;
uniform float rim_intensity : hint_range(0.0, 10.0) = 1.0;
group_uniforms;

group_uniforms Depth;
uniform bool soft_particles = false;
uniform float depth_softness : hint_range(0.01, 10.0) = 0.5;
uniform bool depth_edge = false;
uniform vec4 depth_edge_color : source_color = vec4(1.0);
uniform float depth_edge_contrast : hint_range(0.1, 20.0) = 2.0;
uniform int depth_edge_blend : hint_enum("Add", "Multiply", "Tint") = 0;
uniform bool camera_fade = false;
uniform float camera_fade_near = 0.5;
uniform float camera_fade_far = 100.0;
uniform float camera_fade_width = 0.5;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
group_uniforms;

// flat: every vertex of a particle carries the same values, and interpolating them lets
// fragments disagree at a flipbook frame boundary (rows of the next frame bleed in)
varying flat vec4 v_custom;
varying flat float v_rand;
varying flat float v_rand2;

float pick(vec4 s, int ch) {
	return ch == 0 ? s.r : (ch == 1 ? s.g : (ch == 2 ? s.b : s.a));
}

vec2 sel_uv(int mode, vec2 uv, vec2 uv2, vec2 screen) {
	return mode == 0 ? uv : (mode == 1 ? uv2 : screen);
}

vec2 rotate_uv(vec2 uv, float deg) {
	float r = radians(deg);
	float s = sin(r);
	float c = cos(r);
	vec2 p = uv - 0.5;
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y) + 0.5;
}

float spin_deg(float turns_per_second) {
	return fract(TIME * turns_per_second) * 360.0;
}

// Scroll wraps to the texture period (1 for repeat, 2 for mirror) so UV precision holds over long runs.
vec2 scroll_offset(vec2 speed, int wrap) {
	vec2 o = TIME * speed;
	if (wrap == 0) {
		o = fract(o);
	} else if (wrap == 2) {
		o = fract(o * 0.5) * 2.0;
	}
	return o;
}

// rotation -> tiling and offset -> scroll and extra offset
vec2 slot_uv(vec2 base, float angle, float spin, vec4 st, vec2 scroll, int wrap, vec2 extra) {
	return rotate_uv(base, angle + spin_deg(spin)) * st.xy + st.zw + scroll_offset(scroll, wrap) + extra;
}

// 0 repeat, 1 clamp, 2 mirror, 3 mirror once. Folded modes stay inside [inset, 1 - inset]
// so bilinear filtering cannot bleed across the border of a repeat-sampled texture.
vec2 wrap_uv(vec2 uv, int mode, vec2 inset) {
	if (mode == 0) {
		return uv;
	}
	vec2 s = uv;
	if (mode == 2) {
		s = 1.0 - abs(fract(uv * 0.5) * 2.0 - 1.0);
	} else if (mode == 3) {
		s = abs(uv);
	}
	return clamp(s, inset, 1.0 - inset);
}

vec4 sample_slot(sampler2D tex, vec2 uv, int wrap) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 dx = dFdx(uv) * size;
	vec2 dy = dFdy(uv) * size;
	float texels_per_pixel = sqrt(max(dot(dx, dx), dot(dy, dy)));
	vec2 inset = min(max(0.5, texels_per_pixel) / size, vec2(0.5));
	return texture(tex, wrap_uv(uv, wrap, inset));
}

// Same as sample_slot for the VFX_FILTER textures. Godot rejects one sampler parameter fed by
// samplers with different filters, so the nearest-filtered shape textures need their own helper.
vec4 sample_shape(sampler2D tex, vec2 uv, int wrap) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 dx = dFdx(uv) * size;
	vec2 dy = dFdy(uv) * size;
	float texels_per_pixel = sqrt(max(dot(dx, dx), dot(dy, dy)));
	vec2 inset = min(max(0.5, texels_per_pixel) / size, vec2(0.5));
	return texture(tex, wrap_uv(uv, wrap, inset));
}

vec4 sample_slot_lod0(sampler2D tex, vec2 uv, int wrap) {
	vec2 inset = min(0.5 / vec2(textureSize(tex, 0)), vec2(0.5));
	return textureLod(tex, wrap_uv(uv, wrap, inset), 0.0);
}

float curve_at(sampler2D curve, float x) {
	return texture(curve, vec2(x, 0.5)).r;
}

float life_phase(vec4 c) {
	if (phase_source == 2) {
		return manual_phase;
	}
	if (phase_source == 1) {
		return clamp(c.y, 0.0, 1.0);
	}
	return clamp(c.y / max(c.w, 1e-4), 0.0, 1.0);
}

// mode: 0 RGBA, 1 RGB, 2 R, 3 A, 4 R2A. An output the layer does not provide is reported
// through has_color / has_alpha and takes the blend's neutral value at the call site.
void diffuse_channel(vec4 s, int mode, out vec3 color, out float alpha, out float has_color, out float has_alpha) {
	color = mode == 2 ? s.rrr : s.rgb;
	alpha = mode == 4 ? s.r : s.a;
	has_color = mode <= 2 ? 1.0 : 0.0;
	has_alpha = (mode == 0 || mode >= 3) ? 1.0 : 0.0;
}

void flipbook_uvs(vec2 uv, float anim, float row_rand, out vec2 uv_a, out vec2 uv_b, out float blend) {
	vec2 grid = vec2(float(flipbook_h_frames), float(flipbook_v_frames));
	bool by_row = flipbook_mode == 1;
	float total = by_row ? grid.x : grid.x * grid.y;
	float f = anim * total;
	if (flipbook_loop) {
		f = mod(f, total);
	} else {
		f = clamp(f, 0.0, total - 1.0);
	}
	float fa = floor(f);
	blend = f - fa;
	float fb = flipbook_loop ? mod(fa + 1.0, total) : min(fa + 1.0, total - 1.0);
	vec2 cell_a;
	vec2 cell_b;
	if (by_row) {
		float row = min(floor(row_rand * grid.y), grid.y - 1.0);
		cell_a = vec2(fa, row);
		cell_b = vec2(fb, row);
	} else {
		cell_a = vec2(mod(fa, grid.x), floor(fa / grid.x));
		cell_b = vec2(mod(fb, grid.x), floor(fb / grid.x));
	}
	uv_a = (uv + cell_a) / grid;
	uv_b = (uv + cell_b) / grid;
}

// 2x2 and 4x4 ordered-dither thresholds in [0, 1) for integer texel coordinates.
float bayer2(vec2 a) {
	a = floor(a);
	return fract(dot(a, vec2(0.5, a.y * 0.75)));
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}

// Zero-width smoothstep is undefined on some GPUs, so the width is never below 1e-4.
void dissolve_edges(float d, float range, float smooth_width, float edge_width, out float alpha, out float edge) {
	float w = max(smooth_width, 1e-4);
	alpha = smoothstep(range, range + w, d);
	float s2 = smoothstep(range + edge_width, range + edge_width + w, d);
	edge = clamp(alpha - s2, 0.0, 1.0);
}

vec2 distortion_from_sample(vec4 s, float intensity) {
	if (distortion_mode == 1) {
		return (vec2(pick(s, distortion_channel_u), pick(s, distortion_channel_v)) * 2.0 - 1.0) * intensity;
	}
	float r = radians(distortion_direction);
	return (pick(s, distortion_channel) - distortion_mid) * intensity * vec2(-sin(r), -cos(r));
}

vec2 distortion_offset_frag(vec2 uv, vec2 uv2, vec2 screen, float phase) {
	vec2 duv = slot_uv(sel_uv(distortion_uv, uv, uv2, screen), distortion_angle, distortion_spin, distortion_st, distortion_scroll, distortion_wrap, vec2(0.0));
	vec4 s = sample_slot(distortion_tex, duv, distortion_wrap);
	float intensity = distortion_intensity;
	if (distortion_intensity_drive == 1) {
		intensity += curve_at(distortion_intensity_curve, phase);
	}
	if (distortion_mask_enabled) {
		float m = pick(sample_slot(distortion_mask, uv, 0), distortion_mask_channel);
		intensity *= mix(1.0, m, distortion_mask_intensity);
	}
	return distortion_from_sample(s, intensity);
}

vec2 distortion_offset_vert(vec2 uv, vec2 uv2, float phase) {
	vec2 duv = slot_uv(distortion_uv == 1 ? uv2 : uv, distortion_angle, distortion_spin, distortion_st, distortion_scroll, distortion_wrap, vec2(0.0));
	vec4 s = sample_slot_lod0(distortion_tex, duv, distortion_wrap);
	float intensity = distortion_intensity;
	if (distortion_intensity_drive == 1) {
		intensity += curve_at(distortion_intensity_curve, phase);
	}
	if (distortion_mask_enabled) {
		float m = pick(sample_slot_lod0(distortion_mask, uv, 0), distortion_mask_channel);
		intensity *= mix(1.0, m, distortion_mask_intensity);
	}
	return distortion_from_sample(s, intensity);
}

// Forward+ and Mobile store NDC depth in 0..1. Compatibility needs d * 2.0 - 1.0 instead.
// Stage built-ins are not visible in helpers, so the caller passes INV_PROJECTION_MATRIX.
float scene_depth_linear(vec2 screen, mat4 inv_projection) {
	float d = texture(depth_tex, screen).r;
	vec4 ndc = vec4(screen * 2.0 - 1.0, d, 1.0);
	vec4 v = inv_projection * ndc;
	return -v.z / v.w;
}

float depth_edge_mask(float soft) {
	return pow(1.0 - soft, 1.0 / max(depth_edge_contrast, 0.001)) * depth_edge_color.a;
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	float id = float(INSTANCE_ID);
	v_rand = fract(sin(id * 12.9898 + 78.233) * 43758.5453);
	v_rand2 = fract(sin(id * 93.9898 + 17.233) * 23421.631);
	if (offset_enabled) {
		float phase = life_phase(v_custom);
		vec2 base = offset_uv == 1 ? UV2 : UV;
		if (distortion_enabled && offset_distort) {
			base += distortion_offset_vert(UV, UV2, phase);
		}
		vec2 ouv = slot_uv(base, offset_angle, offset_spin, offset_st, offset_scroll, offset_wrap, vec2(0.0));
		float amount = pick(sample_slot_lod0(offset_tex, ouv, offset_wrap), offset_channel) - offset_mid;
		float intensity = offset_intensity;
		if (offset_intensity_drive == 1) {
			intensity += curve_at(offset_intensity_curve, phase);
		}
		if (offset_mask_enabled) {
			float m = pick(sample_slot_lod0(offset_mask, base, 0), offset_mask_channel);
			intensity *= mix(1.0, m, offset_mask_intensity);
		}
		amount *= intensity;
		if (offset_direction == 0) {
			VERTEX += NORMAL * offset_axis_scale * amount;
		} else {
			vec3 dir_model = (inverse(MODEL_MATRIX) * vec4(offset_axis_scale, 0.0)).xyz;
			VERTEX += dir_model * amount;
		}
	}
#ifdef VFX_DEPTH_PULL
	// POSITION must be written on every path once a shader writes it at all
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.xyz -= normalize(view_pos.xyz) * depth_pull;
	POSITION = PROJECTION_MATRIX * view_pos;
#endif
}

void fragment() {
	vec2 uv = UV;
	vec2 uv2 = UV2;
	vec2 screen = SCREEN_UV;
	float phase = life_phase(v_custom);

	vec2 noise = vec2(0.0);
	if (distortion_enabled) {
		noise = distortion_offset_frag(uv, uv2, screen, phase);
	}

	vec2 d1base = sel_uv(diffuse1_uv, uv, uv2, screen);
	if (diffuse1_distort) {
		d1base += noise;
	}
	vec2 d1 = slot_uv(d1base, diffuse1_angle, diffuse1_spin, diffuse1_st, diffuse1_scroll, diffuse1_wrap, diffuse1_random_offset * vec2(v_rand, v_rand2));
	vec2 d1_sampled = d1;
	vec4 s1;
	if (flipbook_enabled) {
		vec2 fa;
		vec2 fb;
		float fblend;
		flipbook_uvs(d1, v_custom.z, v_rand, fa, fb, fblend);
		d1_sampled = fa;
		s1 = sample_shape(diffuse1, fa, diffuse1_wrap);
		if (flipbook_blend) {
			s1 = mix(s1, sample_shape(diffuse1, fb, diffuse1_wrap), fblend);
		}
	} else {
		s1 = sample_shape(diffuse1, d1, diffuse1_wrap);
	}
	vec3 c1;
	float a1;
	float hc1;
	float ha1;
	diffuse_channel(s1, diffuse1_channel, c1, a1, hc1, ha1);
	vec4 main_color = vec4(mix(vec3(1.0), c1, hc1), mix(1.0, a1, ha1));

	if (diffuse2_enabled) {
		vec2 d2base = sel_uv(diffuse2_uv, uv, uv2, screen);
		if (diffuse2_distort) {
			d2base += noise;
		}
		vec2 d2 = slot_uv(d2base, diffuse2_angle, diffuse2_spin, diffuse2_st, diffuse2_scroll, diffuse2_wrap, diffuse2_random_offset * vec2(v_rand2, v_rand));
		vec3 c2;
		float a2;
		float hc2;
		float ha2;
		diffuse_channel(sample_shape(diffuse2, d2, diffuse2_wrap), diffuse2_channel, c2, a2, hc2, ha2);
		c2 *= diffuse2_emission;
		float d2i = diffuse2_intensity;
		if (diffuse2_intensity_drive == 1) {
			d2i += curve_at(diffuse2_intensity_curve, phase);
		}
		d2i = clamp(d2i, 0.0, 1.0);
		if (diffuse2_blend == 1) {
			main_color.rgb *= 1.0 - hc2 * (1.0 - hc1);
			main_color.a *= 1.0 - ha2 * (1.0 - ha1);
			main_color.rgb += c2 * mix(1.0, a2, ha2) * (hc2 * d2i);
			main_color.a = clamp(main_color.a + a2 * (ha2 * d2i), 0.0, 1.0);
		} else {
			main_color.rgb *= mix(vec3(1.0), c2, hc2 * d2i);
			main_color.a *= mix(1.0, a2, ha2 * d2i);
		}
	}

	// gate collects everything that hides the surface; texture alpha stays in main_color.a
	float gate = 1.0;
	float diss_tint_edge = 0.0;

	if (dissolve_enabled) {
		float range = dissolve_range;
		if (dissolve_range_drive == 1) {
			range += curve_at(dissolve_range_curve, phase);
		} else if (dissolve_range_drive == 2) {
			range += (v_rand - 0.5) * 2.0 * dissolve_random;
		}
		if (dissolve_mask_enabled) {
			range -= pick(sample_shape(dissolve_mask, uv, 0), dissolve_mask_channel) * dissolve_mask_intensity;
		}
		vec2 dbase = sel_uv(dissolve_uv, uv, uv2, screen);
		if (dissolve_distort) {
			dbase += noise;
		}
		vec2 du = slot_uv(dbase, dissolve_angle, dissolve_spin, dissolve_st, dissolve_scroll, dissolve_wrap, dissolve_random_offset * vec2(v_rand2, v_rand));
		float d = pick(sample_shape(dissolve_tex, du, dissolve_wrap), dissolve_channel);
		float diss_alpha;
		float edge_mask;
		dissolve_edges(d, range, dissolve_smooth, dissolve_edge_width, diss_alpha, edge_mask);
		if (dissolve_edge_mode == 1) {
			main_color.rgb *= mix(vec3(1.0), dissolve_edge_color.rgb, edge_mask * dissolve_edge_color.a);
			gate *= diss_alpha;
		} else if (dissolve_edge_mode == 2) {
			diss_tint_edge = edge_mask / max(diss_alpha, 1e-4);
			gate *= diss_alpha - edge_mask * (1.0 - dissolve_edge_color.a);
		} else if (dissolve_edge_mode == 3) {
			gate *= edge_mask;
		} else {
			main_color.rgb += edge_mask * dissolve_edge_color.a * dissolve_edge_color.rgb;
			gate *= diss_alpha;
		}
	}

	if (mask_enabled) {
		vec2 mbase = sel_uv(mask_uv, uv, uv2, screen);
		if (mask_distort) {
			mbase += noise;
		}
		vec2 mu = slot_uv(mbase, mask_angle, mask_spin, mask_st, mask_scroll, mask_wrap, vec2(0.0));
		float m = pick(sample_shape(mask_tex, mu, mask_wrap), mask_channel);
		gate *= mix(1.0, m, mask_intensity);
	}

	float depth_gap = 0.0;
	float edge_strength = 0.0;
	if (soft_particles) {
		depth_gap = scene_depth_linear(screen, INV_PROJECTION_MATRIX) - (-VERTEX.z);
		if (depth_edge) {
			edge_strength = depth_edge_mask(clamp(depth_gap / max(depth_softness, 0.001), 0.0, 1.0));
		}
	}

	float rim_mask = 0.0;
	if (rim_enabled) {
		float ndotv = dot(normalize(NORMAL), normalize(VIEW));
		float rim = 1.0 - (rim_abs ? abs(ndotv) : ndotv);
		if (rim_inverse) {
			rim = 1.0 - rim;
		}
		float width = max(1.0 - rim_sharpness, 1e-4);
		float f = smoothstep(mix(-width, 1.0, rim_progress), mix(0.0, 1.0 + width, rim_progress), rim) * rim_intensity;
		if (rim_output == 1) {
			gate *= f;
		} else {
			rim_mask = f * rim_color.a;
		}
	}

	vec3 rgb = main_color.rgb * COLOR.rgb * tint.rgb * emission_scaler;
	gate *= COLOR.a * tint.a;
	float tex_alpha = clamp(main_color.a, 0.0, 1.0);

	if (dissolve_enabled && dissolve_edge_mode == 2) {
		rgb = mix(rgb, dissolve_edge_color.rgb, diss_tint_edge);
	}

	if (rim_enabled && rim_output == 0) {
		float fr = rim_mask * (1.0 - edge_strength);
		if (rim_blend == 1) {
			rgb *= mix(vec3(1.0), rim_color.rgb, fr);
		} else if (rim_blend == 2) {
			rgb = mix(rgb, rim_color.rgb, fr);
		} else {
			rgb += rim_color.rgb * fr;
		}
	}

	if (soft_particles && !(depth_edge && depth_edge_blend == 2)) {
		float soft = clamp(depth_gap / max(depth_softness, 0.001), 0.0, 1.0);
		if (!depth_edge) {
			gate *= soft;
		} else {
			float e = depth_edge_mask(soft);
			if (depth_edge_blend == 1) {
				rgb *= mix(vec3(1.0), depth_edge_color.rgb, e);
			} else {
				rgb += depth_edge_color.rgb * e;
			}
			tex_alpha = max(tex_alpha, e);
		}
	}

	if (camera_fade) {
		float z = -VERTEX.z;
		gate *= clamp(min(z - camera_fade_near, camera_fade_far - z) / max(camera_fade_width, 0.001), 0.0, 1.0);
	}

	float alpha = tex_alpha * gate;

	float lum = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
	rgb = mix(vec3(lum), rgb, 1.0 + saturation);
	rgb = max(vec3(0.0), (rgb - 0.5) * (1.0 + contrast) + 0.5);
	// negative contrast scales alpha toward 0 so it never reveals transparent areas
	alpha = contrast >= 0.0 ? clamp((alpha - 0.5) * (1.0 + contrast) + 0.5, 0.0, 1.0) : clamp(alpha * (1.0 + contrast), 0.0, 1.0);

	if (soft_particles && depth_edge && depth_edge_blend == 2) {
		rgb = mix(rgb, depth_edge_color.rgb, edge_strength);
		alpha = max(alpha, edge_strength * gate);
	}

	if (pixel_dither) {
		vec2 texel = floor(d1_sampled * vec2(textureSize(diffuse1, 0)));
		alpha = step(bayer4(texel) + 0.03125, alpha);
		gate = alpha;
	}

#ifdef VFX_PREMUL
	// premultiplied output: colour under alpha 0 adds light; gate must dim colour too
	rgb *= gate;
	if (premultiply_in_shader) {
		rgb *= tex_alpha;
	}
#endif
	ALBEDO = rgb;
	ALPHA = alpha;
#ifdef VFX_LIT
	vec2 slope = vec2(0.0);
	if (has_normal_tex) {
		vec2 nuv = wrap_uv(d1_sampled, diffuse1_wrap, 0.5 / vec2(textureSize(normal_tex, 0)));
		slope = texture(normal_tex, nuv).rg * 2.0 - 1.0;
	}
	if (normal_base == 0) {
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(normalize(mix(up, vec3(0.0, 0.0, 1.0), face_camera)) + vec3(slope * normal_share, 0.0));
	} else {
		NORMAL = normalize(NORMAL + (TANGENT * slope.x - BINORMAL * slope.y) * normal_share);
	}
	ROUGHNESS = roughness;
	float luma = dot(main_color.rgb, vec3(0.2126, 0.7152, 0.0722));
	// main_color is linear; the threshold is given in sRGB
	EMISSION = rgb * (emission_base + step(pow(emission_luma, 2.2), luma) * emission_strength);
#endif
}

#ifdef VFX_LIT
void light() {
	float facing = (dot(NORMAL, LIGHT) + light_wrap) / (1.0 + light_wrap);
	vec3 diffuse_color = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.2126, 0.7152, 0.0722))), light_desaturate);
	DIFFUSE_LIGHT += clamp(facing, 0.0, 1.0) * ATTENUATION * diffuse_color / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float shininess = 2.0 / max(pow(roughness, 4.0), 1e-4) - 2.0;
	float s = pow(clamp(dot(NORMAL, h), 0.0, 1.0), shininess) * step(0.0, dot(NORMAL, LIGHT));
	SPECULAR_LIGHT += step(0.35, s) * glint * ATTENUATION * LIGHT_COLOR;
}
#endif
