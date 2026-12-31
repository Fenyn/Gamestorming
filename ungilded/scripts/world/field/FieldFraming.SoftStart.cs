using System.Linq;
using System.Threading.Tasks;
using Godot;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>The follower's step to the leader's side before a talk, when one of the two would hide the other from the camera, or the follower would hide the one talked to.</summary>
public partial class FieldFraming
{
    /// <summary>Metres across the picture between the two after the step.</summary>
    [Export] public float BesideGap { get; set; } = 0.95f;

    /// <summary>Metres across the picture under which one hides the other, and metres in depth over which it no longer does.</summary>
    [Export] public float HidesWithin { get; set; } = 0.75f;

    [Export] public float HidesDepth { get; set; } = 2.2f;

    internal static readonly float[] BesideDepths = { 0f, 0.4f, -0.4f, 0.8f, -0.8f, 1.2f };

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
        if (_scenes.Playing != null || Camera.DialogueFramed || Camera.HoldsRoom || _party.Walker is not { } walker) return false;
        if (_roamers.SteppedOutPacks.Count > 0 || _roamers.PackFigures().Any() || !walker.Coast()) return false;
        foreach (var follower in _party.Followers) follower.Resume();
        if (_people.LiveFigures.Any(f => f.InFrame && _floor.Screens.Keys.Any(id => _people.BeatPlayed(id, f.Beat))))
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
        while (IsInstanceValid(this) && _party.Walker?.Coasting == true) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (IsInstanceValid(this) && !_party.UnderOpenSky) await ShowLeaderAsync();
        while (IsInstanceValid(this) && camera.TimeLeft > 0) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (!IsInstanceValid(this)) return;
        foreach (var follower in _party.Followers) follower.Frozen = _hold.Blocked && _party.Walker?.March == null;
    }

    /// <summary>In the narrow sewer the companion ends its run on a line with the leader. One who hides him from the camera, or
    /// is hidden, walks to his side and looks the same way.</summary>
    private async Task ShowLeaderAsync()
    {
        if (_party.Walker is not { } walker || _party.Companion is not { Posted: false } friend) return;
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
            if (_party.ClearFloor(walker.GlobalPosition, at) && _actors.WalkTo(friend, at, walker.Facing)) break;
        }
        while (IsInstanceValid(this) && IsInsideTree() && _actors.Walks(friend)) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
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
        if (_actors.ActorNode(id) is not (PartyWalker or Follower) || _actors.ActorNode(id) is not { } hero || _actors.PositionOf(other) is not { } at) return false;
        var right = Flat(Camera.Camera.GlobalBasis.X).Normalized();
        var down = Flat(Camera.Camera.GlobalBasis.Z).Normalized();
        var gap = Flat(hero.GlobalPosition - at);
        float side = gap.Dot(right) >= 0f ? 1f : -1f;
        if (Mathf.Abs(gap.Dot(right)) >= SideMetres * 0.6f && Mathf.Abs(gap.Dot(down)) <= Mathf.Abs(gap.Dot(right)) * 0.4f)
        {
            FieldActors.Turn(hero, down);
            return true;
        }
        foreach (float way in new[] { side, -side })
        {
            var to = right * way * SideMetres;
            if (_actors.WalkTo(hero, at + new Vector3(to.X, 0f, to.Y), down)) return true;
        }
        FieldActors.Turn(hero, down);
        return true;
    }
}
