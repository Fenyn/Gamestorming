using System;
using System.Collections.Generic;
using PF2e.Core;
using PF2e.MapGen;
using Ungilded.Combat;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Content;

/// <summary>One enemy of an authored battle: the anchor it stands on, its bestiary id, and an
/// optional max HP that replaces the stat block's. <paramref name="ArtName"/> is the creature whose sprite it wears, if not its own.</summary>
public sealed record PrologueSpawn(string Anchor, string CreatureId, int? MaxHp = null, string ArtName = "");

/// <summary>A torch hung by hand on a battle board: its <see cref="Wall"/> tile and the
/// <see cref="Face"/> that looks onto floor (0 north, 1 east, 2 south, 3 west; north is -y).</summary>
public readonly record struct BoardTorch(PF2eVec Wall, int Face)
{
    /// <summary>The floor tile in front of the face, where the torch's light falls from.</summary>
    public PF2eVec Floor => Face switch
    {
        0 => new PF2eVec(Wall.x, Wall.y - 1),
        1 => new PF2eVec(Wall.x + 1, Wall.y),
        2 => new PF2eVec(Wall.x, Wall.y + 1),
        _ => new PF2eVec(Wall.x - 1, Wall.y),
    };
}

/// <summary>
/// One authored Prologue battle map: the layout, every named tile (party anchors, enemy anchors,
/// script marks such as flank tiles) and the enemy list. <see cref="ToSetup"/> turns it into a
/// <see cref="CombatSetup"/>. Plain data, no Godot types.
/// </summary>
public sealed record PrologueBattle
{
    public const string PlayerAnchor = "player";
    public const string FriendAnchor = "friend";

    public required string Id { get; init; }
    public required MapLayout Layout { get; init; }

    /// <summary>The authored halo around <see cref="Layout"/>, or null for a synthesized one.</summary>
    public HaloPlan? Halo { get; init; }

    public string BiomeId { get; init; } = SewerBoard.BiomeId;

    /// <summary>The time of day (<see cref="CombatSetup.LookId"/>).</summary>
    public string LookId { get; init; } = "";

    /// <summary>How far the day has passed (<see cref="CombatSetup.DayShare"/>).</summary>
    public float DayShare { get; init; }
    public required IReadOnlyDictionary<string, PF2eVec> Anchors { get; init; }
    public required IReadOnlyList<PrologueSpawn> Enemies { get; init; }

    /// <summary>Torches hung by hand on top of the ones the board's dressing places.</summary>
    public IReadOnlyList<BoardTorch> Torches { get; init; } = Array.Empty<BoardTorch>();

    /// <summary>Floor tiles a fire bowl stands free on (<see cref="CombatSetup.Braziers"/>).</summary>
    public IReadOnlyList<PF2eVec> Braziers { get; init; } = Array.Empty<PF2eVec>();

    public int Width => Layout.Width;
    public int Height => Layout.Height;

    public PF2eVec Anchor(string name) => Anchors.TryGetValue(name, out var tile) ? tile
        : throw new KeyNotFoundException($"[PrologueBattle] {Id} has no anchor '{name}'.");

    /// <summary>Makes an enemy from its bestiary id and team, for a battle whose creatures differ from the bestiary's. Null uses
    /// the bestiary.</summary>
    public Func<string, int, PF2eCharacter>? Maker { get; init; }

    /// <summary>Fresh enemies in <see cref="Enemies"/> order.</summary>
    public List<PF2eCharacter> CreateEnemies(int teamId = 2)
    {
        var enemies = new List<PF2eCharacter>(Enemies.Count);
        foreach (var spawn in Enemies)
            enemies.Add(Maker?.Invoke(spawn.CreatureId, teamId) ?? PrologueBestiary.Create(spawn.CreatureId, teamId, spawn.MaxHp));
        return enemies;
    }

    /// <summary>A combat setup with the two heroes on their anchors and <paramref name="enemies"/>
    /// (in <see cref="Enemies"/> order) on theirs.</summary>
    public CombatSetup ToSetup(ICharacter player, ICharacter friend, IReadOnlyList<ICharacter> enemies, int? rngSeed = null)
    {
        if (enemies.Count != Enemies.Count)
            throw new ArgumentException($"[PrologueBattle] {Id} expects {Enemies.Count} enemies, got {enemies.Count}.");
        var setup = new CombatSetup { Layout = Layout, Halo = Halo, BiomeId = BiomeId, LookId = LookId, DayShare = DayShare, RngSeed = rngSeed,
            MapKey = $"prologue/{Id}", Braziers = Braziers, KeepsBoardClear = World.OpenAir.Is(BiomeId) };
        setup.Party.Add((player, Anchor(PlayerAnchor)));
        setup.Party.Add((friend, Anchor(FriendAnchor)));
        for (int i = 0; i < enemies.Count; i++)
        {
            setup.Enemies.Add((enemies[i], Anchor(Enemies[i].Anchor)));
            if (Enemies[i].ArtName.Length > 0) setup.ArtNames[enemies[i]] = Enemies[i].ArtName;
        }
        return setup;
    }

    /// <summary>Build both pregens and the enemies, then the setup. Requires GameDataLoader.</summary>
    public CombatSetup BuildSetup(int? rngSeed = null)
        => ToSetup(PrologueCast.BuildPlayer(), PrologueCast.BuildFriend(), CreateEnemies(), rngSeed);
}
