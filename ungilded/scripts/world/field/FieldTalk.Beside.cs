using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story.Cutscene;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

public partial class FieldTalk
{
    /// <summary>The follower takes this step before a talk. Off, everyone stays where they stand.</summary>
    [Export] public bool StandsBeside { get; set; }

    /// <summary>Metres the step keeps from everyone else.</summary>
    [Export] public float BesideClear { get; set; } = 0.6f;

    /// <summary>True for lines that move someone themselves.</summary>
    private static bool PlacesPeople(TalkEntry talk) =>
        talk.Sequence?.Lines.Any(line => line.StageCues.Any(cue => cue is WalkCue or PlaceCue or ApproachCue or MarkCue)) == true;

    private async Task StandBesideAsync()
    {
        if (!StandsBeside || _scenes.Playing != null || _talk is not { } talk || PlacesPeople(talk.Entry) || _party.Walker is not { } walker || _party.Companion is not { Posted: false } friend || GetViewport().GetCamera3D() is not { } view) return;
        var eye = (talk.Person as TurnBack)?.View?.GlobalBasis ?? view.GlobalBasis;
        var across = Flat(eye.X).Normalized();
        var toward = Flat(eye.Z).Normalized();
        var lead = Flat(walker.GlobalPosition);
        var here = Flat(friend.GlobalPosition);
        bool beside = Mathf.Abs((here - lead).Dot(across)) >= _framing.HidesWithin || Mathf.Abs((here - lead).Dot(toward)) > _framing.HidesDepth;
        if (beside && !HidesSpeaker()) return;

        var others = _people.ByReach.Values.Where(p => p.Actor != null).Select(p => Flat(p.GlobalPosition)).ToList();
        var spots = from side in new[] { -_framing.BesideGap, _framing.BesideGap }
                    from depth in FieldFraming.BesideDepths
                    let spot = lead + across * side + toward * depth
                    where others.All(other => other.DistanceTo(spot) >= BesideClear)
                        && (talk.Person is not { Actor: not null } speaker || Mathf.Abs((Flat(speaker.GlobalPosition) - spot).Dot(across)) >= BesideClear)
                    orderby spot.DistanceTo(here)
                    select spot;
        foreach (var spot in spots)
        {
            var at = new Vector3(spot.X, friend.GlobalPosition.Y, spot.Y);
            if (_floor.Ground.Clearance(at) < Follower.PlaceRoom || !_party.ClearFloor(walker.GlobalPosition, at)) continue;
            if (!_actors.WalkTo(friend, at, talk.Person is { } person and not TurnBack ? Flat(person.GlobalPosition) - spot : walker.Facing)) continue;
            while (IsInstanceValid(this) && IsInsideTree() && _actors.Walks(friend)) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }

        bool HidesSpeaker()
        {
            if (talk.Person is not { Actor: not null } speaker) return false;
            var from = here - Flat(speaker.GlobalPosition);
            return Mathf.Abs(from.Dot(across)) < _framing.HidesWithin && from.Dot(toward) is > 0f and var near && near <= _framing.HidesDepth;
        }
    }
}
