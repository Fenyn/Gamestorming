using System;
using System.Collections.Generic;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Registry scans shared by the strike, spell and skill executors, plus the one action-economy
/// reason string they all print. Read-only: nothing here changes battle state.
/// </summary>
internal static class CombatantQuery
{
    /// <summary>
    /// Living combatants on the wanted side that satisfy <paramref name="inRange"/>. The single
    /// registry scan behind strike targets and spell targets — each caller brings its own range test
    /// (weapon reach uses FlankingCalculator, spell range uses the PF2e diagonal distance). Allies
    /// include the source itself. Yields nothing when no registry is wired.
    /// </summary>
    /// <summary>The registry of the encounter <paramref name="actor"/> fights in, for callers that
    /// hold only the actor (catalog rules, class and feat AI). Null when it fights in none.</summary>
    internal static CombatantRegistry? RegistryOf(ICharacter actor) => EncounterRuntime.Of(actor)?.World.Registry;

    /// <param name="registry">The encounter's registry (the runtime's World.Registry). Null yields nothing.</param>
    internal static IEnumerable<ICharacter> ScanCombatants(CombatantRegistry? registry,
        ICharacter source, bool enemies, Func<ICharacter, bool> inRange)
    {
        if (registry == null) yield break;

        foreach (var other in registry.All)
        {
            if (other.Health == null || other.Health.IsDead) continue;
            if ((other.TeamId == source.TeamId) == enemies) continue;
            if (inRange(other)) yield return other;
        }
    }

    /// <summary>Living combatants on the wanted side within <paramref name="rangeTiles"/>.</summary>
    /// <param name="registry">The encounter's registry. Null yields nothing.</param>
    internal static IEnumerable<ICharacter> TargetsInRange(CombatantRegistry? registry,
        ICharacter caster, int rangeTiles, bool enemies)
        => ScanCombatants(registry, caster, enemies, other => AreaCalculator.GetPF2eDistance(
            caster.GridPosition, caster.TileWidth, other.GridPosition, other.TileWidth) <= rangeTiles);

    /// <summary>True when at least one living combatant on the wanted side is in range.</summary>
    internal static bool AnyTargetInRange(CombatantRegistry? registry, ICharacter actor, int rangeTiles, bool enemies)
    {
        foreach (var _ in TargetsInRange(registry, actor, rangeTiles, enemies))
            return true;
        return false;
    }

    /// <summary>"Needs 2 actions (1 left)" — the shared action-economy unavailability reason.</summary>
    internal static string NeedsActionsReason(int cost, int remaining)
        => $"Needs {cost} action{(cost == 1 ? "" : "s")} ({remaining} left)";
}
