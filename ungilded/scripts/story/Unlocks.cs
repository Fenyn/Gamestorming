using System;
using System.IO;
using System.Text.Json;
using Godot;

namespace Ungilded.Story;

/// <summary>What finishing the story opens for good. It has a file of its own, so no save slot or option can take it away.</summary>
public static class Unlocks
{
    private sealed class Earned
    {
        public bool Freeplay { get; set; }
    }

    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true };

    /// <summary>A test points this at its own file.</summary>
    public static string FilePath { get; set; } = "user://unlocks.json";

    /// <summary>The player has finished the Prologue.</summary>
    public static bool Freeplay => Read().Freeplay;

    public static void EarnFreeplay()
    {
        string path = ProjectSettings.GlobalizePath(FilePath);
        try
        {
            File.WriteAllText(path + ".tmp", JsonSerializer.Serialize(new Earned { Freeplay = true }, Json));
            File.Move(path + ".tmp", path, overwrite: true);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"[Unlocks] {path} cannot be written: {e.Message}");
        }
    }

    private static Earned Read()
    {
        string path = ProjectSettings.GlobalizePath(FilePath);
        if (!File.Exists(path)) return new();
        try
        {
            return JsonSerializer.Deserialize<Earned>(File.ReadAllText(path), Json) ?? new();
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException)
        {
            GD.PushError($"[Unlocks] {path} cannot be read: {e.Message}");
            return new();
        }
    }
}
