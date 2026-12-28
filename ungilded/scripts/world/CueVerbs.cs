using System.Collections.Generic;

namespace Ungilded.World;

/// <summary>The word the key cue shows for each kind of thing the interact key works on.</summary>
public static class CueVerbs
{
    public const string Fallback = "Use", Look = "Look", Take = "Take", Pull = "Pull", Open = "Open", Climb = "Climb", Enter = "Enter", Disarm = "Disarm", Gather = "Gather";

    private static readonly Dictionary<StorySpotKind, string> Spots = new()
    {
        [StorySpotKind.Talk] = "Talk",
        [StorySpotKind.Chest] = Open,
        [StorySpotKind.Save] = "Save",
        [StorySpotKind.Examine] = Look,
    };

    /// <summary>By <see cref="ScreenExit.Door"/>. A way out with no door is a ladder or steps.</summary>
    private static readonly Dictionary<string, string> Exits = new()
    {
        [""] = Climb,
        ["door"] = Open,
        ["hatch"] = Climb,
    };

    /// <summary>The things of a Freeplay dungeon room, by kind.</summary>
    private static readonly Dictionary<string, string> Dungeon = new()
    {
        ["treasure"] = Open,
        ["key"] = Open,
        ["lever"] = Pull,
        ["camp"] = "Rest",
        ["shop"] = "Talk",
        ["retraining"] = "Talk",
        ["wounded"] = "Help",
    };

    public static string For(StorySpotKind kind) => Spots.GetValueOrDefault(kind, Fallback);

    public static string For(ScreenExit exit) => exit.StandsOpen ? Enter : Exits.GetValueOrDefault(exit.Door, Fallback);

    public static string ForDungeon(string kind) => Dungeon.GetValueOrDefault(kind, Fallback);

    public static string For(Terrain.RoomFindKind kind) => kind switch
    {
        Terrain.RoomFindKind.Look => Look,
        Terrain.RoomFindKind.Search => Take,
        Terrain.RoomFindKind.Gather => Gather,
        _ => Fallback,
    };
}
