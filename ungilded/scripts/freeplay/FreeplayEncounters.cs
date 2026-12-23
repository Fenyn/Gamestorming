using System;
using System.Linq;
using System.Collections.Generic;
using Ungilded.Autoload;
using Ungilded.Combat;
using PF2e.Core;
using PF2e.Data;
using PF2e.MapGen;
using Ungilded.Data;

namespace Ungilded.Freeplay;

public static class FreeplayEncounters
{
    /// <summary>Creatures a boss fight never picks at one threat level. A coordinator's choice of 2026-12-23
    /// that Anthony has not confirmed: the Stonecaster left the party at 33% health there. Delete a row to undo it.</summary>
    private static readonly (string Slug, int Threat)[] BarredBosses = { ("dwarf-stonecaster", 3) };

    public static CombatSetup Build(DataManager data, FreeplayRun run, IReadOnlyList<PF2eCharacter> party)
    {
        var node = run.Current ?? throw new InvalidOperationException("No encounter selected.");
        bool boss = node.Kind == FreeplayNodeKind.Boss;
        int seed = FreeplayRun.Mix(run.Seed, node.Id, run.Day);
        var rng = new Random(seed);
        var layout = MapGenerator.GenerateValidated(node.Biome, seed)
            ?? throw new InvalidOperationException("Could not generate the encounter map.");
        var setup = new CombatSetup { Layout = layout, BiomeId = node.Biome, RngSeed = seed, MapKey = run.MapKey(node),
            PlayOutDownedRounds = true, DiseasesThatLastDays = true };
        var allies = DeploymentPlanner.GetAnchors(layout, 0, party.Count);
        for (int i = 0; i < party.Count; i++) setup.Party.Add((party[i], allies[Math.Min(i, allies.Count - 1)]));
        foreach (var anchor in allies.Distinct())
            setup.ThrowableObjects.Add(new PF2e.Grid.ThrowableObject("Loose stone", anchor, CreatureSize.Medium, 4,
                new PF2e.Equipment.ItemStructure { Hardness = 3, MaxHP = 16, BrokenThreshold = 8 }));
        // Real imported stat blocks retain their level and rules. Days select stronger creatures.
        var pool = EligibleCreatures(data);
        if (boss)
        {
            string[] traits = node.Boss == "iron" ? new[] { "humanoid", "construct" } : new[] { "animal", "beast" };
            var themed = pool.Where(e => traits.Any(t => e.CreatureTraits?.HasTraitById(t) == true)).ToArray();
            if (themed.Length > 0) pool = themed;
            pool = WithoutBarredBosses(pool, run.Threat);
        }
        if (pool.Length == 0) throw new InvalidOperationException("No supported encounter creatures are loaded.");
        int count = (boss ? 1 : 3) + Math.Clamp((run.Threat - 20) / 2, 0, 7);
        var positions = DeploymentPlanner.GetAnchors(layout, 1, count);
        int targetLevel = Math.Clamp(run.Threat + (boss ? 1 : -2), -1, 22);
        int nearest = pool.Min(e => Math.Abs(e.StatBlock.CreatureLevel - targetLevel));
        var candidates = pool.Where(e => Math.Abs(e.StatBlock.CreatureLevel - targetLevel) == nearest).ToArray();
        for (int i = 0; i < count; i++)
        {
            var definition = candidates[rng.Next(candidates.Length)];
            var enemy = CreatureFactory.Create(definition, 2,
                run.Threat > 22 ? CreatureAdjustment.Elite : CreatureAdjustment.Normal);
            setup.Enemies.Add((enemy, positions[Math.Min(i, positions.Count - 1)]));
        }
        return setup;
    }

    private static EnemyDefinition[] WithoutBarredBosses(EnemyDefinition[] pool, int threat)
    {
        var kept = pool.Where(e => !BarredBosses.Any(b => b.Threat == threat && b.Slug == CreatureSlug.Normalize(e.CreatureName))).ToArray();
        return kept.Length > 0 ? kept : pool;
    }

    /// <summary>Imported creatures the current freeplay AI can field. Mitflit's printed innate
    /// spells stay on its definition; the existing creature factory gives it supported strikes and
    /// movement even when a printed spell has no registered action.</summary>
    public static EnemyDefinition[] EligibleCreatures(DataManager data) => data.Creatures
        .Where(e => e.StatBlock.Strikes is { Length: > 0 }
            && e.StatBlock.MaxHP > 0 && e.StatBlock.SpeedInFeet > 0
            && e.StatBlock.CreatureSize <= CreatureSize.Large
            && (e.ImportedSpellcasting == null || CreatureSlug.Normalize(e.CreatureName) == "mitflit"))
        .OrderBy(e => e.CreatureName).ToArray();
}
