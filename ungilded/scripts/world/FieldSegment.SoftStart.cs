using System.Linq;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.World;

/// <summary>A story talk that takes the party in the middle of a run: the heroes walk their run out while the camera eases to
/// them, and the first line waits for both. A party that stands, and a talk with a fight's pack or a scene of its own, starts
/// as it always did.</summary>
public partial class FieldSegment
{
    /// <summary>Seconds the camera takes to a talk that also frames people of the map, there and back.</summary>
    [Export] public double SoftBlendSeconds { get; set; } = 1.1;

    /// <summary>Seconds in which the camera's middle closes half its way to them.</summary>
    [Export] public float SoftHalfLifeSeconds { get; set; } = 0.32f;

    /// <summary>Metres the companion stands from the leader for <see cref="StandBeside"/>.</summary>
    [Export] public float SideMetres { get; set; } = 1.5f;

    private (double Blend, float HalfLife)? _hardCamera;
    private double _softSeconds;

    /// <summary>Frame a story's lines softly. False, with nothing done, for a talk that starts as it always did.</summary>
    public bool FrameSoftly()
    {
        if (_scene != null || Camera.DialogueFramed || Camera.HoldsRoom || Walker is not { } walker) return false;
        if (SteppedOutPacks.Count > 0 || PackFigures().Any() || !walker.Coast()) return false;
        foreach (var follower in _followers) follower.Resume();
        if (LiveFigures.Any(f => f.InFrame && _screens.Keys.Any(id => BeatPlayed(id, f.Beat))))
        {
            _hardCamera ??= (Camera.DialogueBlendSeconds, Camera.FollowHalfLifeSeconds);
            Camera.DialogueBlendSeconds = SoftBlendSeconds;
            Camera.FollowHalfLifeSeconds = SoftHalfLifeSeconds;
            FrameDialogue();
            _softSeconds = SoftBlendSeconds;
        }
        else
        {
            FrameTalk(close: true);
            _softSeconds = Camera.TalkBlendSeconds;
        }
        return true;
    }

    /// <summary>Wait until the party stands and the camera has come to rest.</summary>
    public async Task SettleSoftlyAsync()
    {
        var camera = GetTree().CreateTimer(_softSeconds);
        while (IsInstanceValid(this) && Walker?.Coasting == true) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (IsInstanceValid(this) && !UnderOpenSky) await ShowLeaderAsync();
        while (IsInstanceValid(this) && camera.TimeLeft > 0) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (!IsInstanceValid(this)) return;
        foreach (var follower in _followers) follower.Frozen = Blocked && Walker?.March == null;
    }

    /// <summary>In the narrow sewer the companion ends its run on a line with the leader. One who hides him from the camera, or
    /// is hidden, walks to his side and looks the same way.</summary>
    private async Task ShowLeaderAsync()
    {
        if (Walker is not { } walker || Companion is not { Posted: false } friend) return;
        var across = Flat(Camera.Camera.GlobalBasis.X).Normalized();
        var toward = Flat(Camera.Camera.GlobalBasis.Z).Normalized();
        var lead = Flat(walker.GlobalPosition);
        var gap = Flat(friend.GlobalPosition) - lead;
        if (Mathf.Abs(gap.Dot(across)) >= HidesWithin || Mathf.Abs(gap.Dot(toward)) > HidesDepth) return;
        friend.Frozen = true;
        var spots = new[] { -BesideGap, BesideGap }.SelectMany(side => BesideDepths.Select(depth => across * side + toward * depth))
            .OrderBy(spot => spot.DistanceTo(gap));
        foreach (var spot in spots)
        {
            var at = new Vector3(lead.X + spot.X, friend.GlobalPosition.Y, lead.Y + spot.Y);
            if (ClearFloor(walker.GlobalPosition, at) && WalkTo(friend, at, walker.Facing)) break;
        }
        while (IsInstanceValid(this) && IsInsideTree() && _approaches.ContainsKey(friend)) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>Give the camera its own pace back once it is on the party again.</summary>
    private void HardenCamera(double after)
    {
        if (_hardCamera == null) return;
        GetTree().CreateTimer(after).Timeout += () =>
        {
            if (!IsInstanceValid(this) || _hardCamera is not { } hard || Camera.DialogueFramed) return;
            _hardCamera = null;
            (Camera.DialogueBlendSeconds, Camera.FollowHalfLifeSeconds) = hard;
        };
    }

    public bool StandBeside(StringName id, StringName other)
    {
        if (ActorNode(id) is not (PartyWalker or Follower) || ActorNode(id) is not { } hero || PositionOf(other) is not { } at) return false;
        var right = Flat(Camera.Camera.GlobalBasis.X).Normalized();
        var down = Flat(Camera.Camera.GlobalBasis.Z).Normalized();
        var gap = Flat(hero.GlobalPosition - at);
        float side = gap.Dot(right) >= 0f ? 1f : -1f;
        if (Mathf.Abs(gap.Dot(right)) >= SideMetres * 0.6f && Mathf.Abs(gap.Dot(down)) <= Mathf.Abs(gap.Dot(right)) * 0.4f)
        {
            Turn(hero, down);
            return true;
        }
        foreach (float way in new[] { side, -side })
        {
            var to = right * way * SideMetres;
            if (WalkTo(hero, at + new Vector3(to.X, 0f, to.Y), down)) return true;
        }
        Turn(hero, down);
        return true;
    }
}
