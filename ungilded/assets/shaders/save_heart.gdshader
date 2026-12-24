// The crystal in the save point's sun: four flat tones by the way each face points, brightening in a slow pulse.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://assets/shaders/look_halo.gdshaderinc"

uniform vec4 deep : source_color = vec4(0.24, 0.36, 0.42, 1.0);
uniform vec4 middle : source_color = vec4(0.42, 0.58, 0.63, 1.0);
uniform vec4 light : source_color = vec4(0.66, 0.81, 0.83, 1.0);
uniform vec4 white : source_color = vec4(0.90, 0.96, 0.94, 1.0);
uniform float pulse_seconds = 3.0;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = dot(normalize(NORMAL), normalize(vec3(-0.45, 0.65, 0.6))) * 0.5 + 0.5;
	d += sin(TIME * TAU / pulse_seconds) * 0.06 + flash;
	vec3 c = d > 0.93 ? white.rgb : d > 0.76 ? light.rgb : d > 0.52 ? middle.rgb : deep.rgb;
	ALBEDO = look_halo_apply(c, world);
}
