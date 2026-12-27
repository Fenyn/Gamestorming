// Lamplight between the boards of the floor above. Now and then somebody up there walks past the lamp.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 colour : source_color = vec3(0.95, 0.6, 0.28);
uniform float strength = 1.0;
// Seconds between two walks, and metres a second.
uniform float every = 19.0;
uniform float pace = 0.8;
// On: LampWalker moves who walks, at x. Off: the shader walks somebody past on its own beat.
uniform bool led = false;
uniform float walker = -100.0;
varying float x;
void vertex() {
	x = (MODEL_MATRIX * vec4(VERTEX, 1.0)).x;
}
void fragment() {
	float who = led ? walker : -1.0 + mod(TIME + 6.0, every) * pace;
	float dark = 1.0 - 0.85 * smoothstep(0.42, 0.16, abs(x - who));
	ALBEDO = colour * strength * dark * smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
}
