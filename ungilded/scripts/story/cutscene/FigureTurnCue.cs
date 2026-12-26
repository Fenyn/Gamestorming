using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Turns an actor of the field to a compass direction, and holds the line while they look that way.</summary>
[GlobalClass]
public partial class FigureTurnCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>x along world X (east), y along world Z (south).</summary>
    [Export] public Vector2 Facing { get; set; } = Vector2.Right;

    [Export] public float HoldSeconds { get; set; } = 1.5f;

    public override float FieldSeconds => HoldSeconds;

    public override bool PlayOnField(IFieldCast cast) => cast.Face(Actor, Facing);
}
