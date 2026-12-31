// The dark edge round a person or creature on a walking map, in the sprite's material overlay. BillboardSpriteAnimator keeps the frame,
// the size of a sprite pixel and the opacity. Whatever hides the body hides the edge.
//
// It takes the light of the place, up to light_most, so that beside pale clothes and skin it stays darker than the body at night
// and in the sewer. An unlit edge shows orange there.
//
// It writes its depth, so the blur of a close talk keeps it as sharp as the body, and it marks its pixels like
// field_hidden_mask.gdshader, so the see-through outline of a hero behind is not drawn over it.
shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_disabled;
stencil_mode write, compare_always, 1;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform float body_alpha = 1.0;
// The size of a sprite pixel in metres, x negative on a flipped sprite. 0 for a frame cut from a sheet.
uniform vec2 grow = vec2(0.0);
// The most of the lamps and the sun together that the edge takes. The light of the sky comes on top.
uniform float light_most = 0.5;

#include "res://assets/shaders/dark_edge.gdshaderinc"
#include "res://assets/shaders/sprite_stand.gdshaderinc"

varying vec3 stand;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	if (grow.y > 0.0) {
		vec2 corner = UV * 2.0 - 1.0;
		VERTEX.xy += vec2(corner.x, -corner.y) * grow;
		UV += corner / vec2(textureSize(sprite_tex, 0));
	}
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(
		vec4(scale.x, 0.0, 0.0, 0.0),
		vec4(0.0, scale.y, 0.0, 0.0),
		vec4(0.0, 0.0, scale.z, 0.0),
		vec4(at, 1.0));
	stand = stand_at((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, at, MODEL_MATRIX[3].xyz,
		(VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.0, PROJECTION_MATRIX);
}

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(sprite_tex, 0));
	vec4 beside = body_beside(UV, px);
	if (dark_edge * body_alpha <= 0.0 || body_at(UV) >= 0.5 || max(max(beside.x, beside.y), max(beside.z, beside.w)) < 0.5) {
		discard;
	}
	DEPTH = stand_depth(stand);
	// The tint of the sprite, which also dims a creature in a room the party is not in.
	ALBEDO = dark_edge_colour(UV, px, beside) * srgb_to_linear(COLOR.rgb);
	ALPHA *= dark_edge * body_alpha;
	NORMAL = vec3(0.0, 0.0, 1.0);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT = min(DIFFUSE_LIGHT + LIGHT_COLOR * ATTENUATION / PI, vec3(light_most));
}
