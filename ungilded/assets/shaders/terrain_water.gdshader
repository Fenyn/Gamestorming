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

#include "res://assets/shaders/terrain_water_surface.gdshaderinc"
#include "res://assets/shaders/look_halo.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	VERTEX.y += water_wave(VERTEX, COLOR.a, TIME);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color = water_color.rgb;
	if (flow_strength > 0.0) {
		color *= 1.0 + flow_strength * (water_ripple(world_pos.xz, TIME) * 2.0 - 0.35);
	}
	ALBEDO = look_halo_apply(color * COLOR.rgb, world_pos);
	ALPHA = water_color.a;
	ROUGHNESS = 0.35;
	METALLIC = 0.0;
}
