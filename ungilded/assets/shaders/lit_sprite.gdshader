// Lit pixel billboard for unit and actor sprites, set as the material override of
// billboard_sprite.tscn. BillboardSpriteAnimator binds the drawn page to sprite_tex and keeps
// feet_y. Sprite3D passes its modulate as the vertex colour, so the look's sprite tint and the hit
// flashes still multiply the albedo.
//
// The sprite takes the scene's lights and ambient with the stock diffuse, as the stone around it
// does. Its normal leans from world up toward the camera (face_camera), is tipped toward the
// camera's right at the body's right edge and its left at the left edge (bend), and is tipped again
// by the slope of the frame's normal page (normal_tex, x right, y up), so a torch and the look's sky
// ambient shade the shape of each limb. With light_on_axis each pixel takes its light and shadow at
// the point of the body's upright axis at its own height, and no lower than just above the feet:
// a light's direction and falloff change from feet to head, so a lantern at the hip lights the legs
// more than the head, and the line of a wall's shadow crosses the body at the height it would.
//
// In a shadow pass the quad stands upright with its feet on the floor, turns to face the light and
// moves shadow_push behind its axis, along the ground away from the light. The shadow is the full
// silhouette from any side, and no point of the axis falls in the sprite's own shadow.
//
// Death erosion (death_progress above 0; the token sets it as a creature dies): each texel of the
// frame has a threshold in [0, 1) and is discarded once death_progress passes it, in the shadow pass
// too. A texel still whole beside a discarded one and about to go is the edge: it glows death_edge.
// SpriteErosion.cs and tools/vfx/death_dust/build_death_dust.gd compute the same threshold, so the
// dust leaves from the texels this discards: change erosion_threshold in all three.
//
// Rim (rim_light above 0; FieldCreatureLook sets it on field creatures only): a point or spot light
// behind or beside the body, as the camera sees it, lights the edge that faces it. Per light, an
// edge texel glows when the light's direction on screen points out through that edge (right, left
// or top) and the texel's tilt (the body bend and the normal page's slope) points within rim_aim
// of it, so only the stretch of contour turned to the light glows: short runs, never the whole
// outline. A texel one texel thick across the edge (a tail, a whisker) takes none, and neither
// does a texel lower than rim_floor above the feet. The rim is that light's own colour and falloff,
// times rim_light, on the sprite's albedo. At the default 0 neither branch runs and every other
// sprite draws as before.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_disable;
uniform bool has_normal_tex = false;
// Tip of the normal by the page's slope, against the base normal's 1.
uniform float normal_share : hint_range(0.0, 2.0) = 1.0;
// Lean of the base normal from world up (0) to the camera (1).
uniform float face_camera : hint_range(0.0, 1.0) = 0.0;
// Share of a light that reaches past the side of the body facing it (0 is plain Lambert).
uniform float wrap : hint_range(0.0, 1.0) = 0.0;
// A point or spot light's falloff climbs without limit toward the bulb, so a body against a torch's
// wall (the bulb a hand's width from its head) went white and bloomed. Per light, the largest
// colour channel of what reaches a facing white texel passes untouched up to light_knee and is then
// squeezed so it never passes light_cap. The unit is linear light in the largest channel of energy
// times colour times falloff (LIGHT_COLOR carries energy times PI, removed below): the sewer torch
// gives 3.5 at 1 m and passes 1 at about 2.4 m, the hand lantern (0.6) passes 1 at 0.7 m. With a
// knee of 1 and a cap of 2 the lantern's hip light drops from 2.9 to 1.9 and its head light (0.7)
// is untouched, and the torch-wall head (33) becomes a hot orange. Directional light is not capped.
uniform float light_knee = 1.0;
uniform float light_cap = 2.0;

