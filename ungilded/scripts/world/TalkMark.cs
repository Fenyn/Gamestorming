using Godot;

namespace Ungilded.World;

/// <summary>A place on a map one of the party walks to in a talk (<see cref="Story.Cutscene.MarkCue"/>).</summary>
public partial class TalkMark : Marker3D
{
    public static readonly StringName Group = "ward_talk_marks";

    [Export] public StringName MarkId { get; set; } = "";

    /// <summary>The way they face once there: x along world X, y along world Z.</summary>
    [Export] public Vector2 Facing { get; set; } = Vector2.Left;

    public override void _Ready() => AddToGroup(Group);
}
