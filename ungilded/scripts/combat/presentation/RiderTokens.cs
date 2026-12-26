using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Mounted;

namespace Ungilded.Combat;

/// <summary>
/// Keeps each rider's token on its mount's back. The rules move a rider with its mount and raise no event for it, so the
/// token follows the mount's every frame. A rider that gets up or comes off moves between the ground and the saddle.
/// </summary>
public partial class RiderTokens : Node
{
    /// <summary>How far behind the mount the rider is drawn, in metres, so its legs are hidden by the mount's body.</summary>
    [Export] public float BehindMetres { get; set; } = 0.08f;

    /// <summary>How fast a token closes on the saddle or the ground, per second.</summary>
    [Export] public float Closing { get; set; } = 14f;

    private const float Arrived = 0.03f;
    private readonly Dictionary<UnitVisual3D, Vector2> _facing = new();
    private readonly HashSet<UnitVisual3D> _climbing = new();
    private readonly HashSet<UnitVisual3D> _landing = new();
    private CombatSession? _session;
    private CombatBoard? _board;

    /// <summary>Watch <paramref name="session"/>'s riders. Call once per encounter, after the tokens are placed.</summary>
    public void Begin(CombatSession session, CombatBoard board)
    {
        _facing.Clear();
        _climbing.Clear();
        _landing.Clear();
        _session = session;
        _board = board;
        Follow(1f, seated: true);
    }

    public override void _Process(double delta)
    {
        if (_session?.Runtime is not { } runtime || runtime.Cancellation.IsCancellationRequested) return;
        Follow(1f - Mathf.Exp(-Closing * (float)delta), seated: false);
    }

    private void Follow(float share, bool seated)
    {
        foreach (var unit in _session!.Team1.Concat(_session.Team2).ToArray())
        {
            if (_board!.Units.For(unit) is not { } token) continue;
            token.SetRidden(MountedRules.RiderOf(unit) != null);
            if (MountedRules.MountOf(unit) is { } mount && _board.Units.For(mount) is { } under) Sit(token, under, share, seated);
            else if (token.Riding || _landing.Contains(token)) Land(token, unit, share);
        }
    }

    private void Sit(UnitVisual3D rider, UnitVisual3D mount, float share, bool seated)
    {
        if (!rider.Riding && !seated) _climbing.Add(rider);
        rider.SetCarrier(mount);
        _landing.Remove(rider);
        // Whichever of the two turned last leads the other.
        if (_facing.TryGetValue(rider, out var last) && rider.Facing != last) mount.Facing = rider.Facing;
        else rider.Facing = mount.Facing;
        _facing[rider] = rider.Facing;

        var place = mount.SeatFor(rider, BehindMetres);
        if (_climbing.Contains(rider))
        {
            rider.GlobalPosition = rider.GlobalPosition.Lerp(place, share);
            if (rider.GlobalPosition.DistanceTo(place) > Arrived) return;
            _climbing.Remove(rider);
        }
        rider.GlobalPosition = place;
    }

    private void Land(UnitVisual3D token, ICharacter unit, float share)
    {
        token.SetCarrier(null);
        _facing.Remove(token);
        _climbing.Remove(token);
        // The presenter walks a rider that dismounts by its own action.
        if (token.Walking) { _landing.Remove(token); return; }
        _landing.Add(token);
        var place = UnitVisual3D.BodyPlace(unit, unit.GridPosition, _board!.Heights);
        token.Position = token.Position.Lerp(place, share);
        if (token.Position.DistanceTo(place) > Arrived) return;
        _landing.Remove(token);
        token.PlaceOnGround(unit.GridPosition, _board.Heights);
    }
}
