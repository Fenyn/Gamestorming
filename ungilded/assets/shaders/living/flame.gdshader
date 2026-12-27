// The flames of a model's shining surface. Each leans and stretches on its own, and gutters now and then.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://assets/shaders/living/air.gdshaderinc"
uniform sampler2D atlas : source_color, filter_nearest;
// The flames of the room: x and z of each wick, its foot and the flame's height.
uniform vec4 wick[8];
varying float level;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - room;
	int own = 0;
	for (int i = 1; i < 8; i++) if (wick[i].w > 0.0 && distance(w.xz, wick[i].xy) < distance(w.xz, wick[own].xy)) own = i;
	float id = float(own);
	float up = clamp((w.y - wick[own].z) / wick[own].w, 0.0, 1.0);
	float g = flame_gutter(id, clock);
	float quick = sin(clock * 5.3 + id * 1.7) * 0.6 + sin(clock * 8.7 + id * 2.9) * 0.4;
	w.xz = mix(w.xz, wick[own].xy, min(up * 1.5, 1.0) * (0.28 + 0.2 * g));
	w += flame_move(wick[own], id, clock, up) + room;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	level = 0.93 + 0.05 * quick - 0.3 * g;
}
void fragment() {
	ALBEDO = texture(atlas, UV).rgb * COLOR.rgb * level;
}
