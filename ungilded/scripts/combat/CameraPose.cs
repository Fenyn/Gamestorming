using Godot;

namespace Ungilded.Combat;

/// <summary>An orbit pose of <see cref="OrbitCameraRig"/>: the point the camera looks at, the yaw and
/// pitch in degrees (yaw 0 puts the camera south of the point, +z; 90 east, +x) and the distance in
/// metres.</summary>
public readonly record struct CameraPose(Vector3 Pivot, float Yaw, float Pitch, float Distance);
