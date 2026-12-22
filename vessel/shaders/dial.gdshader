shader_type spatial;
render_mode unshaded;

// Dial thermometer drawn on a quad. 270 degree sweep from lower left, clockwise.
// Values are fractions of the dial's full scale.

instance uniform float temp_frac = 0.0;
instance uniform float band_lo = 0.4;
instance uniform float band_hi = 0.7;

const float SWEEP = 4.712389;
const float START = 3.926991;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec3 col = vec3(0.93, 0.89, 0.79);
	if (r > 0.9) {
		col = vec3(0.62, 0.47, 0.22);
	}
	float a = atan(p.y, p.x);
	float f = mod(START - a, 6.2831853) / SWEEP;
	if (f <= 1.0 && r > 0.6 && r < 0.84) {
		if (f >= band_lo && f <= band_hi) {
			col = vec3(0.32, 0.62, 0.3);
		}
		if (r > 0.72 && abs(fract(f * 10.0 + 0.5) - 0.5) < 0.035) {
			col = vec3(0.15, 0.13, 0.12);
		}
	}
	float na = START - clamp(temp_frac, 0.0, 1.0) * SWEEP;
	vec2 nd = vec2(cos(na), sin(na));
	float along = dot(p, nd);
	float across = abs(p.x * nd.y - p.y * nd.x);
	if (along > -0.12 && along < 0.82 && across < 0.035) {
		col = vec3(0.72, 0.1, 0.05);
	}
	if (r < 0.09) {
		col = vec3(0.2, 0.18, 0.16);
	}
	ALBEDO = col;
}
