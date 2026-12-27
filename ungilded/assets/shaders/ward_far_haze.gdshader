shader_type spatial;
// Stone far up a ward street. The scene's fog would hide it, so it draws a thinner haze of its own. In the ward that is the
// smog's colour. The smog lies over the king's road and its gate too. High over them the air clears: a pale haze, and the daylight.
render_mode specular_disabled, fog_disabled;

// HouseSkins.cs defines DISSOLVES in the copy that a part of a cut house wears while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif

uniform sampler2D atlas : source_color, filter_nearest;
uniform vec3 fog_colour : source_color = vec3(0.7, 0.69, 0.59);
uniform vec3 smog : source_color = vec3(0.13, 0.13, 0.18);
/** World height at which the smog begins to thin and at which the air is clear. Only north of the ward. */
uniform vec2 clears = vec2(12.0, 19.0);
/** What the clear air's light has over the light in scenes/looks/ward.tscn, linear: from all round, from its KeyLight, from its SkyLight. */
uniform vec3 day_round = vec3(0.926, 1.007, 0.703);
uniform vec3 day_key = vec3(0.549, 0.641, 0.482);
uniform vec3 day_sky = vec3(0.683, 0.770, 0.586);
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
const vec3 TO_KEY = vec3(-0.394, 0.848, 0.355);
const vec3 TO_SKY = vec3(0.0, 0.985, 0.17);
varying float far;
varying vec3 world;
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
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	float clear = smoothstep(clears.x, clears.y, world.y) * step(world.z, -1.0);
	float h = haze * clamp((far - from) / reach, 0.0, 1.6);
	ALBEDO = paint.rgb * (1.0 - h);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 day = day_round + day_key * max(dot(up, TO_KEY), 0.0) + day_sky * max(dot(up, TO_SKY), 0.0);
	EMISSION = mix(smog, fog_colour, clear) * h + paint.rgb * (shine + (1.0 - h) * clear * day);
	ROUGHNESS = 1.0;
}
