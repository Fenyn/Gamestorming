// The small light in the hands of a save point's statue: a stepped disc of pixels that faces the camera.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://assets/shaders/look_halo.gdshaderinc"

const float PIXELS = 18.0;

uniform vec4 tint : source_color = vec4(1.0, 0.94, 0.80, 1.0);
uniform float opacity = 0.34;
uniform float pulse_seconds = 4.5;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;

void vertex() {
	world = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (floor(UV * PIXELS) + 0.5) / PIXELS * 2.0 - 1.0;
	float r = length(p) / mix(0.62, 1.0, flash);
	float breath = 0.88 + 0.12 * sin(TIME * TAU / pulse_seconds);
	float core = step(r, 0.24);
	float soft = floor(pow(max(1.0 - r, 0.0), 1.6) * 5.0 + 0.5) / 5.0;
	ALBEDO = tint.rgb;
	ALPHA = look_halo_opacity(max(core, soft * 0.55) * breath * mix(opacity, 1.0, flash), world);
}
