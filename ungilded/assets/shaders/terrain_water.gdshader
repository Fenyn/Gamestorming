// Battle-map water surface: a translucent sheet that bobs gently.
//
// Applied by MapMaterials to every SurfaceType.Water TOP face of a generated terrain mesh — the open
// water, the cross-section band on map-edge skirts, and the fill drawn under a bridge span. The three
// share one material on purpose: the band has to move with the surface it joins, or the seam between
// them opens and closes as the wave passes.
//
// COLOR.a gates the displacement per vertex. TerrainMeshBuilder writes 1 everywhere except the bottom
// row of a skirt band, which gets 0 so the water/bedrock seam stays welded to the rock while the
// surface above it moves. COLOR.rgb darkens deep water (GroundPass) and is white elsewhere.
//
// The wave only ever displaces DOWNWARD (sin - 1 is never positive): the mesh position is the rest
// level, so the surface can dip away from a bank lip but never rise through it. Its amplitude must
// stay under TerrainMeshBuilder.WaterWallDepth in world units (0.5 m) — that is how far bank walls
// extend below the water line to cover the trough.
//
// flow_strength above 0 scrolls a greyscale ripple mask (flow_texture) across the surface in world
// space, brightening the colour where the mask is light: a slow current in a channel.
//
// Spatial shader, so colours are authored as ordinary sRGB (the `source_color` hint handles the
// conversion). The project's linear-buffer caveat applies to the 2D canvas post stack, not here.
//
// It writes depth (depth_draw_always): nothing solid lies under a channel, so without it the depth of
// field reads the void there and blurs the board markers and HP bars drawn over the water.

shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_disabled;

uniform vec4 water_color : source_color = vec4(0.16, 0.38, 0.62, 0.8);

// The paler water along a shore, and how many metres it reaches out. 0 draws none.
uniform vec4 shore_color : source_color = vec4(0.4, 0.5, 0.4, 1.0);
uniform float shore_metres : hint_range(0.0, 2.0) = 0.0;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

#include "res://assets/shaders/terrain_water_surface.gdshaderinc"
#include "res://assets/shaders/look_halo.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	VERTEX.y += water_wave(VERTEX, COLOR.a, TIME);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// True where the board shows something solid above the water at a point of its surface.
bool shore_solid(vec3 there, mat4 view, mat4 projection, mat4 inv_view, mat4 inv_projection) {
	vec4 clip = projection * view * vec4(there, 1.0);
	vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
	vec4 seen = inv_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	vec3 solid = (inv_view * vec4(seen.xyz / seen.w, 1.0)).xyz;
	return solid.y > there.y + 0.03 && distance(solid.xz, there.xz) < 1.5;
}

// 1 at the bank, falling to 0 shore_metres away. A bank runs on behind its edge; a lily or a reed does not, and counts for
// nothing.
float shore_near(vec3 at, mat4 view, mat4 projection, mat4 inv_view, mat4 inv_projection) {
	float near = 0.0;
	for (int ring = 1; ring <= 5; ring++) {
		float reach = float(ring) / 5.0;
		for (int i = 0; i < 8; i++) {
			float turn = (float(i) + 0.5 * float(ring % 2)) * 0.7853982;
			vec3 there = at + vec3(cos(turn), 0.0, sin(turn)) * reach * shore_metres;
			vec3 behind = there + vec3(cos(turn), 0.0, sin(turn)) * 0.45;
			if (shore_solid(there, view, projection, inv_view, inv_projection) && shore_solid(behind, view, projection, inv_view, inv_projection)) {
				near = max(near, 1.0 - reach + 0.2);
			}
		}
	}
	return near;
}

void fragment() {
	vec3 color = water_color.rgb;
	if (flow_strength > 0.0) {
		color *= 1.0 + flow_strength * (water_ripple(world_pos.xz, TIME) * 2.0 - 0.35);
	}
	color *= COLOR.rgb;
	if (shore_metres > 0.0) {
		vec3 at = vec3((floor(world_pos.xz * 24.0) + 0.5) / 24.0, world_pos.y).xzy;
		at.xz += (water_ripple(world_pos.xz, TIME) - 0.3) * 0.25;
		color = mix(color, shore_color.rgb, shore_near(at, VIEW_MATRIX, PROJECTION_MATRIX, INV_VIEW_MATRIX, INV_PROJECTION_MATRIX) * shore_color.a);
	}
	ALBEDO = look_halo_apply(color, world_pos);
	ALPHA = water_color.a;
	ROUGHNESS = 0.35;
	METALLIC = 0.0;
}
