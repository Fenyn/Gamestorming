using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>The camera lead and the room turn, the follower's held facing, and the walker's foot
/// square at a wall corner.</summary>
public partial class PartyWalkSpike
{
    /// <summary>World direction and length of the run that builds the lead; seconds stood still
    /// after it; frames of the opposite tap that turns the leader round.</summary>
    [Export] public Vector3 LeadDirection { get; set; } = Vector3.Right;
    [Export] public float LeadRunSeconds { get; set; } = 2f;
    [Export] public float LeadRestSeconds { get; set; } = 2f;
    [Export] public int TurnTapFrames { get; set; } = 3;
    [Export] public float LeadTolerance { get; set; } = 0.1f;

    /// <summary>Most the pivot may move, metres, while the leader turns round at rest.</summary>
    [Export] public float TurnSwingLimit { get; set; } = 0.3f;

    /// <summary>Seconds into a turn the yaw is sampled, and degrees of the two turns.</summary>
    [Export] public float TurnSampleSeconds { get; set; } = 0.2f;
    [Export] public float TurnFirstDegrees { get; set; } = 90f;
    [Export] public float TurnSecondDegrees { get; set; } = 180f;

    /// <summary>The wall tile whose corner the walker is pushed at, the floor point it starts from
    /// and the world direction of the push.</summary>
    [Export] public Vector2I CornerWall { get; set; }
    [Export] public Vector2 CornerStart { get; set; }
    [Export] public Vector3 CornerDirection { get; set; } = new(1f, 0f, -1f);
    [Export] public float CornerSeconds { get; set; } = 1f;