// Sideways tip of the normal at the body's edges, against the base normal's 1.
uniform float bend : hint_range(0.0, 1.0) = 0.6;
// Metres from the sprite's anchor to the edge of the bend.
uniform float body_half_width = 0.4;
uniform bool light_on_axis = false;
// Height of the feet in the sprite's own space, metres.
uniform float feet_y = 0.0;
// Shift of the drawing in its own plane, metres, that puts the feet on their point of the ground from a high camera
// (BillboardSpriteAnimator.Feet.cs). The shadow and the light on the body leave it out.
uniform vec2 drawn_shift = vec2(0.0);
// Metres above the feet of the lowest point the sprite takes its light at, clear of the floor's depth.
uniform float feet_lift = 0.05;
// Metres the shadow caster stands behind the sprite's axis, away from the light.
uniform float shadow_push = 0.1;
// For a page with several bodies side by side: the shadow caster keeps the picture's own plane, so that each shadow starts at
// its body's feet. Turned to the light, a body off the middle of the page would cast from a place nobody stands on.
uniform bool shadow_in_plane = false;
// Dims the pale colours of the page more than the dark ones, so that skin keeps its steps in a strong light. 0 leaves all as drawn.
uniform float pale_ease = 0.0;
// Metres the quad moves toward the camera, in its place and its depth, so a sprite pinned to a body draws over it.
uniform float toward_camera = 0.0;

// 0 draws the sprite whole; 1 discards every texel.
uniform float death_progress : hint_range(0.0, 1.0) = 0.0;
// Top-left texel of the drawn frame in the page, and the frame's size in texels (zero: the page).
uniform vec2 death_origin = vec2(0.0);
uniform vec2 death_frame = vec2(0.0);
// Direction the front moves, in frame texels (x right, y down), and the dot product of a texel
// centre with it at the first and the last opaque texel.
uniform vec2 death_dir = vec2(0.0, -1.0);
uniform vec2 death_span = vec2(-1.0, 0.0);
// Weights of the sweep, the cluster noise and the per-texel grain in the threshold (sum 1).
uniform vec3 death_mix = vec3(0.65, 0.3, 0.05);
// Cluster size in texels. A power of two keeps the noise bit-exact in the C# mirror.
uniform float death_cell = 4.0;
uniform int death_seed = 0;
// Lowest and highest weighted sum over the frame's opaque texels, which map to 0 and 1: the first
// texel goes as the erosion starts and the last as it ends.
uniform vec2 death_range = vec2(0.0, 1.0);
// The edge's glow. FFB871 at 0.64 shows as FFD08A gold through the sewer look's Filmic tonemap at
// exposure 1.4; a paler colour or more energy tonemaps to cream.
uniform vec4 death_edge : source_color = vec4(1.0, 0.722, 0.443, 1.0);
uniform float death_edge_energy = 0.64;
// How far ahead of death_progress a texel's threshold may be for it to glow: only the texels about
// to go light up, not every texel beside an old hole.
uniform float death_edge_lead = 0.1;

uniform float rim_light = 0.0;
// The same for a directional light, such as a moon behind the body. The look sets it (LookScene.KeyRim).
uniform float rim_key = 0.0;
// In a fight, so that the fighters stand out (FighterPop.cs): x the share the darkest colours lose, y the light the middle
// colours gain, z the least rim_key. All 0 outside one.
global uniform vec4 fight_sprite;
// Share of the ambient light the sprite takes. Below 1 a body away from the lamps sinks into the dusk, and a lamp lifts it out. The look sets it
// (LookScene.SpriteAmbient).
uniform float ambient_share : hint_range(0.0, 1.0) = 1.0;
// The same for the lamps (LookScene.SpriteLamps): pale clothes and skin take more of a lamp than the stone round them.
uniform float lamp_share : hint_range(0.0, 1.0) = 1.0;
// A spell's contact: its colour lies over the drawing by the alpha's share. Past half it also fills the darks, for a blow.
uniform vec4 struck = vec4(0.0);
// Share of the body gone from sight, from the feet up. For a spell that hides its target.
uniform float unseen : hint_range(0.0, 1.0) = 0.0;
// Share of the color gone, for a dead hero.
uniform float drained : hint_range(0.0, 1.0) = 0.0;
// Second colouring (coat above 0): each of the listed colours becomes its partner. The change crosses
// the page from its left edge, the back of the body, texel by texel. Colours are linear.
uniform float coat : hint_range(0.0, 1.0) = 0.0;
uniform vec3 coat_from[8];
uniform vec3 coat_to[8];
uniform int coat_count = 0;
// Colours of the page that show as drawn without any light on them, such as eyes in a dark hood. Colours are linear.
uniform vec3 unlit_colours[4];
uniform int unlit_count = 0;
// What a big effect left on the body (UnitVisual3D.TakeMark): 0 nothing, 1 soot, 2 frost, 3 sparks and singes, 4 dust.
uniform int mark_kind = 0;
// x the share covered, y how hot it still is, z the share of a black shape with a bright edge, for lightning.
uniform vec3 mark_state = vec3(0.0);
uniform vec4 mark_dark : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 mark_pale : source_color = vec4(1.0);
uniform vec4 mark_glow : source_color = vec4(1.0);
// The side the effect came from on screen, x right and y up.
uniform vec2 mark_from = vec2(0.0);
uniform float mark_height = 1.6;
// Metres above the feet below which no texel takes the rim, so the gaps between legs stay dark.
uniform float rim_floor = 0.0;
// A light lights the rim while the view-space z of the unit vector to it is under this: behind the
// body (negative) or beside it (near 0), not in front.
uniform float rim_front_limit = 0.3;
// Least length of that unit vector's on-screen part: a light straight behind lights no edge.
uniform float rim_side_min = 0.2;
// Least cosine between an edge texel's tilt and the light's direction on screen.
uniform float rim_aim = 0.8;

