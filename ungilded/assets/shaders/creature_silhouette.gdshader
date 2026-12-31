shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 silhouette_color : source_color = vec4(0.82, 0.88, 0.77, 0.3);
uniform float edge_opacity = 0.5;
uniform float depth_bias = 0.025;
uniform float body_alpha = 1.0;
uniform bool hovered = false;
// Leave out the hover outline where something nearer covers it, for a body with others standing in it.
uniform bool hover_behind_hidden = false;
uniform vec4 hover_color : source_color = vec4(1.0);
// World height of the water a swimmer stands in. Nothing of the outline is drawn under it.
uniform float water_line = -100000.0;
// In a fight, w is how far the dark edge round every fighter has come in (FighterPop.cs). 0 outside one.
global uniform vec4 fight_ground;
// The size of a sprite pixel in metres, x negative on a flipped sprite. The quad grows by one pixel each way, so a body that
// touches the edge of its picture still gets its outline. 0 for a frame cut from a sheet.
uniform vec2 grow = vec2(0.0);
#include "res://assets/shaders/dark_edge.gdshaderinc"
#include "res://assets/shaders/sprite_stand.gdshaderinc"

varying vec3 stand;
varying float world_y;

void vertex() {
    if (grow.y > 0.0) {
        vec2 corner = UV * 2.0 - 1.0;
        VERTEX.xy += vec2(corner.x, -corner.y) * grow;
        UV += corner / vec2(textureSize(sprite_tex, 0));
    }
    // Match the token's full camera-facing billboard, including model scale and authored sprite offset.
    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
        INV_VIEW_MATRIX[0],
        INV_VIEW_MATRIX[1],
        INV_VIEW_MATRIX[2],
        MODEL_MATRIX[3]);
    MODELVIEW_MATRIX *= mat4(
        vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
        vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
        vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
        vec4(0.0, 0.0, 0.0, 1.0));
    stand = stand_at((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz, MODEL_MATRIX[3].xyz,
        (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.0, PROJECTION_MATRIX);
    world_y = (INV_VIEW_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
    float body = body_at(UV);
    vec2 px = 1.0 / vec2(textureSize(sprite_tex, 0));
    vec4 beside = body_beside(UV, px);
    float most = max(max(beside.x, beside.y), max(beside.z, beside.w));
    if (body_alpha <= 0.0 || world_y < water_line) discard;
    float depth = texture(scene_depth, SCREEN_UV).r;
    #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
        vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
    #else
        vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
    #endif
    vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
    float surface_depth = -view.z / view.w;
    float body_depth = stand_metres(stand_depth(stand), PROJECTION_MATRIX);
    if (hovered && body < 0.5 && most >= 0.5) {
        if (hover_behind_hidden && body_depth > surface_depth + 0.025) discard;
        ALBEDO = hover_color.rgb;
        ALPHA = hover_color.a * body_alpha;
    } else if (body < 0.5) {
        // The dark edge (dark_edge.gdshaderinc). Where something hides the body, only the see-through outline shows.
        // ALPHA starts as the instance's own opacity, so the edge fades with it.
        if (fight_ground.w <= 0.0 || most < 0.5 || body_depth > surface_depth + 0.06) discard;
        ALBEDO = dark_edge_colour(UV, px, beside);
        ALPHA *= min(fight_ground.w, 1.0) * dark_edge * body_alpha;
    } else {
        // Visible sprite pixels (including its own depth prepass) receive no overlay at all.
        if (body_depth <= surface_depth + depth_bias) discard;
        float neighbor = min(min(beside.x, beside.y), min(beside.z, beside.w));
        ALBEDO = silhouette_color.rgb;
        ALPHA = mix(edge_opacity, silhouette_color.a, step(0.5, neighbor)) * body_alpha;
    }
}
