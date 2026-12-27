using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Knowledge;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>A story run as a save point writes it: what the field remembers, where the party stands, who wears what,
/// and the party itself. Plain data; <see cref="StorySaves"/> reads and writes the file.</summary>
public sealed class StorySave
{
    public const int CurrentVersion = 1;

    public int Version { get; set; } = CurrentVersion;
    public FieldSave Field { get; set; } = new();
    public PlaceSave Place { get; set; } = new();
    public List<AccessorySave> Accessories { get; set; } = new();
    public PartySave Party { get; set; } = new();
}

/// <summary>Where the party stands: a tile of a screen's scene, an exit of that screen for the field to open at, and
/// the way the leader faces.</summary>
public sealed class PlaceSave
{
    /// <summary>The start screen of the Field beat, or empty in a save from before there were two.</summary>
    public string Field { get; set; } = "";
    public string Screen { get; set; } = "";
    public string Exit { get; set; } = "";
    public int X { get; set; }
    public int Y { get; set; }
    public float FacingX { get; set; }
    public float FacingY { get; set; }
}

public sealed class AccessorySave
{
    public string Accessory { get; set; } = "";
    public string Speaker { get; set; } = "";
    public AccessoryState State { get; set; }
}

/// <summary>A <see cref="WorldState"/>. Each pair is "screen:id".</summary>
public sealed class FieldSave
{
    public int Seed { get; set; }
    public List<string> PlayedSpots { get; set; } = new();
    public List<string> UsedExits { get; set; } = new();
    public List<string> DrainedExits { get; set; } = new();
    public List<string> UnlockedExits { get; set; } = new();
    public List<string> SaidGates { get; set; } = new();
    public List<string> LeftBeats { get; set; } = new();
    public List<string> BeatenRoamers { get; set; } = new();
    public List<string> BeatenPacks { get; set; } = new();
    /// <summary>The story steps done, or null in a save from before the lower ward and in a run that began past it: all are done then.</summary>
    public List<string>? Steps { get; set; }
    /// <summary>The time of day outside. A save from before it has 0, and the field moves it on to the maps the party has been to.</summary>
    public float DayShare { get; set; }
    /// <summary>What the minimap shows of each screen (<see cref="ExploredTiles.Write"/>). A save from before it has none.</summary>
    public Dictionary<string, string> Explored { get; set; } = new();

    public static FieldSave Of(WorldState world) => new()
    {
        Seed = world.Seed,
        PlayedSpots = Join(world.PlayedSpots),
        UsedExits = Join(world.UsedExits),
        DrainedExits = Join(world.DrainedExits),
        UnlockedExits = Join(world.UnlockedExits),
        SaidGates = world.SaidGates.Order().ToList(),
        LeftBeats = world.LeftBeats.Order().ToList(),
        BeatenRoamers = Join(world.BeatenRoamers),
        BeatenPacks = Join(world.BeatenPacks),
        Steps = world.Steps?.Order().ToList(),
        DayShare = world.DayShare,
        Explored = world.Explored.OrderBy(pair => pair.Key).ToDictionary(pair => pair.Key, pair => pair.Value.Write()),
    };

    public WorldState ToWorld()
    {
        var world = new WorldState { Seed = Seed };
        world.PlayedSpots.UnionWith(Split(PlayedSpots));
        world.UsedExits.UnionWith(Split(UsedExits));
        world.DrainedExits.UnionWith(Split(DrainedExits));
        world.UnlockedExits.UnionWith(Split(UnlockedExits));
        world.SaidGates.UnionWith(SaidGates);
        world.LeftBeats.UnionWith(LeftBeats);
        world.BeatenRoamers.UnionWith(Split(BeatenRoamers));
        world.BeatenPacks.UnionWith(Split(BeatenPacks));
        if (Steps != null) world.CountSteps(Steps);
        world.PassDayTo(DayShare);
        foreach (var (screen, tiles) in Explored)
            if (ExploredTiles.Read(tiles) is { } read) world.Explored[screen] = read;
        return world;
    }

    private static List<string> Join(IEnumerable<(string Screen, string Id)> pairs) =>
        pairs.Select(p => $"{p.Screen}:{p.Id}").Order().ToList();

    private static IEnumerable<(string, string)> Split(IEnumerable<string> pairs) =>
        pairs.Select(p => p.Split(':', 2)).Select(p => (p[0], p[1]));
}

/// <summary>The heroes between fights, in party order, and what the party has learned.</summary>
public sealed class PartySave
{
    /// <summary>Minutes since the daily preparations.</summary>
    public long Minute { get; set; }
    public List<HeroSave> Heroes { get; set; } = new();
    public Dictionary<string, JournalEntryData> Journal { get; set; } = new();
    public List<string> TipsShown { get; set; } = new();
}

public sealed class HeroSave
{
    /// <summary>Null in a save that kept no HP. The hero then starts at full.</summary>
    public int? Hp { get; set; }
    public int Wounded { get; set; }
    /// <summary>The <see cref="PartySave.Minute"/> this hero's last Treat Wounds began, or null when they can be treated.</summary>
    public long? TreatedAt { get; set; }
    /// <summary>Null in a save from before the equipment page. The hero then keeps the starting gear.</summary>
    public GearSave? Gear { get; set; }
    /// <summary>Null in a save from before the level up page. The hero then stays at level 1.</summary>
    public LevelSave? Levels { get; set; }
    public List<ItemSave> Items { get; set; } = new();
}

public sealed class ItemSave
{
    public string Id { get; set; } = "";
    public string Lifetime { get; set; } = "";
    public int Count { get; set; }
}

/// <summary>The side of a run that carries the heroes from fight to fight.</summary>
public interface ISavesParty
{
    PartySave CaptureParty();

    /// <summary>Make the heroes what <paramref name="saved"/> says, before the run's first fight.</summary>
    void RestoreParty(PartySave saved);
}