// The creatures that stand in the space of the body this sprite is a row of: xyz the feet in the world, w the height.
// A row behind one of them is darker around it, from full at crowd_reach.x metres from its axis to none at crowd_reach.y.
uniform vec4 crowd[4];
uniform int crowd_count = 0;
uniform float crowd_shade : hint_range(0.0, 1.0) = 0.6;
uniform vec2 crowd_reach = vec2(0.3, 0.75);

#include "res://assets/shaders/sprite_stand.gdshaderinc"

varying vec3 stand;
varying float across;
// The rim's edge texels: x a right edge, y a left edge, z a top edge (as the camera sees them).
varying vec3 rim_edges;
// The texel's tilt on screen (x right, y up): the body bend and the normal page's slope.
varying vec2 rim_tilt;
// x: the vertex's height above the anchor; y: the lowest height the sprite takes its light at.
varying vec2 heights;
varying vec3 anchor;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

// Integer hash of a lattice point, as 24 bits in [0, 1): exact in float on the GPU and in C#.
float erosion_unit(uint x, uint y, uint seed) {
	uint h = (x * 73856093u) ^ (y * 19349663u) ^ (seed * 83492791u);
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	h *= 3266489917u;
	h ^= h >> 16u;
	return float(h >> 8u) / 16777216.0;
}

