// The drain's water: dark green-brown, with thin ripples that drift and change slowly, scum along the stones, and the skin's faint glints.
// Everything lies on a grid of texels_per_metre and in flat tones, as the ground beside it does.
// It is solid and writes depth: the pit under it is deep, and the look of the whole picture would darken it as such.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D skin : source_color, filter_nearest, repeat_enable;
uniform vec3 deep : source_color = vec3(0.105, 0.102, 0.066);
uniform vec3 murk : source_color = vec3(0.135, 0.13, 0.084);
uniform vec3 sheen : source_color = vec3(0.188, 0.182, 0.122);
uniform vec3 scum : source_color = vec3(0.27, 0.25, 0.165);
uniform vec3 wet : source_color = vec3(0.055, 0.054, 0.04);
uniform float metres_per_second = 0.02;
uniform float texels_per_metre = 64.0;
uniform vec2 size_metres = vec2(3.0, 6.0);
// Metres of the sheet that lie under the stones: west, north, east, south.
uniform vec4 under = vec4(0.17, 0.0, 0.0, 0.0);
uniform float scum_metres = 0.13;

float dots(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(dots(i), dots(i + vec2(1.0, 0.0)), f.x), mix(dots(i + vec2(0.0, 1.0)), dots(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float beat = floor(TIME * 6.0) / 6.0;
	vec2 m = (floor(UV * size_metres * texels_per_metre) + 0.5) / texels_per_metre;
	float slid = floor(TIME * metres_per_second * texels_per_metre) / texels_per_metre;
	vec2 down = vec2(0.0, slid);
	// Where two slow fields meet halfway their edges make long thin ripples across the flow.
	vec2 bent = m - down + vec2(0.0, 0.16 * (field(m * 1.7 + vec2(beat * 0.05, 0.0)) - 0.5));
	float broad = field(bent * vec2(0.8, 1.5) + vec2(beat * 0.03, 0.0));
	float ripple = field(bent * vec2(1.3, 6.5) + vec2(beat * 0.09, -beat * 0.05));
	vec3 c = broad > 0.42 ? murk : deep;
	if (abs(ripple - 0.5) < 0.035 * smoothstep(0.35, 0.7, broad)) c = sheen;
	vec4 glint = texture(skin, vec2(UV.x, UV.y - slid / size_metres.y));
	c = mix(c, glint.rgb, glint.a * step(0.3, abs(UV.x - 0.5) < 0.42 ? 1.0 : 0.0));
	// Scum gathers in a ragged band, with a dark wet line between it and the stones.
	vec2 near = min(m - under.xy, size_metres - under.zw - m);
	float off = min(near.x, near.y);
	float reach = scum_metres * (0.35 + 1.3 * field(m * 3.0 - down) + 0.5 * (field(m * 14.0 - down) - 0.5));
	if (off < reach) c = field(m * vec2(17.0, 17.0) - down) > 0.42 ? scum : murk;
	if (off < reach * 0.35) c = scum * 0.72;
	if (off < 0.03) c = wet;
	ALBEDO = c;
	// In a house's shadow it stays water and does not go black.
	EMISSION = c * 0.12;
	ROUGHNESS = 1.0;
}
