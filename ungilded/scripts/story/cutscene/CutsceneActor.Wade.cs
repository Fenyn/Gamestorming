using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>An actor who steps down into shallow water and up out of it. For an actor another body carries, which stands at that
/// body's own origin.</summary>
public partial class CutsceneActor
{
    /// <summary>Metres of the legs under the surface.</summary>
    [Export] public float WadeDepth { get; set; } = 0.3f;

    /// <summary>Metres a second it sinks and rises.</summary>
    [Export] public float WadeSpeed { get; set; } = 1.8f;

    public void Wade(bool inWater, float delta)
    {
        float to = inWater ? -WadeDepth : 0f;
        if (Position.Y != to) Position = Position with { Y = Mathf.MoveToward(Position.Y, to, WadeSpeed * delta) };
    }
}
