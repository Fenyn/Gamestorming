// Depth of a camera-facing sprite, as if the body stood upright. The drawing leans back with the camera, so its own depth puts
// the head inside a wall behind the body and the feet through whatever stands before it. The picture on screen stays the same.
// The depth is that of a plane through the anchor that leans stand_lean at most from the picture towards upright.
// A pixel under the foot line takes the floor's depth, up to a limit that grows with the camera's pitch.
//
// On one screen line of a camera-facing quad the depth of any plane is linear, so the vertices carry it to the pixels unchanged.
// Every pass of a body (its light, outline, mask and light line) includes this file, so all of them agree to the bit.
// BillboardSpriteAnimator sets the instance values and hands them to what the body carries.

// Radians. 0 keeps the depth of the picture itself.
instance uniform float stand_lean : instance_index(0) = 1.0;
// Metres up the picture from the anchor to the point the plane turns about.
instance uniform float stand_pivot : instance_index(1) = 0.0;
// Height of the floor from the anchor, metres. Far down for a thing that does not stand.
instance uniform float stand_floor : instance_index(2) = -1000.0;
// Metres nearer the camera, for a wide body in a gap whose walls would cover its sides.
instance uniform float stand_nearer : instance_index(6) = 0.0;

// Metres every sprite is nearer, for a body whose side reaches a wall that runs aslant.
const float STAND_PULL = 0.1;
const float STAND_FLOOR_LIFT = 0.03;
// The most metres a foot is nearer than the body, seen level, and what a view from straight above adds.
const float STAND_FLOOR_MOST = 0.3;
const float STAND_FLOOR_STEEP = 0.8;
// Two bodies on one line of depth do not flicker.
const float STAND_APART = 0.008;

float stand_plane(vec3 point, vec3 through, vec3 normal, mat4 projection) {
	if (projection[3][3] > 0.5) {
		float z = through.z - dot(normal.xy, point.xy - through.xy) / max(normal.z, 0.05);
		return projection[2][2] * z + projection[3][2];
	}
	float facing = dot(normal, through);
	float nearer = facing < -0.1 ? dot(normal, point) / facing : 1.0;
	return -projection[2][2] - projection[3][2] * nearer / point.z;
}

// Depths of the body, of the floor and of the floor's limit at a drawn point. All in view space but the anchor's world place.
vec3 stand_at(vec3 point, vec3 anchor, vec3 world, vec3 up, float ahead, mat4 projection) {
	vec2 side = length(up.xy) > 0.0001 ? normalize(up.xy) : vec2(0.0, 1.0);
	float lean = clamp(asin(clamp(up.z, -1.0, 1.0)), -stand_lean, stand_lean);
	vec3 normal = vec3(-side * sin(lean), cos(lean));
	vec3 through = anchor + vec3(0.0, stand_pivot, ahead + STAND_PULL + stand_nearer);
	if (stand_pivot == 0.0 && stand_lean > 0.0) {
		through.z += fract(dot(world.xz, vec2(0.37, 0.61))) * STAND_APART;
	}
	float body = stand_plane(point, through, normal, projection);
	vec3 ground = anchor + up * (stand_floor + STAND_FLOOR_LIFT);
	if (stand_floor < -100.0 || up.z < 0.02 || dot(up, ground) > -0.1 && projection[3][3] < 0.5) {
		return vec3(body, 0.0, 0.0);
	}
	vec3 flat_up = projection[3][3] > 0.5 ? up / up.z : up;
	return vec3(body, stand_plane(point, ground, flat_up, projection), stand_plane(point, through + vec3(0.0, 0.0, STAND_FLOOR_MOST + STAND_FLOOR_STEEP * up.z), normal, projection));
}

float stand_depth(vec3 depths) {
	return clamp(max(depths.x, min(depths.y, depths.z)), 0.0, 1.0);
}

// Metres from the camera of a depth.
float stand_metres(float depth, mat4 projection) {
	return projection[3][3] > 0.5 ? (projection[3][2] - depth) / projection[2][2] : projection[3][2] / (depth + projection[2][2]);
}
