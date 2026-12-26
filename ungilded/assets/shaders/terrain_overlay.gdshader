// Grid lines, cliff-lip strips and mortar bands over the terrain: one flat translucent colour,
// unlit, drawn after the surfaces they mark (render priority 1 on the material). They darken and
// fade with the halo like the surfaces under them and are gone past the middle of its falloff, and
// they follow the cutaway, so a band on a cut wall goes with the wall.
shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 overlay_color : source_color = vec4(0.0, 0.0, 0.0, 0.2);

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
    ALBEDO = look_halo_apply(overlay_color.rgb, world_pos);
    // Past the middle of the halo falloff the marks go: a pale line there draws an outline round
    // the dimmed rooms.
    ALPHA = look_halo_opacity(overlay_color.a, world_pos) * (1.0 - smoothstep(0.4, 0.6, look_halo_t(world_pos)));
}
