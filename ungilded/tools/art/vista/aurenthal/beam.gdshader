// Sun through a gap in the storm. UV.x runs across from -1 to 1, UV.y up toward the gap, UV2.x is the sheet's strength.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.7, 0.36);
uniform float strength = 0.2;

float hash(float p) { return fract(sin(p * 91.7) * 4375.5); }
float soft(float p) { float f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(hash(floor(p)), hash(floor(p) + 1.0), f); }

void fragment() {
	float edge = 1.0 - smoothstep(0.35, 1.0, abs(UV.x));
	float rays = 0.72 + 0.4 * soft(UV.x * 5.0 + UV2.y + TIME * 0.05) + 0.18 * soft(UV.x * 13.0 - TIME * 0.08);
	ALBEDO = colour * strength * UV2.x * edge * rays * smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.25, 0.95, UV.y));
}
