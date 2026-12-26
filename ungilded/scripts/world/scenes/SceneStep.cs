using Godot;

namespace Ungilded.World;

/// <summary>A stretch of a <see cref="MapScene"/> that plays from one cue.</summary>
public partial class SceneStep : Node3D
{
    [Export] public StringName Id { get; set; } = "";
    [Export] public SceneMove[] Moves { get; set; } = System.Array.Empty<SceneMove>();

    /// <summary>Seconds the step takes, where the scene works that out itself. 0 leaves it to the cue.</summary>
    public float Length { get; set; }

    /// <summary>The point the camera goes to as the step starts, and its distance from there. Null keeps the view.</summary>
    [Export] public Marker3D? View { get; set; }
    [Export] public float ViewDistance { get; set; } = 14f;
}
