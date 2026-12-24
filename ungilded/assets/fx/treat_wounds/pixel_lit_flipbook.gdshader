// Lit pixel flipbook for an effect that is an object lying on a unit rather than light: the
// Treat Wounds bandage. It takes the scene's lights and ambient like the unit sprite under it,
// so a linen strip in a dark room is as dark as the tunic it covers. Lights shade it by their
// brightness only, never by their hue: a torch or the spectacles glow leaves the linen cream
// (the user's call, 2026-10-22). Nearest sampling; one row of frames played once over the
// particle's life (INSTANCE_CUSTOM.z from ParticleProcessMaterial anim speed 1). depth_pull moves
// the vertex toward the camera along its view ray: the same pixels on screen, drawn over a
// billboard standing at the same spot. Alpha is the texture's times the particle colour, so a
// colour ramp fades it.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_disabled, shadows_disabled;

uniform sampler2D frames : source_color, filter_nearest, repeat_disable;
uniform int h_frames : hint_range(1, 64) = 1;
uniform float depth_pull = 0.0;

// flat: interpolated, neighbouring fragments land on different frames at a cell boundary
varying flat float v_anim;

void vertex() {
	v_anim = INSTANCE_CUSTOM.z;
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.xyz -= normalize(view_pos.xyz) * depth_pull;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	float n = float(h_frames);
	float frame = clamp(floor(v_anim * n), 0.0, n - 1.0);
	vec4 tex = texture(frames, vec2((UV.x + frame) / n, UV.y));
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a * COLOR.a;
	ROUGHNESS = 1.0;
}

// Lambert on the light's luminance. LIGHT_COLOR carries energy times PI, hence the division.
void light() {
	float lum = dot(LIGHT_COLOR, vec3(0.2126, 0.7152, 0.0722));
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ALBEDO * lum * ATTENUATION * ndotl / PI;
}
