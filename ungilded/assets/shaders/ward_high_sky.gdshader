shader_type spatial;
// The clear sky behind the high town: the ward's haze at the foot, clean blue over the palace.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 fog_colour : source_color = vec3(0.7, 0.69, 0.59);
uniform vec3 pale : source_color = vec3(0.48, 0.59, 0.65);
uniform vec3 blue : source_color = vec3(0.18, 0.34, 0.5);
/** Heights in the model's metres: where the haze ends, and where the sky is at its bluest. */
uniform float low = 85.0;
uniform float middle = 110.0;
uniform float high = 145.0;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	ALBEDO = mix(mix(fog_colour, pale, smoothstep(low, middle, height)), blue, smoothstep(middle, high, height));
}
