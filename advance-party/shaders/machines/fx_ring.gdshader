// A thin bright ring on a flat particle quad (a ripple on water) or on the side of an open cylinder
// (a lab's pulse, `band` true: lit along the bottom edge and fading upward). Fades with the
// particle's colour ramp.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float sun_factor;

uniform vec4 color : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float energy = 2.0;
uniform float width : hint_range(0.01, 0.5) = 0.08;
uniform bool band = false;
uniform float night_boost = 0.0;

void fragment() {
	float a;
	if (band) {
		a = pow(clamp(1.0 - UV.y, 0.0, 1.0), 3.0);
	} else {
		float r = length(UV * 2.0 - 1.0);
		a = smoothstep(1.0 - width * 2.0, 1.0 - width, r) * (1.0 - smoothstep(1.0 - width, 1.0, r));
	}
	float e = energy * (1.0 + night_boost * (1.0 - clamp(sun_factor, 0.0, 1.0)));
	ALBEDO = color.rgb * COLOR.rgb * e;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
