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

/// <summary>Where the party stands: a layout tile of a screen, an exit of that screen for the field to open at, and
/// the way the leader faces.</summary>
public sealed class PlaceSave
{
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
    public List<string> BeatenRoamers { get; set; } = new();
    public List<string> BeatenPacks { get; set; } = new();

    public static FieldSave Of(WorldState world) => new()
    {
        Seed = world.Seed,
        PlayedSpots = Join(world.PlayedSpots),
        UsedExits = Join(world.UsedExits),
        DrainedExits = Join(world.DrainedExits),
        UnlockedExits = Join(world.UnlockedExits),
        SaidGates = world.SaidGates.Order().ToList(),
        BeatenRoamers = Join(world.BeatenRoamers),
        BeatenPacks = Join(world.BeatenPacks),
    };

    public WorldState ToWorld()
    {
        var world = new WorldState { Seed = Seed };
        world.PlayedSpots.UnionWith(Split(PlayedSpots));
        world.UsedExits.UnionWith(Split(UsedExits));
        world.DrainedExits.UnionWith(Split(DrainedExits));
        world.UnlockedExits.UnionWith(Split(UnlockedExits));
        world.SaidGates.UnionWith(SaidGates);
        world.BeatenRoamers.UnionWith(Split(BeatenRoamers));
        world.BeatenPacks.UnionWith(Split(BeatenPacks));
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
    public int Hp { get; set; }
    public int Wounded { get; set; }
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
