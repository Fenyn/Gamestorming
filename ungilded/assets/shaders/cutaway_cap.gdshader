// The top of a cut wall: a stone cap at the tile's cut height, drawn only while the camera cuts
// that tile. The quad is built at the stub top and its UV runs 0..1 across the tile, so the vertex
// stage can find the tile and lift the cap to the height the cut draws this frame: a wall sinking
// to its stub for the party keeps a solid top on the way down. Inside an uncut wall the cap would
// sit hidden under the wall top anyway; it is discarded there all the same. A thin, slightly lighter stone edge runs
// where the cut ends: along cap edges that meet floor, the dark beyond, or a standing wall. Caps
// that run on into a neighbouring cap (even a step higher, along a rising passage) join without
// an edge, so a run of cut wall has one top.
//
// In the open room every stub keeps its cap: the wall over it hides it where it stands.
shader_type spatial;
render_mode cull_back;

uniform sampler2D cap_texture : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);

// How much lighter the cut edge is than the cap stone, on the lit board. Outside it the lift
// fades out with the halo, so a dark wall top gets no pale outline.
uniform float rim_lift : hint_range(1.0, 2.0) = 1.12;

// Width of the cut edge in metres.
uniform float rim_width : hint_range(0.0, 0.3) = 0.045;

// Neighbouring caps closer in height than this, in metres, read as one top.
uniform float join_step : hint_range(0.0, 0.5) = 0.3;

// Drawn whatever the cut, with no rim: the same stone for trim that is not a wall top (kerbs).
uniform bool always_drawn = false;

// On a field the stone fades to front_void over the first tile from floor, pillars apart. COLOR:
// red the bits of the eight neighbours that are floor (TerrainCutaway.FrontFlags), green a pillar.
uniform bool front_fade = false;
uniform vec4 front_void : source_color = vec4(0.0, 0.0, 0.0, 1.0);

// Metres from the nearest floor tile, square at the corners; 1 or more past the first tile.
float floor_distance(vec2 c, int open) {
    vec2 far = 1.0 - c;
    float d = 1.0;
    if ((open & 1) != 0) d = min(d, c.x);
    if ((open & 2) != 0) d = min(d, far.x);
    if ((open & 4) != 0) d = min(d, c.y);
    if ((open & 8) != 0) d = min(d, far.y);
    if ((open & 16) != 0) d = min(d, max(c.x, c.y));
    if ((open & 32) != 0) d = min(d, max(far.x, c.y));
    if ((open & 64) != 0) d = min(d, max(c.x, far.y));
    if ((open & 128) != 0) d = min(d, max(far.x, far.y));
    return d;
}

#include "res://assets/shaders/look_halo.gdshaderinc"
#include "res://assets/shaders/cutaway.gdshaderinc"

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    if (!always_drawn) {
        // The mesh is placed by translation only, so a world lift is the same lift in model space.
        float limit = cutaway_limit(world_pos.xz - UV + 0.5);
        if (limit < 1e5) {
            VERTEX.y += limit - world_pos.y;
            world_pos.y = limit;
        }
    }
}

// True when the tile one `offset` away carries a cap at about the same height.
bool cap_continues(vec2 xz, vec2 offset, float own) {
    return abs(cutaway_limit(xz + offset) - own) < join_step;
}

void fragment() {
    float own = cutaway_limit(world_pos.xz);
    if (own > 1e5 && !always_drawn) {
        discard;
    }
    if (always_drawn && cutaway_removes(world_pos, vec3(0.0), VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy, IN_SHADOW_PASS)) {
        discard;
    }
    vec2 cell = fract(world_pos.xz - cutaway_rect.xy);
    bool edge = (cell.x < rim_width && !cap_continues(world_pos.xz, vec2(-1.0, 0.0), own))
        || (cell.x > 1.0 - rim_width && !cap_continues(world_pos.xz, vec2(1.0, 0.0), own))
        || (cell.y < rim_width && !cap_continues(world_pos.xz, vec2(0.0, -1.0), own))
        || (cell.y > 1.0 - rim_width && !cap_continues(world_pos.xz, vec2(0.0, 1.0), own));
    bool rim = !always_drawn && edge;
    vec3 stone = texture(cap_texture, world_pos.xz).rgb * tint.rgb;
    float lift = mix(rim_lift, 1.0, look_halo_t(world_pos));
    ALBEDO = look_halo_apply(rim ? stone * lift : stone, world_pos);
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    if (front_fade && COLOR.g < 0.5) {
        float t = smoothstep(0.0, 1.0, floor_distance(UV, int(round(COLOR.r * 255.0))));
        ALBEDO *= 1.0 - t;
        EMISSION = front_void.rgb * t;
    }
}
