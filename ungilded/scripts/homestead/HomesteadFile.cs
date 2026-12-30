using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;

namespace Ungilded.Homestead;

/// <summary>What <see cref="HomesteadFile.Load"/> had to do. In both cases but the first the bad files are kept under another name.</summary>
public enum SaveRepair { None, OlderSave, NewGame }

/// <summary>What <see cref="HomesteadFile.Look"/> found. Newer means a later version of the game wrote it.</summary>
public enum SaveFound { None, Usable, Newer, Unreadable }

/// <summary>Reads and writes the one homestead file, and keeps the save before it as a backup.</summary>
public static class HomesteadFile
{
    private const string Damaged = "damaged";

    private sealed class NewerSaveException(int version) : JsonException($"Version {version} is newer than {HomesteadSave.CurrentVersion}.");

    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, IncludeFields = true, Converters = { new JsonStringEnumConverter() } };

    /// <summary>Where the save before the last one is.</summary>
    public static string BackupOf(string path) => path + ".bak";

    /// <summary>Open the save, or the backup when the save is damaged. A file that can't be used is renamed beside its place.
    /// Only a file that is there but can't be opened throws, and then nothing was moved.</summary>
    /// <param name="use">Turns a save into what the game plays. The save counts as damaged when this throws.</param>
    /// <param name="log">Takes a line for each thing that was wrong.</param>
    /// <returns>Null when there is no save, or none that can be used.</returns>
    public static T? Load<T>(string path, Func<HomesteadSave, T> use, Action<string> log, out SaveRepair repair) where T : class
    {
        repair = SaveRepair.None;
        if (!File.Exists(path)) return null;
        if (Try(path, use, log) is { } game) return game;
        string backup = BackupOf(path);
        bool hasBackup = File.Exists(backup);
        var older = hasBackup ? Try(backup, use, log) : null;
        SetAside(path, path, Damaged, log);
        if (older != null) File.Copy(backup, path);
        else if (hasBackup) SetAside(backup, path, Damaged, log);
        repair = older != null ? SaveRepair.OlderSave : SaveRepair.NewGame;
        return older;
    }

    /// <summary>What is there to open, and the save as <see cref="Load"/> would find it. This changes no file.</summary>
    public static SaveFound Look(string path, out HomesteadSave? save)
    {
        save = null;
        if (!File.Exists(path)) return SaveFound.None;
        foreach (string file in new[] { path, BackupOf(path) })
        {
            try
            {
                if (!File.Exists(file)) continue;
                save = Read(file);
                return SaveFound.Usable;
            }
            catch (NewerSaveException) when (file == path)
            {
                return SaveFound.Newer;
            }
            catch (Exception)
            {
                // Load says what is wrong with it.
            }
        }
        return SaveFound.Unreadable;
    }

    /// <summary>Make room for a new game: rename the save and its backup, so that <see cref="Load"/> finds neither. The save goes last. When
    /// a file can't be renamed this throws, and the save is still in its place.</summary>
    public static void Replace(string path, Action<string> log)
    {
        foreach (string file in new[] { BackupOf(path), path })
            if (File.Exists(file)) SetAside(file, path, "replaced", log);
    }

    private static T? Try<T>(string path, Func<HomesteadSave, T> use, Action<string> log) where T : class
    {
        try
        {
            var save = Read(path);
            if (save.Version < HomesteadSave.CurrentVersion) Keep(path, save.Version);
            return use(save);
        }
        catch (Exception e) when (e is not (IOException or UnauthorizedAccessException))
        {
            log($"{path} cannot be used: {e}");
            return null;
        }
    }

    private static HomesteadSave Read(string path) => Parse(File.ReadAllText(path));

    /// <summary>Read the text of a save of any version up to the current one.</summary>
    public static HomesteadSave Parse(string text)
    {
        var file = JsonNode.Parse(text) as JsonObject ?? throw new JsonException("The file holds no save.");
        int version = file["Version"]?.GetValue<int>() ?? 0;
        if (version > HomesteadSave.CurrentVersion) throw new NewerSaveException(version);
        if (version < 1) throw new JsonException($"There is no version {version}.");
        if (version < HomesteadSave.WoodVersion)
        {
            if (file["Slots"] is JsonArray slots)
                for (int i = 0; i < slots.Count; i++)
                    if (IsTimber(slots[i])) slots[i] = Wood;
            CallTimberWood(file);
        }
        return file.Deserialize<HomesteadSave>(Json) ?? throw new JsonException("The file is empty.");
    }

    /// <summary>Give a file a free name with the reason and the time in it.</summary>
    private static void SetAside(string file, string path, string why, Action<string> log)
    {
        string stem = Path.Combine(Path.GetDirectoryName(path)!, $"{Path.GetFileNameWithoutExtension(path)}.{why}-{DateTime.Now:yyyyMMdd-HHmmss}");
        string aside = Enumerable.Range(1, int.MaxValue).Select(n => $"{stem}-{n}.json").First(name => !File.Exists(name));
        File.Move(file, aside);
        log($"{file} is now {aside}");
    }

    /// <summary>Copy an older file beside its place, because the next write is in the new form.</summary>
    private static void Keep(string path, int version)
    {
        string kept = $"{path}.v{version}-backup";
        if (!File.Exists(kept)) File.Copy(path, kept);
    }

    /// <summary>Copy the save as it is now, before the game gives up something in it.</summary>
    /// <returns>The copy, or null when there is no save.</returns>
    public static string? KeepCopy(string path)
    {
        if (!File.Exists(path)) return null;
        string kept = Path.ChangeExtension(path, null) + $".before-repair-{DateTime.Now:yyyyMMdd-HHmmss}.json";
        File.Copy(path, kept, overwrite: true);
        return kept;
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

    /// <summary>What a save is on the disk.</summary>
    public static string Text(HomesteadSave save) => JsonSerializer.Serialize(save, Json);

    /// <summary>Write over the last save, which becomes the backup. The new one is on the disk before it takes the place, so a write that
    /// breaks off leaves the last one whole.</summary>
    public static void Write(string path, string save)
    {
        string fresh = path + ".tmp";
        byte[] text = Encoding.UTF8.GetBytes(save);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        using (var stream = File.Create(fresh))
        {
            stream.Write(text);
            stream.Flush(flushToDisk: true);
        }
        if (File.Exists(path)) File.Copy(path, BackupOf(path), overwrite: true);
        File.Move(fresh, path, overwrite: true);
    }
}
