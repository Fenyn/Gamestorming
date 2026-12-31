using Godot;

namespace Ungilded.World;

internal static class FloorPlane
{
    /// <summary>A point of the world on the ground plane (x, z).</summary>
    internal static Vector2 Flat(Vector3 world) => new(world.X, world.Z);
}
