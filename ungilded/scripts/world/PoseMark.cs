using Godot;

namespace Ungilded.World;

/// <summary>Where someone stands in a <see cref="WardMoment"/>, and how. They walk there in a straight line.</summary>
public partial class PoseMark : Marker3D
{
    /// <summary>A <see cref="WardPerson.PersonId"/> of the map, or the hero id of the party's follower.</summary>
    [Export] public StringName PersonId { get; set; } = "";

    /// <summary>The clip they hold. Empty: they stand.</summary>
    [Export] public StringName Clip { get; set; } = "";

    /// <summary>x along world X, y along world Z.</summary>
    [Export] public Vector2 Facing { get; set; } = Vector2.Down;
}
