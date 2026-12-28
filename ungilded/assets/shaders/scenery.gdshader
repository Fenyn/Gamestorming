// 3D scenery (trees, bushes, grass, flowers, rocks): lit, hard pixels, no gloss. assets/models/scenery/NOTES.md has the rules.
// The atlas holds ramp steps (red) and ramp rows (green), and the palette texture gives the colours, so a season is one
// small palette file. COLOR red moves a vertex down its ramp. It stays in the opaque pass: a tree that covers the fight,
// or stands in the camera's way, thins out in a dot pattern.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Off: atlas is an ordinary colour texture and the palette is not read.
uniform bool indexed = true;
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform sampler2D colour_atlas : source_color, filter_nearest, repeat_disable;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
// Ramp steps that COLOR red 1 takes off.
uniform float shade_steps = 4.0;

// TreeProp sets these on each tree.
instance uniform vec3 box_min = vec3(0.0);
instance uniform vec3 box_size = vec3(0.0);
instance uniform float ghost = 1.0;
instance uniform float shown = 1.0;
// The share of its own colour, cooled, that a tree keeps where no light reaches it.
instance uniform float fill = 0.0;
// 1: a tree the camera stands in is not drawn. TreeFader does this for a tree that is a node of its own; the numbers match.
instance uniform float clears_eye = 0.0;
// Metres the wind moves it at one metre above its foot. 0 stands still.
instance uniform float sway = 0.0;

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/occluder_fade.gdshaderinc"
#include "res://assets/shaders/tree_cut.gdshaderinc"

varying vec3 world_pos;

// The palette row of fir needles. Only the drooping boughs and the cone inside them use it, never the trunk.
const int NEEDLE_ROW = 1;

// The bark region of the atlas, in pixels (tools/art/scenery/build_scenery.gd).
bool is_bark(vec2 uv) {
	vec2 at = uv * vec2(textureSize(atlas, 0));
	return indexed && at.x < 64.0 && at.y >= 64.0 && at.y < 128.0;
}

const vec3 GHOST_SNOW = vec3(0.62, 0.76, 0.8);

float dot_threshold(vec2 at) {
	const float bayer[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 cell = ivec2(mod(at, 4.0));
	return (bayer[cell.y * 4 + cell.x] + 0.5) / 16.0;
}

// A snow tree. Its dark inner leaves would show through as a haze, so it fades as one surface and its dots turn to snow.
bool pale_ghost() {
	return ghost < 0.05;
}

// The point on the same eye ray that is as deep as the tree's trunk. All layers of the tree along the ray then keep and
// lose the same dots, and only the nearest shows.
vec3 on_tree_plane(vec3 world, vec3 eye, vec3 foot) {
	vec3 ray = world - eye;
	vec2 ahead = normalize(foot.xz - eye.xz);
	float depth = dot(ray.xz, ahead);
	return eye + ray * clamp(dot(foot.xz - eye.xz, ahead) / max(depth, 0.01), 0.5, 2.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		vec3 foot = MODEL_MATRIX[3].xyz;
		float gust = 0.6 * sin(TIME * 1.1 - foot.x * 0.35 - foot.z * 0.2) + 0.4 * sin(TIME * 2.7 + foot.x * 1.7 + foot.z * 2.3);
		world_pos.xz += vec2(0.9, 0.4) * (0.35 + gust) * sway * max(world_pos.y - foot.y, 0.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz;
	}
}

void fragment() {
	vec4 texel = indexed ? texture(atlas, UV) : texture(colour_atlas, UV);
	if (texel.a < 0.5) {
		discard;
	}
	if (!IN_SHADOW_PASS && tree_cuts && tree_cut_removes(world_pos, CAMERA_POSITION_WORLD, FRAGCOORD.xy, is_bark(UV))) {
		discard;
	}
	float paled = 0.0;
	float drawn = shown;
	if (clears_eye > 0.5) {
		drawn *= smoothstep(9.0, 10.5, distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz));
	}
	if (!IN_SHADOW_PASS && (ghost < 1.0 || drawn < 1.0)) {
		bool pale = pale_ghost();
		vec3 at = pale ? on_tree_plane(world_pos, CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz) : world_pos;
		// A fir's boughs hang nearly to the ground, so they fade down to the squares they cover. The trunk's foot stays.
		bool low_bough = !pale && indexed && int(round(texel.g * 255.0 / 16.0)) == NEEDLE_ROW;
		float covers = low_bough
			? occluder_share(at, CAMERA_POSITION_WORLD, box_min, box_size, 0.2, 0.8, 0.8)
			: occluder_share(at, CAMERA_POSITION_WORLD, box_min, box_size, 3.0, 2.0, 2.0);
		if (pale) {
			covers = smoothstep(0.0, 0.3, covers);
			paled = covers;
		}
		if (mix(1.0, ghost, covers) * drawn < dot_threshold(FRAGCOORD.xy)) {
			discard;
		}
	}
	vec3 colour = texel.rgb;
	if (indexed) {
		int step = int(round(texel.r * 255.0 / 32.0 - COLOR.r * shade_steps));
		colour = texelFetch(palette, ivec2(clamp(step, 0, 7), int(round(texel.g * 255.0 / 16.0))), 0).rgb;
	}
	// Godot turns the normal of a back face round. The builder's normals already point out of the crown, so both sides of a
	// leaf or blade are lit the same.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	if (paled > 0.0) {
		colour = mix(colour, GHOST_SNOW, paled);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, paled));
	}
	ALBEDO = look_halo_apply(colour, world_pos);
	EMISSION = colour * vec3(0.7, 0.95, 1.15) * fill * sqrt(room_light * (1.0 - look_halo.y * look_halo_t(world_pos)));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
