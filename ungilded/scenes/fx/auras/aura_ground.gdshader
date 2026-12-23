// The floor inside a lasting aura. COLOR marks the sides of a square where the aura ends (east, west, north, south),
// UV2.x is the distance in squares from its source.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

const float PIXELS = 16.0;

uniform vec4 tint : source_color = vec4(0.5, 0.6, 0.2, 1.0);
uniform vec4 rim : source_color = vec4(0.7, 0.8, 0.3, 1.0);
uniform int motion = 0; // 0 haze, 1 rings, 2 glow
uniform float fill : hint_range(0.0, 1.0) = 0.2;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.5;
uniform float speed = 0.35;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D board : hint_screen_texture, repeat_disable, filter_linear_mipmap;
varying vec3 place;

float dice(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float cloud(vec2 p) {
	vec2 cell = floor(p), in_cell = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(dice(cell), dice(cell + vec2(1, 0)), in_cell.x),
		mix(dice(cell + vec2(0, 1)), dice(cell + vec2(1, 1)), in_cell.x), in_cell.y);
}

float drift(vec2 p, vec2 way) {
	return cloud(p + way) * 0.6 + cloud(p * 2.1 - way * 1.4 + 7.0) * 0.4;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = (floor(place.xz * PIXELS) + 0.5) / PIXELS;
	vec2 uv = at - floor(place.xz);
	float haze = drift(at * 0.8, vec2(TIME * speed, TIME * speed * 0.6));
	float density;
	if (motion == 1) {
		float along = fract(UV2.x / 2.6 - TIME * speed / 2.6 + haze * 0.18);
		density = 0.28 + 0.72 * smoothstep(0.62, 0.86, along) * (1.0 - smoothstep(0.92, 1.0, along));
	} else if (motion == 2) {
		density = 0.2 + 0.8 * smoothstep(0.38, 0.8, haze);
	} else {
		density = smoothstep(0.3, 0.72, haze);
	}
	// Steps instead of a smooth fade, like the sprites.
	density = floor(density * 5.0 + 0.5) / 5.0;

	vec4 gaps = vec4(1.0 - uv.x, uv.x, 1.0 - uv.y, uv.y) + (1.0 - step(0.5, COLOR)) * 9.0;
	float gap = min(min(gaps.x, gaps.y), min(gaps.z, gaps.w));
	float line = step(gap, 1.0 / PIXELS);
	float under = step(gap, 2.0 / PIXELS) - line; // a dark line inside the edge, for pale floors
	float glow = floor((1.0 - smoothstep(0.0, 0.5, gap)) * 4.0) / 4.0;
	// The edge thins and thickens as it drifts, so it reads as part of the aura and not as a board marker.
	float broken = mix(0.35, 1.0, smoothstep(0.38, 0.55, drift(at * 1.7, vec2(TIME * 0.3))));

	float body = fill * density + rim_strength * 0.3 * glow;
	float border = rim_strength * broken * line;
	// An aura is no brighter than its place: in a dark sewer it stays as faint as on a lit floor.
	float light = dot(textureLod(board, SCREEN_UV, 5.0).rgb, vec3(0.3, 0.55, 0.15)) / 0.05;
	light = clamp(light, 0.22, 1.0);
	ALBEDO = mix(1.0, light, 1.0 - 0.35 * line) * mix(mix(tint.rgb, rim.rgb, clamp(line + glow * 0.5, 0.0, 1.0)), tint.rgb * 0.3, under);
	ALPHA = clamp(max(max(body, border), under * rim_strength * broken * 0.8), 0.0, 1.0) * strength;
}