    /// <summary>The lead grows to <see cref="Combat.OrbitCameraRig.FollowLead"/> on a run, falls to
    /// zero at rest, and a turn round at rest barely moves the pivot. The follower holds its facing
    /// through the stop.</summary>
    private async Task CheckLead()
    {
        await Walk(LeadDirection, LeadRunSeconds);
        var run = new Vector2(LeadDirection.X, LeadDirection.Z).Normalized();
        float lead = _rig.Lead.Dot(run);
        Check($"running leads the camera {_rig.FollowLead} m ({lead:0.00})", Mathf.Abs(lead - _rig.FollowLead) <= LeadTolerance);

        var facings = new List<Vector2>();
        int frames = Mathf.RoundToInt(LeadRestSeconds * Engine.PhysicsTicksPerSecond);
        for (int i = 0; i < frames; i++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            facings.Add(_follower.Facing);
        }
        int turns = 0;
        for (int i = 1; i < facings.Count; i++) if (!facings[i].IsEqualApprox(facings[i - 1])) turns++;
        Check($"follower holds its facing as the party stops ({turns} changes, facing {_follower.Facing})",
            turns == 0 && _follower.Facing.Dot(run) > 0.9f);
        Check($"the lead falls to zero at rest ({_rig.Lead.Length():0.000} m)", _rig.Lead.Length() <= LeadTolerance);

        var pivot = _rig.GlobalPosition;
        _walker.DebugMove = PartyDrive.ToInput(_walker, -LeadDirection.Normalized());
        for (int i = 0; i < TurnTapFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        _walker.DebugMove = Vector2.Zero;
        float swing = 0f;
        for (int i = 0; i < frames; i++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            swing = Mathf.Max(swing, _rig.GlobalPosition.DistanceTo(pivot));
        }
        Check($"turning round at rest moves the pivot at most {TurnSwingLimit} m ({swing:0.00})", swing <= TurnSwingLimit);
    }

    /// <summary>TurnTo eases the yaw, leaves the rest of the pose, drops a turn in flight, and moves
    /// the snap grid to the new yaw.</summary>
    private async Task CheckTurnTo()
    {
        float from = _rig.Yaw;
        var pose = (_rig.Pitch, _rig.Distance, _rig.Camera.Fov);
        _rig.TurnTo(from + TurnFirstDegrees);
        await WaitSeconds(TurnSampleSeconds);
        float mid = _rig.Yaw;
        Check($"TurnTo eases the yaw ({from:0} to {mid:0.0} after {TurnSampleSeconds} s)",
            mid > from && mid < from + TurnFirstDegrees);
        float target = from + TurnSecondDegrees;
        _rig.TurnTo(target);
        await WaitSeconds((float)_rig.TurnSeconds + SnapSettleSeconds);
        float error = Mathf.RadToDeg(Mathf.Abs(Mathf.AngleDifference(Mathf.DegToRad(_rig.Yaw), Mathf.DegToRad(target))));
        Check($"a second TurnTo replaces the first and lands on {target:0} ({_rig.Yaw:0.0})", error <= AngleTolerance);
        Check("TurnTo leaves pitch, distance and FOV", (_rig.Pitch, _rig.Distance, _rig.Camera.Fov) == pose);
        await Rotate(InputNames.RotateRight);
        Check($"a snap after TurnTo lands on the new grid ({_rig.Yaw:0.0})", OnGrid(_rig.Yaw, target));
    }

    /// <summary>The follower turns once at a 90 degree corner: walk to <see cref="FollowerCornerAt"/>,
    /// then to <see cref="FollowerCornerTo"/>, and count its facing changes from the corner on.
    /// Then walk back to <see cref="FollowerCornerReturn"/> for the checks after.</summary>
    [Export] public Vector2 FollowerCornerAt { get; set; }
    [Export] public Vector2 FollowerCornerTo { get; set; }
    [Export] public Vector2[] FollowerCornerReturn { get; set; } = System.Array.Empty<Vector2>();

    private async Task CheckFollowerCorner()
    {
        Check($"walker reaches the corner {FollowerCornerAt}", await WalkTo(FollowerCornerAt));
        var before = _follower.Facing;
        int turns = 0;
        var last = before;
        var leg = WalkTo(FollowerCornerTo);
        while (!leg.IsCompleted)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            if (!_follower.Facing.IsEqualApprox(last)) turns++;
            last = _follower.Facing;
        }
        Check($"walker reaches {FollowerCornerTo}", await leg);
        int frames = Mathf.RoundToInt(LeadRestSeconds * Engine.PhysicsTicksPerSecond);
        for (int i = 0; i < frames; i++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            if (!_follower.Facing.IsEqualApprox(last)) turns++;
            last = _follower.Facing;
        }
        var turn = (FollowerCornerTo - FollowerCornerAt).Normalized();
        Check($"follower turns once at a 90 degree corner ({turns} changes, {before} to {_follower.Facing})",
            turns == 1 && _follower.Facing.Dot(turn) > 0.99f);
        foreach (var point in FollowerCornerReturn)
            Check($"walker returns to {point}", await WalkTo(point));
    }

    /// <summary>A diagonal push at a wall corner never lets the foot square into the wall tile.</summary>
    private async Task CheckCorner()
    {
        Check($"walker reaches the corner start {CornerStart}", await WalkTo(CornerStart));
        var start = _walker.GlobalPosition;
        float r = _walker.FootRadius, worst = 0f;
        int frames = Mathf.RoundToInt(CornerSeconds * Engine.PhysicsTicksPerSecond);
        for (int i = 0; i < frames; i++)
        {
            _walker.DebugMove = PartyDrive.ToInput(_walker, CornerDirection.Normalized());
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            var p = _walker.GlobalPosition;
            float overlapX = Mathf.Min(p.X + r - CornerWall.X, CornerWall.X + 1 - (p.X - r));
            float overlapZ = Mathf.Min(p.Z + r - CornerWall.Y, CornerWall.Y + 1 - (p.Z - r));
            worst = Mathf.Max(worst, Mathf.Min(overlapX, overlapZ));
        }
        _walker.DebugMove = Vector2.Zero;
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        float moved = _walker.GlobalPosition.DistanceTo(start);
        Check($"foot square stays out of wall tile {CornerWall} (overlap {Mathf.Max(worst, 0f):0.000} m, moved {moved:0.00} m)",
            worst <= 0f && moved > r);
    }
}
