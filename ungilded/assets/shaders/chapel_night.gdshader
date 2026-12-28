// The old chapel's shining parts at night: dim glass, holes where the glass is gone, and candle flames that flicker.
shader_type spatial;
render_mode unshaded, cull_disabled;
// HouseSkins.cs defines DISSOLVES in the copy that a cut wall wears while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif
uniform sampler2D atlas : source_color, filter_nearest;
uniform vec3 glass = vec3(0.45, 0.55, 0.8);
// RoomGloom.cs: the glass goes up and down with the room. The flames do not.
uniform float day = 1.0;
// Whether the empty middle of the broken window, one flat pale colour in the atlas, is open.
uniform bool broken = false;
// Where the atlas keeps its flame: x, y, width, height in pixels.
const vec4 FLAME = vec4(464.0, 128.0, 48.0, 32.0);
varying float flame;
varying float beat;
void vertex() {
	vec2 p = UV * 512.0 - FLAME.xy;
	flame = step(-0.5, p.x) * step(p.x, FLAME.z + 0.5) * step(-0.5, p.y) * step(p.y, FLAME.w + 0.5);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float own = floor(w.x * 5.0) * 1.7;
	beat = 0.9 + 0.06 * sin(TIME * 5.1 + own) + 0.05 * sin(TIME * 8.3 + own * 2.0);
}
void fragment() {
#ifdef DISSOLVES
	if (house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) discard;
#endif
	vec3 c = texture(atlas, UV).rgb * COLOR.rgb;
	if (broken && flame < 0.5 && distance(c, vec3(0.27, 0.33, 0.38)) < 0.09) discard;
	ALBEDO = c * (flame > 0.5 ? vec3(beat) : glass * day);
}
