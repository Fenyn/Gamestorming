// The field behind the party menu (scenes/ui/party/party_menu.tscn): blurred through the screen's
// mipmaps and darkened. The screen is linear (hdr_2d), so keep 0.13 is about 0.4 in sRGB.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float blur_level = 3.0;
uniform float keep = 0.13;

void fragment() {
	vec3 sum = vec3(0.0);
	vec2 texel = SCREEN_PIXEL_SIZE * exp2(blur_level);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			sum += textureLod(screen_texture, SCREEN_UV + vec2(float(x), float(y)) * texel, blur_level).rgb;
		}
	}
	COLOR = vec4(sum / 9.0 * keep, 1.0);
}
