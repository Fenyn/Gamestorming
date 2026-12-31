using Godot;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Whether the key talks to someone in reach or works on the farm.</summary>
public partial class FarmHands
{
    /// <summary>How squarely the leader has to face someone before a talk with them goes before the work in front, as the cosine of the angle.</summary>
    [Export] public float FacesPerson { get; set; } = 0.7f;

    /// <summary>Metres within which someone counts as faced from any side.</summary>
    [Export] public float OnPerson { get; set; } = 0.3f;

    private bool HeldWorks => _thing?.Data.Works(State.Pack.Held) == true || _water != null || _square is (int x, int y) && State.ActionAt(x, y) != FarmAction.None;

    /// <summary>A place goes first when it is nearer to the point in front of the leader. Work goes first unless they face the person.</summary>
    private bool GoesFirst(StorySpot person)
    {
        if (_angler.Out || Swinging || _repeats != FarmAction.None) return true;
        if (Field.Party.Walker is not { } leader) return false;
        var at = Flat(leader.GlobalPosition);
        var to = Flat(person.GlobalPosition);
        if (_place != null)
        {
            var ahead = at + leader.Facing * Reach;
            float kept = _person ? Field.Interactions.CueKeepMetres : 0f;
            return Flat(_place.GlobalPosition).DistanceTo(ahead) < to.DistanceTo(ahead) - kept;
        }
        return HeldWorks && at.DistanceTo(to) > OnPerson && (to - at).Normalized().Dot(leader.Facing.Normalized()) < FacesPerson;
    }
}
