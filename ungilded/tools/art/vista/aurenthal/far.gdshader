// Aurenthal's painted faces, lit by our own sun so that cloud, stain and shaft all agree.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;
uniform float glow = 1.7;
uniform float wear = 0.0;
/// Cloth hung from its top edge: UV.y runs down it.
uniform float wave = 0.0;
//AIR
varying vec3 at;
varying vec3 way;
varying flat float layer;

void vertex() {
	if (wave > 0.0) {
		float big = 1.0 + max(0.0, -VERTEX.z) / 330.0;
		float slack = fract(UV.y) ;
		VERTEX.x += (sin(TIME * 1.1 + VERTEX.y * 1.4 / big + VERTEX.z) * 0.05 + 0.1) * big * (0.4 + slack);
		VERTEX.z += cos(TIME * 0.9 + VERTEX.x * 2.0 / big) * 0.04 * big;
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	layer = UV2.x;
}

void fragment() {
	vec4 t = texture(tiles, vec3(UV, layer));
	if (wear > 0.0 && (layer > 20.5 && layer < 27.5 || layer > 35.5) && at.y < city.y + 330.0) {
		// Soot runs down everything cheap, heaviest from the top edge.
		float run = floor((at.x + at.z * 0.6) / 3.0) * 3.0;
		float y = floor((at.y - city.y) / 3.0) * 3.0;
		float streak = soft(vec2(run / 13.0, y / 95.0)) * 0.65 + soft(vec2(run / 5.0, y / 60.0 + 7.0)) * 0.35;
		float soot = floor(smoothstep(0.4, 0.68, streak + (y - 60.0) / 600.0) * 3.0) / 3.0;
		t.rgb *= mix(1.0, layer > 35.5 ? 0.56 : 0.5, soot * wear);
		t.rgb *= (0.9 + 0.7 * soft(vec2(run / 70.0 + 3.0, y / 58.0))) * 1.35;
	}
	if (t.a > 0.1 && layer > 31.5) t.rgb *= 0.8 + 0.3 * soft(vec2(TIME * 3.0, at.x * 0.03));
	if (layer > 4.5 && layer < 5.5 || layer > 13.5 && layer < 14.5) {
		// The gold catches the light as the cloud moves.
		t.rgb *= 1.0 + 0.7 * smoothstep(0.7, 0.95, soft(vec2(at.x / 37.0 + TIME * 0.16, at.y / 29.0 - TIME * 0.05)));
	}
	vec3 c = lit(t.rgb * COLOR.rgb, normalize(way), at, COLOR.a);
	c = mix(c, t.rgb * glow, t.a);
	ALBEDO = through_air(c, at, CAMERA_POSITION_WORLD);
}
