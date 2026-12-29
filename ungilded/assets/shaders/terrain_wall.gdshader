// Cliff / wall faces of the battle map. The mesh supplies world-anchored UVs (see
// TerrainMeshBuilder.AddWallQuad): U runs along the wall in world metres, V is depth below the top
// lip in metres. One texture tile covers tile_metres, one metre unless a theme says more. The top
// drape_depth metres sample top_texture — the transition tile whose upper band is the overhanging
// surface art (grass or earth draping over rock) — at that natural scale, clipped at the drape
// depth, and everything deeper repeats body_texture from the seam down, so the painted
// top-to-side transition always sits exactly at the lip no matter how tall the cliff is.
//
// drape_depth is ONE elevation (0.5 m), not one metre. At one metre a two-elevation drop was drape
// all the way down while a four-elevation drop next to it showed rock, so a single cliff line came
// out half grass and half stone. The band used to squeeze the whole tile into that half metre,
// which drew every brick at 2:1; now a one-elevation face shows the tile's top half as painted.
//
// The cutaway (cutaway.gdshaderinc) removes the part of a wall above its stub while the camera
// cuts it. Where a cut wall meets a standing one, TerrainCutaway adds a masonry end face drawn
// with this same material.
shader_type spatial;
render_mode cull_back;

uniform sampler2D top_texture : source_color, filter_nearest, repeat_enable;
uniform sampler2D body_texture : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);

// Metres one repeat of the textures covers, along the wall and down it.
uniform vec2 tile_metres = vec2(1.0);

// Depth below the lip, in metres, the surface art drapes over. MapMaterials.BuildWall sets it from
// the theme's height scale; the default is that value for the shipped 0.125 scale.
uniform float drape_depth : hint_range(0.05, 4.0) = 0.5;

// Darkening per metre below the lip, so tall faces fall into shade toward their foot.
uniform float depth_darken : hint_range(0.0, 0.5) = 0.12;

// A string course of dressed stone across the face: its top course_depth metres below the lip,
// course_height tall, with a shadow line under it. course_height 0 draws none.
uniform sampler2D course_texture : source_color, filter_nearest, repeat_enable;
uniform float course_depth = 0.55;
uniform float course_height = 0.0;
uniform float course_lift = 1.7;
uniform float course_shadow = 0.03;

// The end faces a field cut adds, and the steps between rock tops: they fade to front_void with the
// distance from floor (COLOR red, 1 darkest), like the tops beside them. An end face goes where the tiles on both sides
// are cut. One that continues a room's wall (blue: tiles along it, from 128) fades by green while that wall stands.
uniform bool front_fade = false;
uniform vec4 front_void : source_color = vec4(0.0, 0.0, 0.0, 1.0);

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/cutaway.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
    if (cutaway_removes(world_pos, world_normal, VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy, IN_SHADOW_PASS)) {
        discard;
    }
    if (front_fade) {
        float own = cutaway_limit(world_pos.xz - world_normal.xz * 0.05);
        float beside = cutaway_limit(world_pos.xz + world_normal.xz * 0.05);
        if (cutaway_state.w < 1.5 && own < 1e5 && beside < 1e5 && abs(own - beside) < 0.3) {
            discard;
        }
    }
    vec3 c = UV.y < drape_depth
        ? texture(top_texture, UV / tile_metres).rgb
        : texture(body_texture, vec2(UV.x, UV.y - drape_depth) / tile_metres).rgb;
    float into_course = UV.y - course_depth;
    if (course_height > 0.0 && into_course >= 0.0 && into_course < course_height) {
        c = texture(course_texture, vec2(UV.x, into_course)).rgb * course_lift;
    } else if (course_height > 0.0 && into_course >= course_height && into_course < course_height + course_shadow) {
        c *= 0.45;
    }
    c *= max(0.45, 1.0 - depth_darken * UV.y);
    ALBEDO = look_halo_apply(c * tint.rgb, world_pos);
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    if (front_fade) {
        vec2 along = abs(world_normal.x) > 0.5 ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
        vec2 wall = world_pos.xz - world_normal.xz * 0.05 + along * (round(COLOR.b * 255.0) - 128.0);
        float dark = smoothstep(0.25, 1.0, cutaway_state.w > 1.5 || cutaway_limit(wall) > 1e5 ? COLOR.g : COLOR.r);
        ALBEDO *= 1.0 - dark;
        EMISSION = front_void.rgb * dark;
    }
}
