using System;
using System.Collections.Generic;
using System.Text.Json.Serialization;
using Ungilded.Freeplay;
using Ungilded.Gathering;

namespace Ungilded.Homestead;

/// <summary>Where the leader stands when the yard opens: by the bed, where the west road comes in, or by the camp fire with the party of
/// the trip that just ended.</summary>
public enum YardArrival { Camp, Road, Party }

/// <summary>A square of the four fields the farm had before version 5.</summary>
public sealed record OldFieldSquare(string? Crop, int Grown);

/// <summary>The homestead as it is on disk.</summary>
public sealed class HomesteadSave
{
    /// <summary>2 added the heroes, 3 the buildings, 4 the felled trees and 5 the farm on a map of its own. An older file opens without them.
    /// In 6 the item timber is called wood. In 7 the shade trees of the farm can be cut. 8 added the
    /// player's own hero. From 9 on, gear is counted among the items, and the packs of a trip and the research are kept.</summary>
    public const int CurrentVersion = 9;
    public const int FarmVersion = 5;
    public const int WoodVersion = 6;
    public const int ShadeVersion = 7;
    public const int GearVersion = 9;

    public int Version { get; set; } = CurrentVersion;
    public int Day { get; set; } = 1;
    public int Minute { get; set; }
    public int Gold { get; set; }
    public int Water { get; set; }

    /// <summary>The leader's energy. Null in a file from before it, which reads as full.</summary>
    public int? Energy { get; set; }

    /// <summary>The item in each slot of the backpack. Null in a file from before it.</summary>
    public List<string?>? Slots { get; set; }
    public int PackRow { get; set; }
    public int HeldSlot { get; set; }
    public Dictionary<string, int> Items { get; set; } = new();

    /// <summary>The wild things of the farm, a letter for each square.</summary>
    public List<string> Wild { get; set; } = new();
    public List<FarmSquare> Tilled { get; set; } = new();

    /// <summary>What the player put on the farm.</summary>
    public List<PlacedThing> Placed { get; set; } = new();

    /// <summary>The fields of a file from before version 5, read once for what grew on them.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] public List<OldFieldSquare>? Squares { get; set; }

    public Dictionary<string, BuildingState> Buildings { get; set; } = new();
    public string? Meal { get; set; }
    public int MealDay { get; set; }
    public List<string> Felled { get; set; } = new();

    /// <summary>What finished buildings opened and the yard has not shown yet.</summary>
    public List<string> News { get; set; } = new();

    /// <summary>The gear whose blueprint is known in the morning, or null.</summary>
    public string? Research { get; set; }

    /// <summary>The day each used spot is back, by map and spot id.</summary>
    public Dictionary<string, Dictionary<string, int>> Gathered { get; set; } = new();

    /// <summary>What lies on the ground of each map, by screen. A file from before it has none.</summary>
    public Dictionary<string, List<GroundItem>> Ground { get; set; } = new();

    /// <summary>What the party has seen of each map, as <see cref="World.ExploredTiles.Write"/> puts it.</summary>
    public Dictionary<string, string> Explored { get; set; } = new();

    /// <summary>The longest fish of each kind, in centimetres.</summary>
    public Dictionary<string, int> Longest { get; set; } = new();

    /// <summary>The heroes, what they opened, and the trip under way.</summary>
    public FreeplayProgress? Roster { get; set; }
    public int? TripMinutes { get; set; }
    public YardArrival Arrival { get; set; }

    /// <summary>The first talk of the game has not played. An older file has no such entry and counts as past it.</summary>
    public bool IntroPending { get; set; }

    /// <summary>What the player called the homestead, or null when they gave it no name.</summary>
    public string? HomeName { get; set; }
}
