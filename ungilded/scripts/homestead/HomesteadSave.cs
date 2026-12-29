using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;
using Ungilded.Freeplay;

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
    /// In 6 the item timber is called wood.</summary>
    public const int CurrentVersion = 6;
    public const int FarmVersion = 5;
    public const int WoodVersion = 6;

    public int Version { get; set; } = CurrentVersion;
    public int Day { get; set; } = 1;
    public int Minute { get; set; }
    public int Gold { get; set; }
    public int Water { get; set; }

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

    /// <summary>The day each used spot is back, by map and spot id.</summary>
    public Dictionary<string, Dictionary<string, int>> Gathered { get; set; } = new();

    /// <summary>The longest fish of each kind, in centimetres.</summary>
    public Dictionary<string, int> Longest { get; set; } = new();

    /// <summary>The heroes, what they opened, and the trip under way.</summary>
    public FreeplayProgress? Roster { get; set; }
    public int? TripMinutes { get; set; }
    public YardArrival Arrival { get; set; }
}

/// <summary>Reads and writes the one homestead file.</summary>
public static class HomesteadFile
{
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, IncludeFields = true, Converters = { new JsonStringEnumConverter() } };

    /// <summary>The save, or null when there is no file. A file this build can't read is renamed beside its place, so the next
    /// write does not lose it, and <paramref name="problem"/> says so.</summary>
    public static HomesteadSave? Read(string path, out string? problem)
    {
        problem = null;
        if (!File.Exists(path)) return null;
        string why;
        try
        {
            var file = JsonNode.Parse(File.ReadAllText(path)) as JsonObject;
            if (file?["Version"]?.GetValue<int>() < HomesteadSave.WoodVersion)
            {
                if (file["Slots"] is JsonArray slots)
                    for (int i = 0; i < slots.Count; i++)
                        if (IsTimber(slots[i])) slots[i] = Wood;
                CallTimberWood(file);
            }
            var save = file.Deserialize<HomesteadSave>(Json);
            if (save?.Version is >= 1 and < HomesteadSave.CurrentVersion) Keep(path, save.Version);
            if (save?.Version is >= 1 and <= HomesteadSave.CurrentVersion) return save;
            why = $"version {save?.Version}, newer than {HomesteadSave.CurrentVersion}";
        }
        catch (JsonException e)
        {
            why = e.Message;
        }
        string aside = Path.ChangeExtension(path, $".{DateTime.Now:yyyyMMdd-HHmmss}.json");
        File.Move(path, aside);
        problem = $"{path} cannot be read ({why}). It is now {aside}.";
        return null;
    }

    /// <summary>Copy an older file beside its place, because the next write is in the new form.</summary>
    private static void Keep(string path, int version)
    {
        string kept = $"{path}.v{version}-backup";
        if (!File.Exists(kept)) File.Copy(path, kept);
    }

    private const string Timber = "timber", Wood = "wood";

    private static bool IsTimber(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) && text == Timber;

    /// <summary>In the chest, in a trip's haul and in the finds of its rooms. A spell is called timber too, so no other text changes.</summary>
    private static void CallTimberWood(JsonNode? node)
    {
        if (node is JsonArray list)
            foreach (var entry in list) CallTimberWood(entry);
        if (node is not JsonObject thing) return;
        if (thing["Items"] is JsonObject items && items.Remove(Timber, out var count)) items[Wood] = count;
        if (IsTimber(thing["Item"])) thing["Item"] = Wood;
        foreach (var (_, value) in thing.ToList()) CallTimberWood(value);
    }

    /// <summary>Write over the last save. A write that breaks off leaves the last one whole.</summary>
    public static void Write(string path, HomesteadSave save)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        File.WriteAllText(path + ".tmp", JsonSerializer.Serialize(save, Json));
        File.Move(path + ".tmp", path, overwrite: true);
    }
}
