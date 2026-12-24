using System;
using System.IO;
using System.Text.Json;
using System.Text.Json.Serialization;
using Godot;

namespace Ungilded.Story;

/// <summary>The story's one save file, and the save the title hands to the scene it opens.</summary>
public static class StorySaves
{
    private const string DefaultFile = "user://story_save.json";
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, Converters = { new JsonStringEnumConverter() } };

    /// <summary>The save file. A test points this at its own.</summary>
    public static string FilePath { get; set; } = DefaultFile;

    private static StorySave? _pending;

    /// <summary>The next story scene that starts opens from <paramref name="save"/>, or from its beginning on null.</summary>
    public static void OpenNext(StorySave? save) => _pending = save;

    /// <summary>The save to open from. It is given out once.</summary>
    public static StorySave? TakeNext()
    {
        var save = _pending;
        _pending = null;
        return save;
    }

    /// <summary>The save on disk, or null when there is none this build can read.</summary>
    public static StorySave? Read()
    {
        string path = ProjectSettings.GlobalizePath(FilePath);
        if (!File.Exists(path)) return null;
        try
        {
            var save = JsonSerializer.Deserialize<StorySave>(File.ReadAllText(path), Json);
            if (save?.Version == StorySave.CurrentVersion) return save;
            GD.PushWarning($"[StorySaves] {path} is version {save?.Version}, not {StorySave.CurrentVersion}.");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException)
        {
            GD.PushError($"[StorySaves] {path} cannot be read: {e.Message}");
        }
        return null;
    }

    /// <summary>Write <paramref name="save"/> over the last one. A write that breaks off leaves the last one whole.</summary>
    public static bool Write(StorySave save)
    {
        string path = ProjectSettings.GlobalizePath(FilePath);
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            File.WriteAllText(path + ".tmp", JsonSerializer.Serialize(save, Json));
            File.Move(path + ".tmp", path, overwrite: true);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"[StorySaves] {path} cannot be written: {e.Message}");
            return false;
        }
    }
}
