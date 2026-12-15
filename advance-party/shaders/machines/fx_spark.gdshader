// Small hot points on particle billboards: build sparks, embers. Added to what is behind them and
// bright enough to bloom.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/machines/fx_common.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.6, 0.25, 1.0);
uniform float energy = 4.0;

void vertex() {
	MODELVIEW_MATRIX = fx_billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0, 1.0, vec3(0.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 2.0) * COLOR.a;
	ALBEDO = color.rgb * COLOR.rgb * energy;
	ALPHA = a;
}
