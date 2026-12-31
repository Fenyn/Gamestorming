using System.Linq;
using Godot;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>
/// The staging of the lines at a flooded climb. The follower trails the leader down narrow steps, so
/// it would stand hidden behind it: as the lines start it steps to the leader's side, onto dry floor
/// of the same height, and both turn to the climb. The camera frames the two of them with the climb.
/// </summary>
public partial class FieldFraming
{
    /// <summary>Metres to the leader's side the follower takes.</summary>
    [Export] public float BesideMetres { get; set; } = 1f;

    /// <summary>Seconds the follower takes to get there.</summary>
    [Export] public float BesideSeconds { get; set; } = 0.4f;

    /// <summary>Metres past the climb the framing reaches.</summary>
    [Export] public float PastClimbMetres { get; set; } = 1f;

    /// <summary>Metres the leader may have moved since the refusal for its framing still to hold.</summary>
    private const float RefusalReach = 0.75f;

    private (Vector3 Climb, Vector3 Leader)? _drowned;
    private Tween? _besideTween;

    /// <summary>A shut exit refused the leader.</summary>
    /// <param name="climb">Where, when a flood is what shuts it.</param>
    internal void NoteDrowned(Vector3? climb) =>
        _drowned = _party.Leader != null && climb is { } at ? (at, _party.Leader.GlobalPosition) : null;

    /// <summary>Stage the lines of a flooded climb the leader has just walked up against. False when
    /// the lines are about something else.</summary>
    private bool FrameDrowned()
    {
        if (_drowned is not { } drowned || _party.Leader == null) return false;
        _drowned = null;
        if (_party.Leader.GlobalPosition.DistanceTo(drowned.Leader) > RefusalReach) return false;
        var beside = _party.Companion == null ? _party.Leader.GlobalPosition : StepBeside(_party.Companion, drowned.Climb);
        Turn(_party.Walker, drowned.Climb);
        // A second point past the climb: the camera backs off, and the pivot sits between the climb and
        // the pair, clear of the dialogue box.
        var past = drowned.Climb + (drowned.Climb - _party.Leader.GlobalPosition).Normalized() * PastClimbMetres;
        Camera.FrameDialogue(new[] { _party.Leader.GlobalPosition, beside, drowned.Climb, past });
        return true;
    }

    /// <summary>Walk the follower to the leader's side and return where it will stand.</summary>
    private Vector3 StepBeside(Follower friend, Vector3 climb)
    {
        var from = friend.GlobalPosition;
        if (BesideSpot(climb) is not { } spot || Flat(spot - from).Length() < BesideMetres * 0.25f)
        {
            friend.Face(Flat(climb - from));
            return from;
        }
        friend.Face(Flat(spot - from));
        friend.Actor?.Sprite.SetPace(true, Flat(spot - from).Length() / BesideSeconds, friend.ClipSpeed);
        _besideTween?.Kill();
        var tween = _besideTween = CreateTween();
        tween.TweenMethod(Callable.From<float>(share =>
        {
            // The player took the party back early: the follower goes on from where it is.
            if (!_hold.Held) { tween.Kill(); friend.Teleport(friend.GlobalPosition); return; }
            var at = from.Lerp(spot, share);
            friend.GlobalPosition = at with { Y = _floor.Ground?.HeightAt(at) ?? at.Y };
        }), 0f, 1f, BesideSeconds);
        tween.TweenCallback(Callable.From(() =>
        {
            friend.Teleport(spot);
            friend.Face(Flat(climb - spot));
        }));
        return spot;
    }

    /// <summary>The spot at the leader's side, across its way to the climb's side of the room, that is
    /// floor within a step of the leader's own height.</summary>
    private Vector3? BesideSpot(Vector3 climb)
    {
        var at = _party.Leader!.GlobalPosition;
        var way = Flat(climb - at);
        var ahead = Mathf.Abs(way.X) > Mathf.Abs(way.Y) ? Vector3.Right : Vector3.Back;
        foreach (var side in new[] { ahead.Cross(Vector3.Up), ahead.Cross(Vector3.Down) }
            .OrderByDescending(s => s.Dot(climb - at)))
        {
            var spot = at + side * BesideMetres;
            if (_floor.Ground != null && _floor.Ground.TryHeightAt(spot, out float floor) && Mathf.Abs(floor - at.Y) <= _party.Companion!.PlaceStepHeight)
                return spot with { Y = floor };
        }
        return null;
    }

    private static void Turn(PartyWalker? walker, Vector3 to)
    {
        if (walker != null) walker.Face(Flat(to - walker.GlobalPosition));
    }
}
