// The ground a power pole reaches: every point within INSTANCE_CUSTOM.x metres of a cell centre of
// the pole's footprint, whose half span between its outer cell centres is INSTANCE_CUSTOM.yz. Drawn
// on a flat plane over that ground. Each ring is drawn in two passes: power_reach.gdshader washes
// the inside and power_reach_line.gdshader draws the edge (power_look.gdshaderinc) where no ring's
// wash has drawn. So many rings show one wash and the edge of their union.

#include "res://shaders/machines/power_look.gdshaderinc"

uniform float line_m = 0.08;
uniform float line_px = 3.0;
uniform float wash_alpha : hint_range(0.0, 1.0) = 0.04;

varying vec2 v_from_centre;
varying flat vec3 v_reach;

void vertex() {
	v_from_centre = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - MODEL_MATRIX[3].xz;
	v_reach = INSTANCE_CUSTOM.xyz;
}

// Signed metres from the edge of the reach, negative inside.
float reach_edge(vec2 from_centre, vec3 reach) {
	return length(max(abs(from_centre) - reach.yz, vec2(0.0))) - reach.x;
}

// Half the width of the edge line with its rims, in metres, at this pixel; `aa` is metres per pixel.
float reach_half_band(float aa, float scale) {
	return power_half_band(line_m, line_px, aa, scale);
}
