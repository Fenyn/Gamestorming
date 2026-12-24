// The screen pass at the contact that starts a fight (scenes/story/battle_cut.tscn, BattleCut.cs):
// a radial zoom blur toward `center`, a vignette that closes in on it, and a flash. The flash is
// an exposure pulse: it multiplies the light by 1 + flash * flash_gain, so black stays black and
// lit stone brightens. The project draws 2D in linear light (hdr_2d), so the screen it reads and the
// colour it writes are linear: the vignette's factor 0.5 is about 0.73 in sRGB.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
// The contact point on screen, 0..1 from the top left.
uniform vec2 center = vec2(0.5);
// Share of the way toward the centre the farthest blur sample reaches.
uniform float blur_strength = 0.0;
uniform int blur_samples = 12;
// Radius of the clear area, where 1 reaches a screen corner from the screen's middle, and the
// width of the ramp to black beyond it.
uniform float vignette_radius = 1.0;
uniform float vignette_feather = 0.5;
uniform float flash = 0.0;
// Exposure gain at flash 1: flash 0.07 at gain 6 multiplies the light by 1.42.
uniform float flash_gain = 6.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 toward = center - uv;
	vec3 sum = vec3(0.0);
	int samples = max(blur_samples, 1);
	for (int i = 0; i < samples; i++) {
		float t = samples > 1 ? float(i) / float(samples - 1) : 0.0;
		sum += textureLod(screen_texture, uv + toward * blur_strength * t, 0.0).rgb;
	}
	vec3 color = sum / float(samples);
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float reach = length((uv - center) * aspect) / length(aspect * 0.5);
	color *= 1.0 - smoothstep(vignette_radius, vignette_radius + vignette_feather, reach);
	COLOR = vec4(color * (1.0 + flash * flash_gain), 1.0);
}
