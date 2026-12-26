using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.MapGen;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>One hero or creature the brawl room can field.</summary>
public sealed record BrawlPick(string Id, string Label, int Level, bool IsHero, bool HasArt, EnemyDefinition? Creature = null);

/// <summary>The two sides of a brawl, the hero level and the board.</summary>
public sealed class BrawlLineup
{
    public const string EmptyBoard = "";
    private const string Section = "brawl";

    public List<string> Allies { get; } = new();
    public List<string> Enemies { get; } = new();
    public int HeroLevel { get; set; } = 5;
    public string Biome { get; set; } = EmptyBoard;

    public void Save(string path)
    {
        var file = new ConfigFile();
        file.SetValue(Section, "allies", Allies.ToArray());
        file.SetValue(Section, "enemies", Enemies.ToArray());
        file.SetValue(Section, "level", HeroLevel);
        file.SetValue(Section, "biome", Biome);
        file.Save(path);
    }

    public static BrawlLineup Load(string path, Func<string, bool> known)
    {
        var lineup = new BrawlLineup();
        var file = new ConfigFile();
        if (file.Load(path) != Error.Ok)
        {
            lineup.Allies.Add(FreeplayRoster.All[0].Id);
            return lineup;
        }
        lineup.Allies.AddRange(file.GetValue(Section, "allies", Array.Empty<string>()).AsStringArray().Where(known));
        lineup.Enemies.AddRange(file.GetValue(Section, "enemies", Array.Empty<string>()).AsStringArray().Where(known));
        lineup.HeroLevel = file.GetValue(Section, "level", lineup.HeroLevel).AsInt32();
        lineup.Biome = file.GetValue(Section, "biome", EmptyBoard).AsString();
        return lineup;
    }
}

/// <summary>Everyone the brawl room offers, and the fight a <see cref="BrawlLineup"/> makes.</summary>
public sealed class BrawlRoster
{
    private const int PartyColumn = 5, EnemyColumn = 8, Spacing = 2, FlatSize = 14, FirstRow = 6;
    private static readonly string[] PrologueCreatures =
    {
        PrologueBestiary.SewerRatId, PrologueBestiary.ViciousSewerRatId, PrologueBestiary.DireSewerRatId,
        PrologueBestiary.SewerTyrantId, PrologueBestiary.RatSwarmId,
    };

    private readonly Dictionary<string, BrawlPick> _byId;

    public IReadOnlyList<BrawlPick> Heroes { get; }
    public IReadOnlyList<BrawlPick> Creatures { get; }

    public BrawlRoster(DataManager data)
    {
        Heroes = FreeplayRoster.All.Select(h => new BrawlPick(h.Id, $"{h.Name}, {h.Class}", 0, true, true))
            .Prepend(new BrawlPick(PrologueCast.FriendId, "Friend (level 1)", PrologueCast.Level, true, true)).ToList();
        Creatures = PrologueCreatures.Select(id => PrologueBestiary.Find(id)!).Concat(data.Creatures)
            .DistinctBy(c => c.CreatureName)
            .Select(c => new BrawlPick("creature:" + c.CreatureName, $"{c.StatBlock.CreatureLevel,2}  {c.CreatureName}",
                c.StatBlock.CreatureLevel, false, EnemySpriteMap.HasArt(c.CreatureName), c))
            .OrderBy(p => p.Level).ThenBy(p => p.Creature!.CreatureName).ToList();
        _byId = Heroes.Concat(Creatures).ToDictionary(p => p.Id);
    }

    public BrawlPick? Find(string id) => _byId.GetValueOrDefault(id);

