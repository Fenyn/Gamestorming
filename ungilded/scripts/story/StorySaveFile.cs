using System;
using System.IO;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;
using Ungilded.Data;

namespace Ungilded.Story;

/// <summary>Reads and writes one story save, and brings a save of an older version up to date.</summary>
public static class StorySaveFile
{
    private sealed class NewerSaveException(int version) : JsonException($"Version {version} is newer than {StorySave.CurrentVersion}.");

    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, Converters = { new JsonStringEnumConverter() } };

    /// <summary>The save at <paramref name="path"/>, or its backup when the save is damaged. This changes no file.</summary>
    /// <param name="from">The file the save came from.</param>
    /// <returns>Null when there is no save, or none this build can read. A save from a newer version is not replaced by its backup.</returns>
    public static StorySave? Read(string path, Action<string> log, out string from)
    {
        from = path;
        if (!File.Exists(path)) return null;
        foreach (string file in new[] { path, SafeFile.BackupOf(path) })
        {
            if (!File.Exists(file)) continue;
            try
            {
                var save = Parse(File.ReadAllText(file));
                from = file;
                return save;
            }
            catch (NewerSaveException e)
            {
                log($"{file} cannot be read: {e.Message}");
                if (file == path) return null;
            }
            catch (Exception e)
            {
                log($"{file} cannot be read: {e.Message}");
                // A file that is locked may be whole, so its backup must not stand in for it.
                if (e is IOException or UnauthorizedAccessException) return null;
            }
        }
        return null;
    }

    /// <summary>Read the text of a save of any version up to the current one.</summary>
    public static StorySave Parse(string text)
    {
        var file = JsonNode.Parse(text) as JsonObject ?? throw new JsonException("The file holds no save.");
        int version = VersionOf(file);
        if (version > StorySave.CurrentVersion) throw new NewerSaveException(version);
        if (version < 1) throw new JsonException($"There is no version {version}.");
        // A change that an older save can't be read with gets its step here: if (version < 2) { change file }.
        var save = file.Deserialize<StorySave>(Json) ?? throw new JsonException("The file is empty.");
        save.Version = StorySave.CurrentVersion;
        return save;
    }

    /// <summary>What a save is on the disk.</summary>
    public static string Text(StorySave save) => JsonSerializer.Serialize(save, Json);

    /// <summary>Write over the last save, which becomes the backup. One that can't be read is renamed instead, so it never takes the place
    /// of a good backup. One of an older version is also kept in its old form.</summary>
    public static void Write(string path, StorySave save, Action<string> log)
    {
        if (File.Exists(path))
        {
            string last = File.ReadAllText(path);
            if (!Readable(last)) SafeFile.SetAside(path, path, "unreadable", log);
            else if (VersionOf(JsonNode.Parse(last)!.AsObject()) is var version && version < StorySave.CurrentVersion) SafeFile.Keep(path, version);
        }
        SafeFile.Write(path, Text(save));
    }

    private static bool Readable(string text)
    {
        try
        {
            Parse(text);
            return true;
        }
        catch (Exception)
        {
            return false;
        }
    }

    private static int VersionOf(JsonObject file) => file["Version"]?.GetValue<int>() ?? 0;
}
