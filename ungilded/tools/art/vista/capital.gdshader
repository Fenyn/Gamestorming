// The Capital's faces: painted tiles, a soot tint in COLOR, the smog that lies in the wards, then the haze of distance.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 city;
uniform float smog_radius = 400.0;
uniform float smog_top = 100.0;
uniform float smog = 0.3;
uniform vec3 smog_colour : source_color = vec3(0.4, 0.35, 0.33);
uniform float haze_range = 7000.0;
uniform vec3 haze_colour : source_color = vec3(0.69, 0.8, 0.89);

varying vec3 at;
varying flat float layer;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	layer = UV2.x;
}

void fragment() {
	float d = distance(at, CAMERA_POSITION_WORLD);
	vec3 c = texture(tiles, vec3(UV, layer)).rgb * COLOR.rgb;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float near = 1.0 - smoothstep(smog_radius * 0.55, smog_radius, distance(at.xz, city.xz));
	float low = exp(-max(at.y - city.y - smog_top * 0.6, 0.0) / (smog_top * 0.25));
	float grey = smog * near * low;
	float haze = 1.0 - exp(-d / haze_range);
	ALBEDO = c * (1.0 - grey) * (1.0 - haze);
	EMISSION = mix(smog_colour * grey * 0.8, haze_colour, haze);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
