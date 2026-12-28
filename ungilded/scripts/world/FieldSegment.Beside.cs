using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>The follower's step to the leader's side before a talk, when one of the two would hide the other from the camera, or the follower would hide the one talked to.</summary>
public partial class FieldSegment
{
    /// <summary>The follower takes this step before a talk. Off, everyone stays where they stand.</summary>
    [Export] public bool StandsBeside { get; set; }

    /// <summary>Metres across the picture between the two after the step.</summary>
    [Export] public float BesideGap { get; set; } = 0.95f;

    /// <summary>Metres across the picture under which one hides the other, and metres in depth over which it no longer does.</summary>
    [Export] public float HidesWithin { get; set; } = 0.75f;
    [Export] public float HidesDepth { get; set; } = 2.2f;

    /// <summary>Metres the step keeps from everyone else.</summary>
    [Export] public float BesideClear { get; set; } = 0.6f;

    private static readonly float[] BesideDepths = { 0f, 0.4f, -0.4f, 0.8f, -0.8f, 1.2f };

    /// <summary>True for lines that move someone themselves.</summary>
    private static bool PlacesPeople(TalkEntry talk) =>
        talk.Sequence?.Lines.Any(line => line.StageCues.Any(cue => cue is WalkCue or PlaceCue or ApproachCue or MarkCue)) == true;

    private async Task StandBesideAsync()
    {
        if (!StandsBeside || _scene != null || _talk is not { } talk || PlacesPeople(talk.Entry) || Walker is not { } walker || Companion is not { Posted: false } friend || GetViewport().GetCamera3D() is not { } view) return;
        var eye = (talk.Person as TurnBack)?.View?.GlobalBasis ?? view.GlobalBasis;
        var across = Flat(eye.X).Normalized();
        var toward = Flat(eye.Z).Normalized();
        var lead = Flat(walker.GlobalPosition);
        var here = Flat(friend.GlobalPosition);
        bool beside = Mathf.Abs((here - lead).Dot(across)) >= HidesWithin || Mathf.Abs((here - lead).Dot(toward)) > HidesDepth;
        if (beside && !HidesSpeaker()) return;

        var others = _people.Values.Where(p => p.Actor != null).Select(p => Flat(p.GlobalPosition)).ToList();
        var spots = from side in new[] { -BesideGap, BesideGap }
                    from depth in BesideDepths
                    let spot = lead + across * side + toward * depth
                    where others.All(other => other.DistanceTo(spot) >= BesideClear)
                        && (talk.Person is not { Actor: not null } speaker || Mathf.Abs((Flat(speaker.GlobalPosition) - spot).Dot(across)) >= BesideClear)
                    orderby spot.DistanceTo(here)
                    select spot;
        foreach (var spot in spots)
        {
            var at = new Vector3(spot.X, friend.GlobalPosition.Y, spot.Y);
            if (Ground.Clearance(at) < Follower.PlaceRoom || !ClearFloor(walker.GlobalPosition, at)) continue;
            if (!WalkTo(friend, at, talk.Person is { } person and not TurnBack ? Flat(person.GlobalPosition) - spot : walker.Facing)) continue;
            while (IsInstanceValid(this) && IsInsideTree() && _approaches.ContainsKey(friend)) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }

        bool HidesSpeaker()
        {
            if (talk.Person is not { Actor: not null } speaker) return false;
            var from = here - Flat(speaker.GlobalPosition);
            return Mathf.Abs(from.Dot(across)) < HidesWithin && from.Dot(toward) is > 0f and var near && near <= HidesDepth;
        }
    }
}
