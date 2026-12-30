using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;

namespace Ungilded.Freeplay;

/// <summary>
/// The session owns one runtime for the map phase, <see cref="Exploration"/>. It has a registry and no turn
/// manager or grid. The party is registered in it while it is on the map, so it is the party's encounter
/// between fights. Map-phase rules (exploration casts, poison time, Moth's Supper healing) take it as an
/// argument and enter it themselves; nothing here enters it. A fight registers the party in its own
/// <see cref="Ungilded.Combat.CombatSession"/> runtime, so the party leaves this registry when a fight starts
/// (<see cref="ReleasePartyForCombat"/>) and is registered again when the fight is resolved. Character
/// assembly, drafts and shops need no runtime.
/// </summary>
public sealed partial class FreeplaySession : IDisposable
{
    /// <summary>The map-phase runtime, from session start to <see cref="Dispose"/>.</summary>
    public EncounterRuntime Exploration { get; } = NewExploration();

    /// <summary>A Seek on the map, like one in a fight, updates only the seeker's detection record.</summary>
    private readonly IDisposable _detection = Ungilded.Combat.PerObserverDetection.Claim();

    private static EncounterRuntime NewExploration()
    {
        var runtime = new EncounterRuntime();
        runtime.World.Registry = new CombatantRegistry();
        return runtime;
    }

    /// <summary>Registers the current <see cref="Heroes"/> on the map, replacing the previous party.</summary>
    private void SeatParty()
    {
        var registry = Exploration.World.Registry;
        registry.Clear();
        foreach (var hero in Heroes) registry.Register(hero);
    }

    /// <summary>The party leaves the map before a fight registers it in the fight's runtime.</summary>
    public void ReleasePartyForCombat()
    {
        Exploration.World.Registry.Clear();
        _living = Heroes.Where(hero => !hero.Health.IsDead).Select(hero => hero.Id).ToHashSet();
    }

    /// <summary>The heroes who went into the fight alive. Empty after a load.</summary>
    private HashSet<string> _living = new();

    /// <summary>"Fenwick died", or empty when the last fight killed nobody.</summary>
    private string DiedInFight => UI.FateMark.Died(Heroes.Where(hero => hero.Health.IsDead && _living.Contains(hero.Id)).Select(hero => hero.Name));

    /// <summary>The death that belongs to <see cref="Notice"/>, or empty. Another notice clears it.</summary>
    public string Died { get; private set; } = "";

    public void Dispose()
    {
        try { Exploration.Dispose(); }
        finally { _detection.Dispose(); }
    }
}
