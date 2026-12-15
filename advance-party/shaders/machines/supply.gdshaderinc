// Brightness of a lit machine part on a short power supply. `power` is the machine's satisfaction:
// steady and full at 1, dimmer and sagging in flickers as it falls, dark at 0. The flicker is value
// noise that takes a new value SUPPLY_FLICKER_HZ times a second and eases between them, so it never
// strobes faster than that. `phase` (0..1, from the entity id) keeps neighbours out of step.

const float SUPPLY_FLICKER_HZ = 6.0;

float supply_hash(float n) {
	return fract(sin(mod(n, 4096.0) * 12.9898 + 78.233) * 43758.5453);
}

float supply_noise(float t, float phase) {
	float x = t * SUPPLY_FLICKER_HZ + phase * 977.0;
	float i = floor(x);
	float f = fract(x);
	return mix(supply_hash(i), supply_hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

float supply_light(float power, float phase, float t) {
	float p = clamp(power, 0.0, 1.0);
	float depth = 0.85 * pow(1.0 - p, 0.6);
	float sag = smoothstep(0.3, 0.9, supply_noise(t, phase));
	return pow(p, 0.8) * (1.0 - depth * sag);
}
