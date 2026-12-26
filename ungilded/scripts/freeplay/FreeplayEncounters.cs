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
    /// <summary>Swarms have no Strikes, so each one with approved art is named here. Add a row to let another one in.</summary>
    private static readonly string[] Swarms =
    {
        "rat-swarm",
        "spider-swarm",
        "vampire-bat-swarm",
        "centipede-swarm",
        "tooth-fairy-swarm",
        "scorpion-swarm",
        "wasp-swarm",
        "army-ant-swarm",
        "vescavor-swarm",
    };

    public static CombatSetup Build(DataManager data, FreeplayRun run, IReadOnlyList<PF2eCharacter> party,
        IReadOnlyList<(ICharacter Rider, ICharacter Mount)>? mounts = null)
    {
        var node = run.Current ?? throw new InvalidOperationException("No encounter selected.");
        bool boss = node.Kind == FreeplayNodeKind.Boss;
        int seed = FreeplayRun.Mix(run.Seed, node.Id, run.Day);
        var rng = new Random(seed);
        // Real imported stat blocks retain their level and rules. Days select stronger creatures.
        var pool = EligibleCreatures(data);
        if (boss)
        {
            string[] traits = node.Boss == "iron" ? new[] { "humanoid", "construct" } : new[] { "animal", "beast" };
            var themed = pool.Where(e => traits.Any(t => e.CreatureTraits?.HasTraitById(t) == true)).ToArray();
            if (themed.Length > 0) pool = themed;
        }
        if (pool.Length == 0) throw new InvalidOperationException("No supported encounter creatures are loaded.");
        int count = (boss ? 1 : 3) + Math.Clamp((run.Threat - 20) / 2, 0, 7);
        int targetLevel = Math.Clamp(run.Threat + (boss ? 1 : -2), -1, 22);
        int nearest = pool.Min(e => Math.Abs(e.StatBlock.CreatureLevel - targetLevel));
        var candidates = pool.Where(e => Math.Abs(e.StatBlock.CreatureLevel - targetLevel) == nearest).ToArray();
        var foes = Enumerable.Range(0, count).Select(_ => RoomChoice.Pick(candidates, node.Biome, rng)).ToArray();
        var layout = RoomChoice.Board(node.Biome, foes, rng, seed)
            ?? throw new InvalidOperationException("Could not generate the encounter map.");
        return Field(data, run, node, party, mounts, layout, DeploymentPlanner.GetAnchors(layout, 0, party.Count), foes,
            DeploymentPlanner.GetAnchors(layout, 1, count), targetLevel);
    }

    /// <summary>The setup of a fight on <paramref name="layout"/> with everyone in place.</summary>
    internal static CombatSetup Field(DataManager data, FreeplayRun run, FreeplayNode node, IReadOnlyList<PF2eCharacter> party,
        IReadOnlyList<(ICharacter Rider, ICharacter Mount)>? mounts, MapLayout layout, IReadOnlyList<PF2e.Vector2Int> allies,
        IReadOnlyList<EnemyDefinition> foes, IReadOnlyList<PF2e.Vector2Int> positions, int targetLevel)
    {
        int count = foes.Count;
        var setup = new CombatSetup { Layout = layout, BiomeId = node.Biome, RngSeed = FreeplayRun.Mix(run.Seed, node.Id, run.Day), MapKey = run.MapKey(node),
            PlayOutDownedRounds = true, DiseasesThatLastDays = true, LightsCanGoOut = true, EnemiesLurk = true };
        for (int i = 0; i < party.Count; i++) setup.Party.Add((party[i], allies[Math.Min(i, allies.Count - 1)]));
        if (mounts != null) setup.Mounts.AddRange(mounts);
        foreach (var hero in party) FreeplayLights.LightHeld(hero);
        foreach (var anchor in allies.Distinct())
            setup.ThrowableObjects.Add(new PF2e.Grid.ThrowableObject("Loose stone", anchor, CreatureSize.Medium, 4,
                new PF2e.Equipment.ItemStructure { Hardness = 3, MaxHP = 16, BrokenThreshold = 8 }));
        var taken = new HashSet<PF2e.Vector2Int>();
        for (int i = 0; i < count; i++)
        {
            var definition = foes[i];
            var enemy = Add(definition, i);
            if (FreeplayMounts.StartsOnFoot(enemy, FreeplayRun.Mix(run.Seed, node.Id, run.Day), i)) continue;
            if (FreeplayMounts.Phantom(enemy) is { } phantom) setup.Mounts.Add((enemy, phantom));
            // A mount takes the place of the next enemy.
            else if (i + 1 < count && FreeplayMounts.MountFor(data, definition, targetLevel) is { } mount) setup.Mounts.Add((enemy, Add(mount, ++i)));
        }
        return setup;

        ICharacter Add(EnemyDefinition definition, int place)
        {
            var enemy = CreatureFactory.Create(definition, 2,
                run.Threat > 22 ? CreatureAdjustment.Elite : CreatureAdjustment.Normal);
            setup.Enemies.Add((enemy, RoomChoice.Start(layout, enemy, positions[Math.Min(place, positions.Count - 1)], taken)));
            return enemy;
        }
    }

    private static bool IsSwarm(EnemyDefinition creature) => Swarms.Contains(CreatureSlug.Normalize(creature.CreatureName));

    /// <summary>Imported creatures the current freeplay AI can field. Mitflit's printed innate
    /// spells stay on its definition; the existing creature factory gives it supported strikes and
    /// movement even when a printed spell has no registered action.</summary>
    public static EnemyDefinition[] EligibleCreatures(DataManager data) => data.Creatures
        .Where(e => (e.StatBlock.Strikes is { Length: > 0 } || IsSwarm(e))
            && e.StatBlock.MaxHP > 0 && e.StatBlock.SpeedInFeet > 0
            && e.StatBlock.CreatureSize <= CreatureSize.Large
            && EnemySpriteMap.HasArt(e.CreatureName)
            && (e.ImportedSpellcasting == null || CreatureSlug.Normalize(e.CreatureName) == "mitflit"))
        .OrderBy(e => e.CreatureName).ToArray();
}
