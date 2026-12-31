// The dark edge round a sprite: one sprite pixel in a deep shade of the body's own colours. creature_silhouette.gdshader
// draws it round every fighter, field_dark_edge.gdshader round the people on a walking map. Include it after sprite_tex.

// Opacity of the edge, in fights and on maps alike.
uniform float dark_edge : hint_range(0.0, 1.0) = 1.0;

// Nothing is drawn outside the picture.
float body_at(vec2 uv) {
    return texture(sprite_tex, uv).a * step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
}

// How much of the body lies left, right, above and below a point, one sprite pixel away.
vec4 body_beside(vec2 uv, vec2 px) {
    return vec4(body_at(uv - vec2(px.x, 0.0)), body_at(uv + vec2(px.x, 0.0)), body_at(uv - vec2(0.0, px.y)), body_at(uv + vec2(0.0, px.y)));
}

// The colour of the edge at a point that has the body beside it.
vec3 dark_edge_colour(vec2 uv, vec2 px, vec4 beside) {
    vec4 own = vec4(texture(sprite_tex, uv - vec2(px.x, 0.0)).rgb, 1.0) * step(0.5, beside.x)
        + vec4(texture(sprite_tex, uv + vec2(px.x, 0.0)).rgb, 1.0) * step(0.5, beside.y)
        + vec4(texture(sprite_tex, uv - vec2(0.0, px.y)).rgb, 1.0) * step(0.5, beside.z)
        + vec4(texture(sprite_tex, uv + vec2(0.0, px.y)).rgb, 1.0) * step(0.5, beside.w);
    own.rgb /= own.a;
    return own.rgb * (own.rgb * 0.88 + 0.12) * 0.25;
}
