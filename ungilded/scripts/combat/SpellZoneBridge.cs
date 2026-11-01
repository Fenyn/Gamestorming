using System;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Spellcasting.Zones;

namespace Ungilded.Combat;

/// <summary>
/// Connects the encounter's Core spell zones to the host grid. It installs the zone registry on the
/// runtime (tile effect providers, triggers, zones from resolved casts) and copies zone movement
/// cost and Balance DC into the grid tiles the pathfinder reads. It holds no Godot types, so the
/// host tests can build the encounter scope.
///
/// The scope owns one bridge per encounter; the session hands it to the board, and
/// <see cref="SpellZoneMesh3D"/> redraws when <see cref="Version"/> changes. The runtime's
/// cancellation releases the bridge, before the scope clears the grid providers, so every provider
/// the registry wrapped is back in place for the scope's identity checks.
/// </summary>
public sealed class SpellZoneBridge : IDisposable
{
    public SpellZoneRegistry Registry { get; }

    /// <summary>Changes on every zone change. Compare it with the value last drawn.</summary>
    public int Version => Registry.Version;

    /// <summary>Raised after any zone is made, moved, resized or ended.</summary>
    public event Action? Changed;

    private readonly IDisposable _installation;
    private readonly EncounterRuntime _runtime;
    private readonly SpellZoneGridSync _gridSync;
    private readonly System.Threading.CancellationTokenRegistration _release;
    private bool _disposed;

    private SpellZoneBridge(EncounterRuntime runtime, BattleGrid grid)
    {
        _runtime = runtime;
        Registry = SpellZoneRegistry.For(runtime);
        _installation = SpellZoneRegistry.Install(runtime, grid);
        _gridSync = new SpellZoneGridSync(grid, Registry);
        Registry.Changed += RaiseChanged;
        _release = runtime.Cancellation.Register(Dispose);
    }

    /// <summary>Install spell zones for one encounter. Call once, after the grid wires its providers.</summary>
    public static SpellZoneBridge Attach(EncounterRuntime runtime, BattleGrid grid)
    {
        ArgumentNullException.ThrowIfNull(runtime);
        ArgumentNullException.ThrowIfNull(grid);
        return new SpellZoneBridge(runtime, grid);
    }

    /// <summary>True once the encounter released the bridge.</summary>
    public bool Released => _disposed;

    private void RaiseChanged() => Changed?.Invoke();

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        _release.Unregister();
        using var cleanup = _runtime.EnterForCleanup();
        try { _installation.Dispose(); }
        finally
        {
            Registry.Changed -= RaiseChanged;
            _gridSync.Dispose();
        }
    }
}
