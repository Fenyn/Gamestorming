// A part of a cut house that goes or comes back: dots that spread outward from the party, and round holes over whoever stands
// behind a part that stays. HousePart.cs sets the instance values, HouseCutaway.Circles.cs the holes.
#include "res://assets/shaders/cutaway.gdshaderinc"

// x, y: world x and z of where the change began. z: seconds since. w: the seconds one spot takes, below 0 while the part comes back.
instance uniform vec4 sweep : instance_index(4) = vec4(0.0, 0.0, -1.0, 1.0);
// What a camera view draws whatever the cut is: x, no more than this share; y, at least this share.
// z: 1 for a floor or a roof with nothing in it, which must not show the backs of its walls.
instance uniform vec3 view_share : instance_index(5) = vec3(1.0, 0.0, 0.0);

uniform vec4 holes[8]; // xyz the figure's chest, w how far the hole is open
uniform int hole_count = 0;

// HousePart.cs has the same two.
const float SWEEP_SPEED = 48.0; // metres a second
const float SWEEP_FAR = 24.0; // metres from which all goes together

float house_gone(vec3 world) {
	float since = sweep.z - min(distance(world.xz, sweep.xy), SWEEP_FAR) / SWEEP_SPEED;
	float share = clamp(since / abs(sweep.w), 0.0, 1.0);
	share = sweep.w > 0.0 ? share : 1.0 - share;
	return max(min(share, 1.0 - view_share.y), 1.0 - view_share.x);
}

bool house_dots(float gone, vec2 pixel) {
	return gone > 0.99 || (gone > 0.0 && cutaway_dithers(gone, pixel));
}

// The shadow stays whole.
bool house_dissolves(vec3 world, vec3 eye, vec2 pixel, bool in_shadow) {
	if (in_shadow) {
		return false;
	}
	float gone = house_gone(world);
	for (int i = 0; i < hole_count; i++) {
		gone = max(gone, cutaway_hole_over(holes[i], world, eye));
	}
	return house_dots(gone, pixel);
}
