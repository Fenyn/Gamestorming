using Godot;

namespace Ungilded.Combat;

/// <summary>A followed node that walks on the ground plane. The follow camera leads the pivot along
/// <see cref="Facing"/> (x along world X, y along world Z), scaled by <see cref="Pace"/>.</summary>
public interface IFollowFacing
{
    Vector2 Facing { get; }

    /// <summary>0 at rest, 1 at full pace.</summary>
    float Pace { get; }
}
