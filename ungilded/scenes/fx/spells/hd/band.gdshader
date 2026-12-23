// A strip bent into a ring or crescent. UV.x runs along it, UV.y across it.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 2.0;
uniform float amount = 0.0;
// The lit window along the strip. A full ring keeps head at 1 and tail at 0.
uniform float head = 1.0;
uniform float tail = 0.0;
uniform float taper : hint_range(0.0, 1.0) = 0.0;
uniform float breakup : hint_range(0.0, 1.5) = 0.4;
uniform float along_scale = 2.0;
uniform float flow = 0.0;
uniform float hard = 0.0;
uniform float ticks = 0.0;
// Hides some of the floor under the line, so it still reads on a bright one.
uniform float cover : hint_range(0.0, 1.0) = 0.4;
// A dark edge on both sides of the line, so it reads across a body of any colour.
uniform float edge : hint_range(0.0, 1.0) = 0.0;
// 1 stands the strip up to face the camera, turned by tilt.
uniform float upright : hint_range(0.0, 1.0) = 0.0;
uniform float tilt = 0.0;
uniform float camera_pull = 0.0;
// Metres the arc is moved back along its own middle, so a cut crosses its origin.
uniform float through = 0.0;

void vertex() {
	if (upright > 0.5) {
		float size = length(MODEL_MATRIX[0].xyz);
		vec2 flat_point = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * (VERTEX.xz - vec2(0.0, through)) * size;
		vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		centre.xyz += normalize(-centre.xyz) * camera_pull;
		MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
		VERTEX = vec3(flat_point, 0.0);
	}
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float span = max(0.001, head - tail);
	float place = (UV.x - tail) / span;
	float window = step(0.0, place) * step(place, 1.0);
	float narrow = mix(1.0, sqrt(max(0.0, sin(clamp(place, 0.0, 1.0) * 3.14159))), taper);
	// A cut that has only begun is short, so it is thin too.
	if (upright > 0.5) narrow *= smoothstep(0.0, 0.5, span);
	float inner = across / mix(1.0, 0.7, step(0.001, edge));
	float line = smoothstep(narrow, narrow * mix(0.0, 0.8, hard), inner);
	float speck = texture(noise, vec2(UV.x * along_scale + flow, UV.y * 0.35 + flow * 0.3)).r;
	float whole = clamp(1.0 - breakup * (1.0 - smoothstep(0.3, 0.75, speck)) , 0.0, 1.0);
	line *= whole;
	if (ticks > 0.0) line *= mix(1.0, step(0.35, abs(fract(UV.x * ticks) * 2.0 - 1.0)), 0.85);
	float hot = smoothstep(0.55 * narrow, 0.0, inner) * smoothstep(0.2, 0.7, speck + 0.2);
	float lit = line * window * amount;
	ALBEDO = mix(tint.rgb, core.rgb, hot) * energy * lit;
	ALPHA = max(clamp(lit, 0.0, 1.0) * cover, edge * step(0.25, whole) * window * clamp(amount, 0.0, 1.0));
}
