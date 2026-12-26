// Top-down projection of the baked board ground texture (see GroundTextureBaker). A straight
// planar Y projection instead of triplanar: walkable tops sample their own 48px atlas cell, and a
// sloped tile stretches its grass down the incline the way RPG Maker cliffs do — triplanar would
// blend toward the side projections on steep slopes and smear unrelated atlas cells across them.
//
// The atlas alpha carries wetness (1 - alpha, written by the baker from MapSurfaceStyle.Wetness):
// 0 is matte ground, wet stone takes a soft gloss, and sludge (above sludge_threshold) takes a
// slow rippling normal so the lights slide across it.
//
// Wall tops follow the cutaway like the wall faces do (see terrain_wall.gdshader).
shader_type spatial;
render_mode cull_back;

uniform sampler2D ground_texture : source_color, filter_nearest, repeat_enable;

// 1 / board size in tiles; world XZ times this spans the atlas exactly once.
uniform vec2 board_inv_size = vec2(0.05, 0.05);

// World XZ of the layout's tile (0,0) corner. A skirted board renders a layout translated by its
// halo margin, so the atlas has to be sampled from there instead of from the world origin.
uniform vec2 board_origin = vec2(0.0);

// Roughness and specular at full wetness.
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.22;
uniform float wet_specular : hint_range(0.0, 1.0) = 0.65;

// Wetness above which the surface counts as sludge and ripples.
uniform float sludge_threshold : hint_range(0.0, 1.0) = 0.6;
uniform float sludge_ripple : hint_range(0.0, 1.0) = 0.18;
uniform float sludge_speed : hint_range(0.0, 2.0) = 0.1;
uniform float sludge_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float sludge_specular : hint_range(0.0, 1.0) = 0.05;
// World metres per second along XZ the ripple drifts with the board's flow. 0 is a standing ripple.
uniform vec2 sludge_flow = vec2(0.0);

// How far a wall top darkens deep in the masonry. The mesh's vertex colour red is 1 where the top
// meets open floor and 0 at the build's mass depth (TerrainMeshBuilder); green falls from 1 to 0
// where a field's deep rock fades to mass_void, which it shows unlit. Every other top is white.
uniform float mass_darken : hint_range(0.0, 1.0) = 0.0;
uniform vec4 mass_void : source_color = vec4(0.0, 0.0, 0.0, 1.0);

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/cutaway.gdshaderinc"

varying vec2 ground_uv;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    ground_uv = (world_pos.xz - board_origin) * board_inv_size;
}

void fragment() {
    if (cutaway_removes(world_pos, world_normal, VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy, IN_SHADOW_PASS)) {
        discard;
    }
    vec4 ground = texture(ground_texture, ground_uv);
    // Gloss fades with the halo as the colour does, so wet ground out in the dark throws no glints.
    float wet = (1.0 - ground.a) * look_halo_opacity(1.0, world_pos);
    // Deep field rock gives up its albedo for the void colour as emission, so no torch, key light
    // or ambient can lift it above the background.
    vec3 rock = ground.rgb * (1.0 - mass_darken * (1.0 - COLOR.r));
    ALBEDO = look_halo_apply(rock, world_pos) * COLOR.g;
    EMISSION = mass_void.rgb * (1.0 - COLOR.g);
    float sludge = smoothstep(sludge_threshold, 1.0, wet);
    // Sludge is thick: a broad dull sheen, not the sharp white glint of a wet flagstone.
    ROUGHNESS = mix(mix(1.0, wet_roughness, wet), sludge_roughness, sludge);
    SPECULAR = mix(wet * wet_specular, sludge_specular, sludge);

    if (sludge > 0.0) {
        vec2 p = (world_pos.xz - sludge_flow * TIME) * 2.1;
        float t = TIME * sludge_speed;
        vec2 slope = vec2(
            sin(p.x * 1.3 + t * 2.0) + sin(p.y * 0.9 - t * 1.4 + p.x * 0.4),
            sin(p.y * 1.1 - t * 1.7) + sin(p.x * 0.7 + t * 1.1 + p.y * 0.5));
        // The mesh carries no tangents, so tilt the view-space normal by a world-space offset.
        vec2 tilt = slope * sludge_ripple * sludge * 0.5;
        NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
    }
}
