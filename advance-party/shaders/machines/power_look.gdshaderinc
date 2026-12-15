// The look the power marks on the ground share: the reach rings (power_reach.gdshaderinc) and the
// pole links (power_link.gdshader). A line is a bright core with a dark rim either side, each at
// least so many pixels wide on a 1080-line screen at any distance; other heights scale them.

uniform vec4 tint : source_color = vec4(0.85, 0.45, 1.0, 1.0);
uniform float energy = 1.3;
uniform float dark_energy = 0.07;
uniform float rim_m = 0.02;
uniform float rim_px = 1.0;
uniform float line_alpha : hint_range(0.0, 1.0) = 0.95;

// Half the width of a line with its rims, in metres, for a core `core_m` metres or `core_px`
// pixels wide, whichever is wider; `aa` is metres per pixel.
float power_half_band(float core_m, float core_px, float aa, float scale) {
	return max(core_m, core_px * scale * aa) * 0.5 + max(rim_m, rim_px * scale * aa);
}

// The colour (rgb) and alpha (a) of that line `from_axis` metres from its middle.
vec4 power_line(float from_axis, float core_m, float core_px, float aa, float scale) {
	float half_line = max(core_m, core_px * scale * aa) * 0.5;
	float half_band = power_half_band(core_m, core_px, aa, scale);
	float dark = smoothstep(half_line, half_line + aa, from_axis);
	return vec4(tint.rgb * mix(energy, dark_energy, dark), line_alpha * (1.0 - smoothstep(half_band, half_band + aa, from_axis)));
}