// Value noise on a grid of death_cell texels, sampled at the texel centre.
float erosion_noise(vec2 texel, uint seed) {
	vec2 f = (texel + 0.5) / death_cell;
	vec2 i = floor(f);
	vec2 u = f - i;
	u = u * u * (3.0 - 2.0 * u);
	uint x = uint(i.x);
	uint y = uint(i.y);
	float a = erosion_unit(x, y, seed);
	float b = erosion_unit(x + 1u, y, seed);
	float c = erosion_unit(x, y + 1u, seed);
	float d = erosion_unit(x + 1u, y + 1u, seed);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// The progress at which the frame texel goes.
float erosion_threshold(vec2 texel) {
	uint seed = uint(death_seed);
	float sweep = clamp((dot(texel + 0.5, death_dir) - death_span.x) / max(death_span.y - death_span.x, 0.001), 0.0, 1.0);
	float noise = erosion_noise(texel, seed + 1u);
	float grain = erosion_unit(uint(texel.x), uint(texel.y), seed);
	float sum = sweep * death_mix.x + noise * death_mix.y + grain * death_mix.z;
	return clamp((sum - death_range.x) / max(death_range.y - death_range.x, 0.001), 0.0, 0.99999);
}

// True for an opaque frame texel that has gone.
bool erosion_gone(vec2 texel, vec2 frame) {
	if (texel.x < 0.0 || texel.y < 0.0 || texel.x >= frame.x || texel.y >= frame.y) {
		return false;
	}
	return texelFetch(sprite_tex, ivec2(texel + death_origin), 0).a >= 0.5 && erosion_threshold(texel) < death_progress;
}

void vertex() {
	across = VERTEX.x - drawn_shift.x;
	mat4 camera = MAIN_CAM_INV_VIEW_MATRIX;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	heights = vec2((VERTEX.y - drawn_shift.y) * scale.y, feet_y * scale.y + feet_lift);
	anchor = (VIEW_MATRIX * vec4(origin, 1.0)).xyz;
	bool shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, camera[3].xyz) > 0.001
		|| distance(INV_VIEW_MATRIX[2].xyz, camera[2].xyz) > 0.001;
	// An orthographic (directional) pass looks down -Z; a perspective (omni) one from its origin.
	bool directional = PROJECTION_MATRIX[3][3] > 0.5;
	if (shadow_pass) {
		VERTEX.xy -= drawn_shift;
		vec3 to_light = directional ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - origin;
		to_light.y = 0.0;
		vec3 back = length(to_light) > 0.001 ? normalize(to_light) : normalize(camera[2].xyz * vec3(1.0, 0.0, 1.0));
		vec3 up = vec3(0.0, 1.0, 0.0);
		// The quad's right stays the camera's right. Facing the light alone puts the sprite's right on
		// the light's right, which is the camera's left for a light beyond the sprite, and the shadow
		// comes out mirrored.
		vec3 right = cross(up, back);
		if (dot(right, camera[0].xyz) < 0.0) {
			right = -right;
		}
		vec3 stands = origin - back * shadow_push;
		if (shadow_in_plane) {
			right = normalize(camera[0].xyz * vec3(1.0, 0.0, 1.0));
			back = cross(right, up);
		}
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(back, 0.0), vec4(stands, 1.0));
	} else {
		// Full billboard to the camera, as BaseMaterial3D draws it.
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			camera[0],
			camera[1],
			camera[2],
			vec4(origin + camera[2].xyz * toward_camera, 1.0));
	}
	MODELVIEW_MATRIX *= mat4(
		vec4(scale.x, 0.0, 0.0, 0.0),
		vec4(0.0, scale.y, 0.0, 0.0),
		vec4(0.0, 0.0, scale.z, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	stand = shadow_pass ? vec3(-10.0) : stand_at((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, anchor, origin,
		(VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, toward_camera, PROJECTION_MATRIX);
}

// Share of the row's colour that stays at a point of the view, behind the creatures in the crowd.
float crowd_light(vec3 point, mat4 view_matrix) {
	float shade = 0.0;
	for (int i = 0; i < crowd_count; i++) {
		vec3 feet = (view_matrix * vec4(crowd[i].xyz, 1.0)).xyz;
		vec3 head = (view_matrix * vec4(crowd[i].xyz + vec3(0.0, crowd[i].w, 0.0), 1.0)).xyz;
		if (anchor.z > mix(feet.z, head.z, 0.5)) {
			continue;
		}
		vec2 from = feet.xy / feet.z;
		vec2 axis = head.xy / head.z - from;
		vec2 at = point.xy / point.z - from;
		float along = clamp(dot(at, axis) / dot(axis, axis), 0.0, 1.0);
		float away = length(at - axis * along) * -feet.z;
		shade = max(shade, 1.0 - smoothstep(crowd_reach.x, crowd_reach.y, away));
	}
	return 1.0 - shade * crowd_shade;
}

float mark_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(0.0, 1.0, p - i);
	uvec2 c = uvec2(ivec2(i) + 512);
	return mix(mix(erosion_unit(c.x, c.y, 3u), erosion_unit(c.x + 1u, c.y, 3u), u.x),
		mix(erosion_unit(c.x, c.y + 1u, 3u), erosion_unit(c.x + 1u, c.y + 1u, 3u), u.x), u.y);
}

// The height of the chest. Small folk have big heads, and a creature longer than it is tall carries its body high over its legs.
float mark_torso() {
	float longer = smoothstep(0.9, 1.4, body_half_width * 2.0 / max(mark_height, 0.1));
	return mark_height * mix(0.42, 0.57, max(longer, smoothstep(1.15, 1.55, mark_height)));
}

// Lays the mark over a texel's colour and returns its glow. body is the texel's centre in metres, from the axis and above the feet,
// so the pattern stays on the body while the frames change.
vec3 mark_body(vec2 body, float edge, inout vec3 paint) {
	float bright = dot(paint, vec3(0.3, 0.55, 0.15));
	float high = clamp(body.y / max(mark_height, 0.1), 0.0, 1.0);
	float noise = mark_noise(body * 9.0) * 0.6 + mark_noise(body * 21.0 + 40.0) * 0.4;
	float facing = clamp(0.5 + dot(vec2(body.x / max(body_half_width, 0.1), high * 2.0 - 1.0), mark_from) * 0.4, 0.0, 1.0);
	float cover = mark_state.x;
	vec3 lit = vec3(0.0);
	if (mark_kind == 1) {
		float left = cover * (0.5 + 0.75 * facing) - noise;
		if (left > 0.0) {
			paint = mix(paint, left > 0.2 ? mark_dark.rgb : mark_pale.rgb, left > 0.2 ? 0.68 : 0.45);
			lit = mark_glow.rgb * step(left, 0.07 + 0.1 * mark_state.y) * mark_state.y * 1.6;
		}
	} else if (mark_kind == 2) {
		// It climbs from the feet and sits on what faced the breath.
		float left = cover * (0.7 + 0.6 * facing + 0.5 * (1.0 - high)) - noise * 0.85 - high * 0.3;
		if (left > 0.0) {
			vec3 ice = mix(mark_dark.rgb, mark_pale.rgb, clamp(bright * 1.5 + step(0.4, left) * 0.2, 0.0, 1.0));
			// Rime lies thick in patches. Between them, and on the face, the body's own colours show.
			float thick = left > 0.42 ? 0.7 : left > 0.14 ? 0.42 : 0.24;
			paint = mix(paint, ice, thick * (1.0 - 0.45 * smoothstep(0.66, 0.78, high)));
			lit = mark_glow.rgb * step(0.93, mark_noise(body * 47.0)) * (0.25 + 0.6 * mark_state.y);
		}
	} else if (mark_kind == 3) {
		float left = cover - noise;
		if (left > 0.0) {
			paint = mix(paint, left > 0.08 ? mark_dark.rgb : mark_pale.rgb, 0.8);
		}
		// The arcs jump to a new path fourteen times a second.
		float beat = floor(TIME * 14.0);
		float path = abs(mark_noise(body * vec2(5.0, 3.6) + vec2(beat * 3.7, beat * 1.3)) - 0.5);
		float live = step(erosion_unit(uint(int(beat) & 1023), 5u, 9u), mark_state.y * 1.3);
		lit = mark_glow.rgb * step(path, 0.03 + 0.02 * mark_state.y) * live * step(0.02, mark_state.y) * 2.4;
		if (mark_state.z > 0.0) {
			paint = mix(paint, vec3(0.004), mark_state.z);
			lit = mark_glow.rgb * edge * mark_state.z * 3.0;
		}
	} else if (mark_kind == 5) {
		// Runs down the body in streaks, each at its own pace, with a bright drop at the end.
		float lane = floor(body.x * 13.0);
		float pace = erosion_unit(uint(int(lane) + 512), 3u, 5u);
		float reach_down = mix(1.05, -0.1 + pace * 0.5, 1.0 - mark_state.y * (0.55 + 0.45 * pace));
		// Blood has no shine of its own, and it runs in a few streaks from the wound and leaves the face alone.
		float bleeds = step(max(mark_glow.r, max(mark_glow.g, mark_glow.b)), 0.01);
		float dry = bleeds * max(step(erosion_unit(uint(int(floor(body.x * 17.0)) + 512), 5u, 9u), 0.62), step(mark_torso() * 1.12, body.y));
		float left = cover * mix(1.25, 2.6, bleeds) - noise * 0.75 - (step(high, reach_down) + dry) * 3.0;
		if (left > 0.0) {
			paint = mix(paint, left > 0.16 ? mark_dark.rgb : mark_pale.rgb, left > 0.16 ? 0.6 : 0.5);
			float drop = step(high - reach_down, 0.06);
			lit = mark_glow.rgb * (drop * 0.7 + step(left, 0.05) * 0.5) * mark_state.y;
		}
	} else if (mark_kind == 6) {
		// A band of light climbs from the feet, and motes stay behind it.
		float climb = (1.0 - mark_state.y) * 1.25 - high;
		float band = step(0.0, climb) * (1.0 - smoothstep(0.0, 0.26, climb));
		float mote = step(0.8, mark_noise(body * 23.0 - vec2(0.0, TIME * 2.0)));
		lit = mark_glow.rgb * cover * (floor(band * 4.0 + noise * 0.8) / 4.0 * 0.6 + mote * step(0.0, climb) * 0.8);
	} else if (mark_kind == 7) {
		// The colour drains out from the feet, in fingers.
		float left = cover * 1.35 - high * 0.85 - noise * 0.6;
		if (left > 0.0) {
			paint = mix(paint, mix(mark_dark.rgb, mark_pale.rgb, bright * 0.8), left > 0.12 ? 0.62 : 0.4);
			lit = mark_glow.rgb * step(left, 0.05) * (0.15 + 0.7 * mark_state.y);
		}
	} else if (mark_kind == 8) {
		// Leaves and tendrils take hold from the feet up.
		float vine = abs(fract(body.x * 2.6 + sin(body.y * 9.0 + 2.0) * 0.22) - 0.5);
		float leaf = mark_noise(body * vec2(17.0, 23.0) + 8.0);
		float grip = cover * 1.5 - high * 0.95 - noise * 0.35;
		if (grip > 0.0 && (vine < 0.07 || leaf > 0.63)) {
			paint = mix(mark_dark.rgb, mark_pale.rgb, clamp(bright * 1.2 + step(0.72, leaf) * 0.55, 0.0, 1.0));
			lit = mark_glow.rgb * step(0.86, leaf) * mark_state.y * 0.5;
		}
	} else if (mark_kind == 9) {
		// Rings of sound or of a troubled mind pass up the body.
		float wave = abs(fract(high * 3.2 - TIME * 2.6 + sin(body.x * 7.0) * 0.14) - 0.5);
		float ring = step(wave, 0.09 + 0.05 * mark_state.y);
		paint = mix(paint, mark_dark.rgb, cover * 0.35 * (1.0 - ring));
		lit = mark_glow.rgb * ring * cover * step(noise, 0.72) * (0.3 + 0.45 * mark_state.y);
	} else if (mark_kind == 10) {
		// Squares of light fall off one by one.
		vec2 cell = floor(body * 9.0);
		float gone = erosion_unit(uint(int(cell.x) + 512), uint(int(cell.y) + 512), 11u);
		vec2 at = fract(body * 9.0) - 0.5;
		float frame = step(0.33, max(abs(at.x), abs(at.y)));
		float left = cover * step(gone, 0.2 + 0.75 * mark_state.y) * step(gone, facing + 0.25);
		paint = mix(paint, mark_dark.rgb, left * 0.35);
		lit = mark_glow.rgb * left * (frame * 0.6 + 0.06);
	} else if (mark_kind == 11) {
		// One gash across the body.
		float slant = body.y - mark_torso() + body.x * 0.8 + (noise - 0.5) * 0.07;
		// Short enough to stay off the face, thick in the middle and thin at its ends.
		float taper = 1.0 - smoothstep(0.35, 1.0, abs(body.x) / max(min(body_half_width * 0.55, mark_height * 0.2), 0.08));
		float gash = step(abs(slant), 0.062 * taper * cover);
		paint = mix(paint, mark_dark.rgb, max(gash, step(abs(slant + 0.07), 0.035 * taper * cover) * 0.4) * 0.9);
		paint = mix(paint, mark_pale.rgb, step(abs(slant - 0.07), 0.028 * taper * cover) * 0.8);
		lit = mark_glow.rgb * gash * mark_state.y * 0.8;
	} else if (mark_kind == 12) {
		// A hole and the cracks round it.
		vec2 hole = body - vec2(mark_from.x * body_half_width * 0.15, mark_torso());
		float gap = length(hole) + (noise - 0.5) * 0.05;
		paint = mix(paint, mark_dark.rgb, step(gap, 0.075 * cover) * 0.9 + step(gap, 0.13 * cover) * step(0.62, noise) * 0.45);
		paint = mix(paint, mark_pale.rgb, step(0.075 * cover, gap) * step(gap, 0.108 * cover) * step(hole.x + 0.01, hole.y) * 0.8);
		lit = mark_glow.rgb * step(abs(gap - 0.09), 0.015) * mark_state.y * cover * 0.7;
	} else {
		float left = cover * 1.15 - noise * 0.45 - smoothstep(0.1, 0.75, high);
		float specks = step(1.0 - cover * 0.16, mark_noise(body * 33.0));
		if (left > 0.0 || specks > 0.0) {
			paint = mix(paint, mix(mark_dark.rgb, mark_pale.rgb, clamp(bright * 1.3 + step(0.25, left) * 0.4, 0.0, 1.0)), left > 0.12 ? 0.85 : 0.55);
		}
	}
	return lit;
}

void fragment() {
	DEPTH = stand.x < -5.0 ? FRAGCOORD.z : stand_depth(stand);
	vec4 tex = texture(sprite_tex, UV);
	if (coat > 0.0) {
		vec2 bit = floor(UV * vec2(textureSize(sprite_tex, 0)));
		if (UV.x + erosion_unit(uint(bit.x), uint(bit.y), 7u) * 0.15 < coat * 1.15) {
			for (int i = 0; i < coat_count; i++) {
				if (distance(tex.rgb, coat_from[i]) < 0.004) {
					tex.rgb = coat_to[i];
					break;
				}
			}
		}
	}
	tex.rgb /= 1.0 + pale_ease * max(tex.r, max(tex.g, tex.b));
	vec3 tint = srgb_to_linear(COLOR.rgb);
	float struck_fill = smoothstep(0.5, 0.85, struck.a);
	ALBEDO = tex.rgb * tint * (1.0 - struck.a * struck_fill);
	EMISSION = struck.rgb * struck.a * (0.35 * struck_fill + 0.9 * dot(tex.rgb, vec3(0.3, 0.55, 0.15)));
	// SeeThroughSprite.cs compiles this file a second time with SEE_THROUGH defined. ALPHA starts as the
	// instance's own opacity.
	#ifdef SEE_THROUGH
	ALPHA *= tex.a * COLOR.a;
	#else
	ALPHA = tex.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	#endif
	for (int i = 0; i < unlit_count; i++) {
		if (distance(tex.rgb, unlit_colours[i]) < 0.004) {
			ALBEDO = vec3(0.0);
			EMISSION = tex.rgb * tint;
			break;
		}
	}
	if (crowd_count > 0) {
		ALBEDO *= crowd_light(VERTEX, VIEW_MATRIX);
	}
	// Read outside the branch, so the derivatives are defined.
	vec2 mark_page = vec2(textureSize(sprite_tex, 0));
	vec2 mark_off = fract(UV * mark_page) - 0.5;
	vec2 mark_step = vec2(dFdx(across) / dFdx(UV.x * mark_page.x), dFdy(heights.x) / dFdy(UV.y * mark_page.y));
	if (mark_kind > 0) {
		vec2 texel = 1.0 / mark_page;
		float edge = 1.0 - min(min(step(0.5, texture(sprite_tex, UV + vec2(texel.x, 0.0)).a), step(0.5, texture(sprite_tex, UV - vec2(texel.x, 0.0)).a)),
			min(step(0.5, texture(sprite_tex, UV + vec2(0.0, texel.y)).a), step(0.5, texture(sprite_tex, UV - vec2(0.0, texel.y)).a)));
		vec3 paint = ALBEDO;
		vec3 lit = mark_body(vec2(across, heights.x - heights.y + feet_lift) - mark_off * mark_step, edge, paint);
		ALBEDO = paint;
		// The black shape shows through the colour the contact throws on the body.
		EMISSION = EMISSION * (1.0 - mark_state.z) + lit;
	}
	if (unseen > 0.0) {
		vec2 bit = floor(UV * vec2(textureSize(sprite_tex, 0)));
		float up = (heights.x - heights.y + feet_lift) / 1.9 + (erosion_unit(uint(bit.x), uint(bit.y), 7u) - 0.5) * 0.3;
		if (up < unseen * 1.45 - 0.2) {
			ALPHA = 0.0;
		}
	}
	if (death_progress > 0.0) {
		vec2 page = vec2(textureSize(sprite_tex, 0));
		vec2 frame = death_frame.x > 0.0 ? death_frame : page;
		vec2 texel = floor(UV * page) - death_origin;
		float threshold = erosion_threshold(texel);
		if (threshold < death_progress) {
			ALPHA = 0.0;
		} else if (threshold < death_progress + death_edge_lead
				&& (erosion_gone(texel + vec2(1.0, 0.0), frame) || erosion_gone(texel - vec2(1.0, 0.0), frame)
				|| erosion_gone(texel + vec2(0.0, 1.0), frame) || erosion_gone(texel - vec2(0.0, 1.0), frame))) {
			// The texel burns: its lit colour goes and only the glow shows. Glow added to a lit colour
			// tonemaps to cream.
			ALBEDO = vec3(0.0);
			EMISSION = death_edge.rgb * death_edge_energy;
		}
	}
	// The page's x points left on a flipped sprite. Read outside any branch, so the derivative is defined.
	float screen_x = dFdx(UV.x) < 0.0 ? -1.0 : 1.0;
	rim_edges = vec3(0.0);
	if (rim_light + rim_key + fight_sprite.z > 0.0 && tex.a >= 0.5 && heights.x - heights.y + feet_lift >= rim_floor) {
		vec2 texel = 1.0 / vec2(textureSize(sprite_tex, 0));
		float clear_right = step(texture(sprite_tex, UV + vec2(texel.x * screen_x, 0.0)).a, 0.5);
		float clear_left = step(texture(sprite_tex, UV - vec2(texel.x * screen_x, 0.0)).a, 0.5);
		float clear_up = step(texture(sprite_tex, UV - vec2(0.0, texel.y)).a, 0.5);
		float clear_down = step(texture(sprite_tex, UV + vec2(0.0, texel.y)).a, 0.5);
		rim_edges = vec3(clear_right * (1.0 - clear_left), clear_left * (1.0 - clear_right), clear_up * (1.0 - clear_down));
	}
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float side = clamp(across / max(body_half_width, 0.01), -1.0, 1.0);
	vec3 tip = vec3(side * bend, 0.0, 0.0);
	if (has_normal_tex) {
		vec2 slope = texture(normal_tex, UV).rg * 2.0 - 1.0;
		// FlipH mirrors the UVs, so the page's x points left.
		if (dFdx(UV.x) < 0.0) {
			slope.x = -slope.x;
		}
		tip.xy += slope * normal_share;
	}
	rim_tilt = tip.xy;
	NORMAL = normalize(normalize(mix(up, vec3(0.0, 0.0, 1.0), face_camera)) + tip);
	if (light_on_axis) {
		LIGHT_VERTEX = anchor + up * max(heights.x, heights.y);
	}
	float luma = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
	ALBEDO *= mix(1.0 - fight_sprite.x, 1.0 + fight_sprite.y * (1.0 - smoothstep(0.08, 0.35, luma)), smoothstep(0.004, 0.045, luma));
	ALBEDO = max(mix(vec3(dot(ALBEDO, vec3(0.299, 0.587, 0.114))), ALBEDO, 1.0 + fight_sprite.w), 0.0);
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.299, 0.587, 0.114))) * vec3(0.92, 1.0, 1.1), drained);
	ROUGHNESS = 1.0;
	AO = ambient_share;
}

