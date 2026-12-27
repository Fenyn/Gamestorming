// The lamplight shaft on one sheet, as res://assets/shaders/lamp_shaft.gdshader draws it, with thick and thin air that moves
// through it. It dims while somebody above walks before the lamp.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/living/air.gdshaderinc"
uniform vec3 colour : source_color = vec3(0.62, 0.42, 0.24);
uniform float amount = 1.0;
uniform float beam_open = 1.0;
// 1 while the boards the beam falls through are in sight, 0 while the camera looks past them. LampWalker sets it.
uniform float boards = 1.0;
// For a sheet whose length lies along its own y: it turns round that line to face any camera, and widens downward.
uniform bool turns = false;
void vertex() {
	if (turns) {
		vec3 across = normalize(cross(MODEL_MATRIX[1].xyz, INV_VIEW_MATRIX[2].xyz));
		vec3 world = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * VERTEX.y + across * VERTEX.x * mix(0.62, 1.25, UV.y);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	}
}
void fragment() {
	float side = smoothstep(0.0, 0.42, UV.x) * smoothstep(1.0, 0.58, UV.x);
	float along = smoothstep(0.0, 0.16, UV.y) * max(0.0, 1.0 - UV.y);
	// The sheet widens downward, so a fold keeps its size.
	vec2 at = vec2((UV.x - 0.5) * mix(0.62, 1.25, UV.y), UV.y * 3.4);
	float bend = 0.12 * sin(at.y * 1.9 - clock * 0.13);
	float folds = noise(vec2((at.x + bend) * 7.0 + clock * 0.035 * draught, at.y * 0.9 - clock * 0.028));
	float wisps = noise(vec2((at.x - bend) * 15.0 - clock * 0.05 * draught, at.y * 2.3 + clock * 0.041));
	float air = 0.5 + 0.75 * folds + 0.3 * (wisps - 0.5);
	ALBEDO = colour * amount * side * along * air * beam_open * boards;
}