    public CombatSetup? Build(BrawlLineup lineup, int seed)
    {
        var allies = lineup.Allies.Select(id => Find(id)!).ToList();
        var party = allies.Where(p => p.IsHero).Select(p => Hero(p.Id, lineup.HeroLevel)).ToList();
        var helpers = allies.Where(p => !p.IsHero).Select(p => Creature(p, teamId: 1)).ToList();
        var enemies = lineup.Enemies.Select(id => Creature(Find(id)!, teamId: 2)).ToList();

        CombatSetup setup;
        List<PF2eVec> near, far;
        if (lineup.Biome == BrawlLineup.EmptyBoard)
        {
            setup = new CombatSetup { GridWidth = FlatSize, GridHeight = FlatSize, AmbientLight = LightLevel.BrightLight, FixedInitiative = true, RngSeed = seed };
            near = Column(PartyColumn, party.Count + helpers.Count);
            far = Column(EnemyColumn, enemies.Count);
        }
        else
        {
            bool room = RoomCatalog.All.TryGetValue(lineup.Biome, out var template);
            var layout = room ? MapGenerator.GenerateRoom(template!, seed) : MapGenerator.GenerateValidated(lineup.Biome, seed);
            if (layout == null) return null;
            setup = new CombatSetup { Layout = layout, BiomeId = room ? template!.BiomeId : lineup.Biome, FixedInitiative = true, RngSeed = seed, EnemiesLurk = true };
            near = DeploymentPlanner.GetAnchors(layout, teamId: 0, count: party.Count + helpers.Count);
            far = DeploymentPlanner.GetAnchors(layout, teamId: 1, count: enemies.Count);
            var taken = new HashSet<PF2eVec>();
            far = enemies.Select((e, i) => RoomChoice.Start(layout, e, far[Math.Min(i, far.Count - 1)], taken)).ToList();
        }
        Place(setup.Party, party, near, 0);
        foreach (var hero in party) FreeplayLights.LightHeld(hero);
        Place(setup.Allies, helpers, near, party.Count);
        Place(setup.Enemies, enemies, far, 0);
        Mount(setup, party.Concat(helpers).ToList());
        Mount(setup, enemies);
        foreach (var (_, mount) in setup.Mounts.Where(m => m.Rider.CreatureStats?.SourceDefinition == null && FreeplayMounts.IsForSale(m.Mount)))
            setup.Allies.RemoveAll(a => a.Item1 == mount);
        return setup;
    }

    /// <summary>A riding animal that comes right after a smaller creature in its list carries that creature. A graveknight rides its phantom mount.
    /// An animal a merchant sells joins its hero as a bought one does.</summary>
    private static void Mount(CombatSetup setup, List<ICharacter> side)
    {
        for (int i = 0; i < side.Count; i++)
            if (FreeplayMounts.Phantom(side[i]) is { } phantom) setup.Mounts.Add((side[i], phantom));
            else if (i + 1 < side.Count && side[i].CreatureStats?.SourceDefinition is var rider && !FreeplayMounts.IsRidden(rider)
                && FreeplayMounts.IsRidden(side[i + 1].CreatureStats?.SourceDefinition)
                && PF2e.Grid.MovementRules.SizeOf(side[i + 1]) > PF2e.Grid.MovementRules.SizeOf(side[i])) setup.Mounts.Add((side[i], side[i + 1]));
    }

    /// <summary>Rows from the middle of the board outwards. CombatSetup.Normalize moves whoever does not fit.</summary>
    private static List<PF2eVec> Column(int x, int count) => Enumerable.Range(0, count)
        .Select(i => new PF2eVec(x, Math.Clamp(FirstRow + (i % 2 == 0 ? 1 : -1) * ((i + 1) / 2) * Spacing, 0, FlatSize - 1))).ToList();

    private static void Place(List<(ICharacter, PF2eVec)> side, List<ICharacter> units, List<PF2eVec> anchors, int first)
    {
        for (int i = 0; i < units.Count; i++)
            side.Add((units[i], anchors.Count == 0 ? default : anchors[Math.Min(first + i, anchors.Count - 1)]));
    }

    private static ICharacter Hero(string id, int level) => id == PrologueCast.FriendId
        ? PrologueCast.BuildFriend() : PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = id }, level);

    private static ICharacter Creature(BrawlPick pick, int teamId)
    {
        var definition = pick.Creature!;
        if (PrologueBestiary.Find(definition.CreatureId) == null) definition.CreatureId = CreatureSlug.Normalize(definition.CreatureName);
        return CreatureFactory.Create(definition, teamId);
    }
}
