// Shared body of the decor sprite shaders (decor_sprite.gdshader, decor_sprite_blend.gdshader): a
// lit pixel sprite that takes the look's halo shading per pixel, as the floor under it does, so a
// decal outside the lit rect dims and greys with that floor when the rect moves. Sprite3D passes
// its modulate as the vertex colour; its alpha is the sprite's opacity.

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;

// Turn about world Y to face the camera, as a FixedY billboard does. Off, the sprite keeps its node's turn.
uniform bool billboard_y = false;

#include "res://assets/shaders/look_halo.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	if (billboard_y) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
		world_pos = MODEL_MATRIX[3].xyz;
	} else {
		world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

// The sprite's lit colour and the texel's alpha, before the opacity.
vec4 decor_texel(vec2 uv, vec4 color) {
	vec4 tex = texture(sprite_tex, uv);
	return vec4(look_halo_apply(tex.rgb * srgb_to_linear(color.rgb), world_pos), tex.a);
}
