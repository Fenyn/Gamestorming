using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Spellcasting.Summoning.Extra;

namespace Ungilded.Combat;

/// <summary>
/// Watches for each caster's Ghostly Carrier, which Core makes and ends without an event, and keeps its token
/// beside the caster's. The carrier shares its caster's square in the rules, except while it delivers a touch spell.
/// </summary>
public partial class CarrierTokens : Node
{
    /// <summary>How far behind the caster's back the carrier hovers, in metres across the screen.</summary>
    [Export] public float BehindMetres { get; set; } = 0.75f;

    /// <summary>A caster's carrier came into being: the caster, then the carrier.</summary>
    public event Action<ICharacter, ICharacter>? Appeared;
    public event Action<ICharacter>? Lost;

    /// <summary>How fast the token closes on its place beside the caster after a flight, per second.</summary>
    [Export] public float Closing { get; set; } = 10f;

    private readonly Dictionary<ICharacter, ICharacter> _casterOf = new();
    private readonly HashSet<ICharacter> _returning = new();
    private CombatSession? _session;
    private UnitTokens? _units;

    /// <summary>Watch <paramref name="session"/>'s casters. Call once per encounter.</summary>
    public void Begin(CombatSession session, UnitTokens units)
    {
        _casterOf.Clear();
        _returning.Clear();
        _session = session;
        _units = units;
    }

    public override void _Process(double delta)
    {
        if (_session?.Runtime is not { } runtime || runtime.Cancellation.IsCancellationRequested || _units == null) return;
        foreach (var caster in _session.Team1.Concat(_session.Team2).ToArray())
            if (GhostlyCarrierBehavior.CarrierOf(caster) is { } carrier && _casterOf.TryAdd(carrier, caster)) Appeared?.Invoke(caster, carrier);
        foreach (var (carrier, caster) in _casterOf.ToArray())
        {
            if (GhostlyCarrierBehavior.CarrierOf(caster) == carrier) { Follow(carrier, caster, (float)delta); continue; }
            _casterOf.Remove(carrier);
            _returning.Remove(carrier);
            Lost?.Invoke(carrier);
        }
    }

    private void Follow(ICharacter carrier, ICharacter caster, float delta)
    {
        // On a delivery the presenter moves the token, square by square.
        if (carrier.GridPosition != caster.GridPosition) { _returning.Add(carrier); return; }
        if (_units!.For(carrier) is not { } token || _units.For(caster) is not { } beside
            || GetViewport().GetCamera3D() is not { } camera) return;
        var right = (camera.GlobalBasis.X with { Y = 0 }).Normalized();
        var place = beside.GlobalPosition + right * (CameraFacing.OnScreen(beside.Facing, camera).X < 0 ? BehindMetres : -BehindMetres);
        if (_returning.Contains(carrier))
        {
            token.GlobalPosition = token.GlobalPosition.Lerp(place, 1f - Mathf.Exp(-Closing * delta));
            if (token.GlobalPosition.DistanceTo(place) > 0.05f) return;
            _returning.Remove(carrier);
        }
        token.GlobalPosition = place;
        token.Facing = beside.Facing;
        token.SetPushed();
    }
}
