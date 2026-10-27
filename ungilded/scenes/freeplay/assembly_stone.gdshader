shader_type spatial;
uniform vec4 stone_color : source_color = vec4(0.18, 0.21, 0.23, 1.0);
uniform vec2 block_size = vec2(1.2, 0.55);
uniform float joint_width = 0.018;
varying vec3 world_position;
varying vec3 world_normal;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
    vec2 plane = abs(world_normal.y) > 0.5 ? world_position.xz :
        (abs(world_normal.z) > 0.5 ? world_position.xy : world_position.zy);
    vec2 grid = plane / block_size;
    grid.x += mod(floor(grid.y), 2.0) * 0.5;
    vec2 cell = floor(grid);
    vec2 edge = min(fract(grid), 1.0 - fract(grid)) * block_size;
    float joint = smoothstep(0.004, joint_width, min(edge.x, edge.y));
    float grain = hash(floor(plane * 90.0));
    ALBEDO = stone_color.rgb * (0.82 + hash(cell) * 0.28 + grain * 0.08) * mix(0.45, 1.0, joint);
    ROUGHNESS = 0.84;
}
