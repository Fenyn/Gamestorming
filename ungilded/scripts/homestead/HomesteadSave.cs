using System;
using System.Collections.Generic;
using System.IO;
using System.Text.Json;
using System.Text.Json.Serialization;
using Ungilded.Freeplay;

namespace Ungilded.Homestead;

/// <summary>Where the leader stands when the yard opens: by the camp, where the west road comes in, or by the camp with the party of
/// the trip that just ended.</summary>
public enum YardArrival { Camp, Road, Party }

/// <summary>The homestead as it is on disk.</summary>
public sealed class HomesteadSave
{
    /// <summary>2 added the heroes, 3 the buildings and 4 the felled trees. An older file opens without them.</summary>
    public const int CurrentVersion = 4;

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
    public List<string> OpenFields { get; set; } = new();
    public List<string> SelfWateringFields { get; set; } = new();
    public List<FarmSquare> Squares { get; set; } = new();

    public Dictionary<string, BuildingState> Buildings { get; set; } = new();
    public string? Meal { get; set; }
    public int MealDay { get; set; }
    public List<string> Felled { get; set; } = new();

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
            var save = JsonSerializer.Deserialize<HomesteadSave>(File.ReadAllText(path), Json);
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

    /// <summary>Write over the last save. A write that breaks off leaves the last one whole.</summary>
    public static void Write(string path, HomesteadSave save)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        File.WriteAllText(path + ".tmp", JsonSerializer.Serialize(save, Json));
        File.Move(path + ".tmp", path, overwrite: true);
    }
}
