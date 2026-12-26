// Smoke and cloud from overlapping balls that fade to nothing at the rim.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform float lift = 1.0;
varying vec3 up;
varying vec4 tone;

void vertex() {
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tone = COLOR;
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tone.rgb * mix(0.72, 1.18, smoothstep(-0.6, 0.9, up.y)) * lift;
	ALPHA = tone.a * smoothstep(0.05, 0.85, face);
}
