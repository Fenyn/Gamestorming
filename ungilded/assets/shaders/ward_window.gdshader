shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// HouseSkins.cs defines DISSOLVES in the copy that a part of a cut house wears while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif

// A window that looks across an alley: the wall opposite, and smoke that drifts between.
uniform sampler2D neighbour : source_color, filter_nearest, repeat_enable;
// Metres from the glass to the wall opposite and to the smoke.
uniform float wall_depth = 3.0;
uniform float smoke_depth = 1.1;
// The picture's size in metres, and where its top left corner lies from the middle of the glass.
uniform vec2 picture = vec2(6.0, 6.0);
uniform vec2 corner = vec2(0.02, 0.0);
uniform vec3 smoke_colour : source_color = vec3(0.29, 0.267, 0.278);
uniform float smoke = 0.55;
uniform vec2 drift = vec2(0.11, 0.2);
uniform float brightness = 0.8;

varying vec3 on_glass;
varying vec3 eye;

void vertex() {
	on_glass = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
#ifdef DISSOLVES
	if (house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) {
		discard;
	}
#endif
	vec3 ray = on_glass - eye;
	if (ray.z > -0.001) discard;
	vec2 at = eye.xy + ray.xy * ((-wall_depth - eye.z) / ray.z) - corner;
	vec2 uv = vec2(at.x, -at.y) / picture;
	vec3 c = texture(neighbour, uv).rgb;
	// Only the first copy of the picture has its lamp lit.
	if (floor(uv) != vec2(0.0) && c.r > 0.35) c *= 0.12;
	c *= brightness;
	vec2 s = floor((eye.xy + ray.xy * ((-smoke_depth - eye.z) / ray.z)) * 32.0) / 32.0;
	s -= drift * TIME;
	float n = noise(s * vec2(1.6, 1.1)) * 0.65 + noise(s * vec2(4.0, 2.6) + 7.0) * 0.35;
	ALBEDO = mix(c, smoke_colour, floor(smoothstep(0.35, 0.8, n) * 3.99) / 3.0 * smoke);
}
