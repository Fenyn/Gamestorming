shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D effect_texture : source_color, filter_nearest, repeat_disable;
uniform bool use_palette = false;
uniform vec4 shadow_color : source_color = vec4(0.12, 0.17, 0.22, 1.0);
uniform vec4 body_color : source_color = vec4(0.23, 0.55, 0.64, 1.0);
uniform vec4 light_color : source_color = vec4(0.56, 0.84, 0.86, 1.0);
uniform vec4 core_color : source_color = vec4(0.94, 0.91, 0.82, 1.0);

void fragment() {
    vec4 sample_color = texture(effect_texture, UV);
    // Transparent viewports retain additive RGB even when that draw wrote no alpha.
    float coverage = max(sample_color.a, max(sample_color.r, max(sample_color.g, sample_color.b)));
    vec3 color = sample_color.rgb / max(coverage, 0.001);
    if (use_palette) {
        float value = max(sample_color.r, max(sample_color.g, sample_color.b));
        color = value < 0.18 ? shadow_color.rgb : value < 0.48 ? body_color.rgb
            : value < 0.78 ? light_color.rgb : core_color.rgb;
    }
    ALBEDO = color;
    ALPHA = clamp(coverage, 0.0, 1.0);
}
