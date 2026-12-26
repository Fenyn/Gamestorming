// The skin on the drain: thin scum at the sides and a few faint glints, sliding slowly toward the drop.
shader_type spatial;
render_mode specular_disabled, depth_draw_never;

uniform sampler2D skin : source_color, filter_nearest, repeat_enable;
uniform vec3 murk : source_color = vec3(0.075, 0.066, 0.05);
uniform float metres_per_second = 0.02;
uniform float texels_per_metre = 64.0;
uniform float length_metres = 6.0;

void fragment() {
	float slid = floor(TIME * metres_per_second * texels_per_metre) / texels_per_metre;
	vec4 c = texture(skin, vec2(UV.x, UV.y - slid / length_metres));
	ALBEDO = mix(murk, c.rgb, c.a);
	ALPHA = 0.96;
	ROUGHNESS = 1.0;
}