void light() {
	float facing = (dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap);
	vec3 incoming = ATTENUATION * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : lamp_share);
	float peak = max(incoming.r, max(incoming.g, incoming.b));
	if (!LIGHT_IS_DIRECTIONAL && peak > light_knee) {
		float room = max(light_cap - light_knee, 0.0001);
		float held = light_knee + room * (1.0 - exp(-(peak - light_knee) / room));
		incoming *= held / peak;
	}
	DIFFUSE_LIGHT += clamp(facing, 0.0, 1.0) * incoming;
	float rim = LIGHT_IS_DIRECTIONAL ? max(rim_key, fight_sprite.z) : rim_light;
	if (rim > 0.0) {
		vec3 to_light = normalize(LIGHT);
		float reach = length(to_light.xy);
		if (to_light.z < rim_front_limit && reach >= rim_side_min) {
			vec2 dir = to_light.xy / reach;
			float edge = max(rim_edges.x * step(0.5, dir.x), max(rim_edges.y * step(0.5, -dir.x), rim_edges.z * step(0.5, dir.y)));
			float aimed = length(rim_tilt) > 0.001 ? step(rim_aim, dot(normalize(rim_tilt), dir)) : 0.0;
			DIFFUSE_LIGHT += incoming * rim * edge * aimed;
		}
	}
}
