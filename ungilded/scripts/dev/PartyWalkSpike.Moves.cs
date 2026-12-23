using System.Threading.Tasks;
using Godot;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.Dev;

/// <summary>The walker's paces and the floor it can and cannot cross.</summary>
public partial class PartyWalkSpike
{
    /// <summary>World direction of the timed run from the start exit; the timed walk goes back.</summary>
    [Export] public Vector3 PaceDirection { get; set; } = Vector3.Left;
    [Export] public float PaceSeconds { get; set; } = 1f;
    [Export] public float PaceTolerance { get; set; } = 0.15f;
    [Export] public float ClipRateTolerance { get; set; } = 0.01f;

    /// <summary>World direction toward a wall, seconds to reach it, then seconds pushing.</summary>
    [Export] public Vector3 WallDirection { get; set; } = Vector3.Forward;
    [Export] public float WallApproachSeconds { get; set; } = 0.5f;
    [Export] public float WallPushSeconds { get; set; } = 1f;
    [Export] public float WallTolerance { get; set; } = 0.1f;

    /// <summary>A channel on the first screen: the floor point the walk starts from, the world
    /// direction toward the channel, and a point on its edge the walker must not pass.</summary>
    [Export] public Vector2 ChannelApproach { get; set; }
    [Export] public Vector3 ChannelDirection { get; set; } = Vector3.Left;
    [Export] public Vector2 ChannelEdge { get; set; }
    [Export] public float BarrierSeconds { get; set; } = 1.5f;

    /// <summary>World XZ points walked in order, ending on the ramp's low point.</summary>
    [Export] public Vector2[] RampApproach { get; set; } = System.Array.Empty<Vector2>();

    /// <summary>World XZ of the ramp's high point; the walk there rises <see cref="RampRise"/> metres.</summary>
    [Export] public Vector2 RampHigh { get; set; }
    [Export] public float RampRise { get; set; } = 0.5f;
    [Export] public float RampTolerance { get; set; } = 0.05f;

    /// <summary>The second screen's channel, as <see cref="ChannelApproach"/>.</summary>
    [Export] public Vector2 SecondChannelApproach { get; set; }
    [Export] public Vector3 SecondChannelDirection { get; set; } = Vector3.Back;
    [Export] public Vector2 SecondChannelEdge { get; set; }

    /// <summary>World XZ points across the second screen's plank, first to last.</summary>
    [Export] public Vector2[] PlankRoute { get; set; } = System.Array.Empty<Vector2>();

    private async Task CheckPaces()
    {
        await CheckPace(PaceDirection, false, _walker.RunSpeed, "run by default");
        await CheckPace(-PaceDirection, true, _walker.WalkSpeed, "walk with run held");
        float floor = _walker.Ground!.HeightAt(_walker.GlobalPosition);
        Check($"walker stands on the floor (y {_walker.GlobalPosition.Y:0.00}, floor {floor:0.00})",
            Mathf.IsEqualApprox(_walker.GlobalPosition.Y, floor));
    }

    private async Task CheckPace(Vector3 direction, bool runHeld, float speed, string label)
    {
        var start = _walker.GlobalPosition;
        _walker.DebugRunHeld = runHeld;
        float rate = 0f;
        int frames = Mathf.RoundToInt(PaceSeconds * Engine.PhysicsTicksPerSecond);
        for (int i = 0; i < frames; i++)
        {
            _walker.DebugMove = PartyDrive.ToInput(_walker, direction.Normalized());
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            rate = _walker.AnimationRate;
        }
        _walker.DebugMove = Vector2.Zero;
        _walker.DebugRunHeld = false;
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        float advance = (_walker.GlobalPosition - start).Dot(direction.Normalized());
        float expected = speed * PaceSeconds;
        Check($"{label}: {PaceSeconds} s covers {expected:0.0} m ({advance:0.00})", Mathf.Abs(advance - expected) <= PaceTolerance);
        var art = EnemySpriteMap.Definition(HeroSpriteMap.FolderFor(PrologueCast.PlayerId))!;
        // Art that times its own clips plays them at the ground speed they are drawn for.
        float own = speed > (art.EaseMoveSpeed + art.EaseRunSpeed) * 0.5f ? art.EaseRunSpeed : art.EaseMoveSpeed;
        float clip = speed / (own > 0f ? own : _walker.ClipSpeed);
        Check($"{label}: walk clip plays at {clip:0.00}x ({rate:0.00})", Mathf.Abs(rate - clip) <= ClipRateTolerance);
    }

    private async Task CheckWall()
    {
        await Walk(WallDirection, WallApproachSeconds);
        var before = _walker.GlobalPosition;
        await Walk(WallDirection, WallPushSeconds);
        var after = _walker.GlobalPosition;
        float moved = (after - before).Dot(WallDirection.Normalized());
        Check($"wall stops the walker (moved {moved:0.000} m into it)", moved < WallTolerance);
        Check($"walker stays on its floor at the wall (y {before.Y:0.00} to {after.Y:0.00})", Mathf.IsEqualApprox(after.Y, before.Y));
    }

    /// <summary>Walk from <paramref name="approach"/> toward a channel and check the walker stays on
    /// the near side of <paramref name="edge"/> and on its own floor.</summary>
    private async Task CheckBarrier(string label, Vector2 approach, Vector3 direction, Vector2 edge)
    {
        Check($"{label}: walker reaches {approach}", await WalkTo(approach));
        float floor = _walker.GlobalPosition.Y;
        await Walk(direction, BarrierSeconds);
        var at = _walker.GlobalPosition;
        var flat = new Vector2(direction.X, direction.Z).Normalized();
        float past = (new Vector2(at.X, at.Z) - edge).Dot(flat);
        Check($"{label} blocks the walker ({-past:0.00} m short of the edge)", past < 0f);
        Check($"{label}: walker stays on its floor (y {floor:0.00} to {at.Y:0.00})", Mathf.IsEqualApprox(at.Y, floor));
    }

    private async Task CheckRamp()
    {
        foreach (var point in RampApproach)
            Check($"walker reaches {point}", await WalkTo(point));
        float low = _walker.GlobalPosition.Y;
        Check($"walker reaches the ramp top {RampHigh}", await WalkTo(RampHigh));
        float rise = _walker.GlobalPosition.Y - low;
        Check($"ramp raises the walker {RampRise} m ({rise:0.00})", Mathf.Abs(rise - RampRise) <= RampTolerance);
    }

    private async Task CheckPlank()
    {
        if (PlankRoute.Length == 0) { Check("plank route is set", false); return; }
        Check($"walker reaches the plank's near end {PlankRoute[0]}", await WalkTo(PlankRoute[0]));
        float floor = _walker.GlobalPosition.Y;
        for (int i = 1; i < PlankRoute.Length; i++)
            Check($"plank lets the walker reach {PlankRoute[i]}", await WalkTo(PlankRoute[i]));
        Check($"walker ends on the far bank's floor (y {floor:0.00} to {_walker.GlobalPosition.Y:0.00})",
            Mathf.Abs(_walker.GlobalPosition.Y - floor) <= RampTolerance);
    }
}
