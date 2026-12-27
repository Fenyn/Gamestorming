using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Turns an actor toward another actor, or to a grid direction.</summary>
[GlobalClass]
public partial class FaceCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The actor to look at. Empty uses <see cref="Facing"/>.</summary>
    [Export] public StringName Toward { get; set; } = "";

    /// <summary>Turn the back to <see cref="Toward"/>. For the field.</summary>
    [Export] public bool Away { get; set; }

    [Export] public Vector2I Facing { get; set; } = new(-1, 0);

    public override IEnumerable<StringName> People => [Actor];

    public override Task Play(CutsceneSet set)
    {
        var actor = set.Actor(Actor);
        if (Toward.IsEmpty) actor.Face(Facing);
        else
        {
            var other = set.Actor(Toward).Destination;
            actor.Face(new Vector2(other.X - actor.Destination.X, other.Z - actor.Destination.Z));
        }
        return Task.CompletedTask;
    }

    /// <summary>On the field only a turn toward another actor plays: <see cref="Facing"/> is a
    /// direction on the set's board, which says nothing about a field room.</summary>
    public override bool PlayOnField(IFieldCast cast)
    {
        if (Toward.IsEmpty || cast.PositionOf(Actor) is not { } from || cast.PositionOf(Toward) is not { } to) return false;
        var way = new Vector2(to.X - from.X, to.Z - from.Z);
        return cast.Face(Actor, Away ? -way : way);
    }
}
