// Cliff / wall faces of the battle map. The mesh supplies world-anchored UVs (see
// TerrainMeshBuilder.AddWallQuad): U runs along the wall in world metres, V is depth below the top
// lip in metres. One texture tile covers one metre on both axes, so nothing is stretched. The top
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

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/cutaway.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
    if (cutaway_removes(world_pos, world_normal)) {
        discard;
    }
    vec3 c = UV.y < drape_depth
        ? texture(top_texture, UV).rgb
        : texture(body_texture, vec2(UV.x, UV.y - drape_depth)).rgb;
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
}
