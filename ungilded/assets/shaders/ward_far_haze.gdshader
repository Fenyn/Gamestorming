shader_type spatial;
// Stone far up a ward street. The scene's fog would hide it, so it draws a thinner haze of its own in the same colour.
render_mode specular_disabled, fog_disabled;

// HouseSkins.cs defines DISSOLVES in the copy that a part of a cut house wears while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif

uniform sampler2D atlas : source_color, filter_nearest;
uniform vec3 fog_colour : source_color = vec3(0.7, 0.69, 0.59);
/** Metres from the camera at which the haze begins. */
uniform float from = 15.0;
/** Metres past that at which it reaches its strength. It goes on to 1.6 times that. */
uniform float reach = 15.0;
uniform float haze : hint_range(0.0, 0.6) = 0.47;
/** How much the paint shines by itself, for flames and lantern glass. */
uniform float shine = 0.0;
/** Turns the paint down, for a window that is brighter than the street round it. */
uniform float tone : hint_range(0.0, 1.0) = 1.0;
/** Soot on a road along z: how dark it gets. It lies in broad patches over the steps and gathers at the sides. */
uniform float soot : hint_range(0.0, 1.0) = 0.0;
/** The middle of the road, x in the model's metres. */
uniform float middle = 23.0;
varying float far;
varying vec3 at;

float speck(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(speck(i), speck(i + vec2(1, 0)), f.x), mix(speck(i + vec2(0, 1)), speck(i + vec2(1, 1)), f.x), f.y);
}

float grime(vec3 p) {
	// Up a riser counts as further along the road, so that a patch runs on from step to step.
	vec2 q = floor(vec2(p.x, p.z - p.y) * 64.0) / 64.0;
	float broad = cloud(q * vec2(0.45, 0.6)) * 0.65 + cloud(q * vec2(1.3, 1.7) + 7.3) * 0.35;
	float side = smoothstep(1.2, 3.4, abs(q.x - middle + cloud(q.yy * 0.7) - 0.5));
	float s = smoothstep(0.35, 0.95, broad * 0.8 + side * 0.45) + (cloud(q * 16.0) - 0.5) * 0.14;
	return floor(clamp(s, 0.0, 1.0) * 5.0 + 0.5) / 5.0;
}

void vertex() {
	at = VERTEX;
	far = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
#ifdef DISSOLVES
	if (house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) {
		discard;
	}
#endif
	vec4 paint = texture(atlas, UV);
	if (paint.a < 0.5) discard;
	paint.rgb *= tone;
	if (soot > 0.0) paint.rgb *= 1.0 - soot * grime(at);
	float h = haze * clamp((far - from) / reach, 0.0, 1.6);
	ALBEDO = paint.rgb * (1.0 - h);
	EMISSION = fog_colour * h + paint.rgb * shine;
	ROUGHNESS = 1.0;
}
