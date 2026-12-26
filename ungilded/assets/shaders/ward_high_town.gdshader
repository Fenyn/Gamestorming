shader_type spatial;
// The high town over the gate, as the lower ward sees it: the tiles and the sunlight of the ridge view, in the ward's own haze.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 fog_colour : source_color = vec3(0.7, 0.69, 0.59);
/** Where the light comes from. */
uniform vec3 sun = vec3(0.76, 0.52, 0.34);
uniform vec3 sun_colour = vec3(1.3, 1.08, 0.78);
uniform vec3 sky_light = vec3(0.42, 0.47, 0.54);
uniform vec3 ground_light = vec3(0.24, 0.24, 0.25);
/** The haze on the towers, and lower down where the smoke of the wards lies. Heights in the model's metres. */
uniform float haze : hint_range(0.0, 1.0) = 0.18;
uniform float haze_low : hint_range(0.0, 1.0) = 0.5;
uniform float low = 66.0;
uniform float high = 77.0;
/** How much a lit window shines. */
uniform float glow = 1.1;
varying flat float layer;
varying float height;

void vertex() {
	layer = UV2.x;
	height = VERTEX.y;
}

void fragment() {
	vec4 t = texture(tiles, vec3(UV, layer));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 c = t.rgb * COLOR.rgb * (mix(ground_light, sky_light, n.y * 0.5 + 0.5) + sun_colour * max(dot(n, normalize(sun)), 0.0) * COLOR.a);
	c = mix(c, t.rgb * glow, t.a);
	ALBEDO = mix(c, fog_colour, mix(haze_low, haze, smoothstep(low, high, height)));
}
