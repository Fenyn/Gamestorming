using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;
using Godot;

namespace Ungilded.Story;

/// <summary>One save slot as it is on disk.</summary>
/// <param name="Number">1 for the first slot.</param>
/// <param name="Save">Null when the slot is empty or this build can't read it.</param>
/// <param name="When">When the file was written, or null for an empty slot.</param>
public sealed record SaveSlot(int Number, StorySave? Save, DateTime? When)
{
    public bool Used => When != null;
}

/// <summary>The story's save slots, one file each, and the save the title hands to the scene it opens.</summary>
public static class StorySaves
{
    private const string DefaultFile = "user://story_save.json";
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, Converters = { new JsonStringEnumConverter() } };

    public const int SlotCount = 3;

    /// <summary>The first slot's file. The others stand beside it with their number at the end. A test points this at its own.</summary>
    public static string FilePath { get; set; } = DefaultFile;

    private static StorySave? _pending;

    /// <summary>The slot this run was loaded from or last saved in, or 0 for a run that has none.</summary>
    public static int RunSlot { get; private set; }

    /// <summary>The next story scene that starts opens from the beginning.</summary>
    public static void OpenNew() => (_pending, RunSlot) = (null, 0);

    /// <summary>The next story scene that starts opens from <paramref name="slot"/>. False when it holds no save.</summary>
    public static bool OpenSlot(int slot)
    {
        if (Read(slot) is not { } save) return false;
        (_pending, RunSlot) = (save, slot);
        return true;
    }

    public static string PathOf(int slot)
    {
        string path = ProjectSettings.GlobalizePath(FilePath);
        return slot == 1 ? path : Path.Combine(Path.GetDirectoryName(path)!, $"{Path.GetFileNameWithoutExtension(path)}_{slot}{Path.GetExtension(path)}");
    }

    public static IReadOnlyList<SaveSlot> Slots() => Enumerable.Range(1, SlotCount).Select(slot =>
    {
        string path = PathOf(slot);
        return new SaveSlot(slot, Read(slot), File.Exists(path) ? File.GetLastWriteTime(path) : null);
    }).ToList();

    /// <summary>The slot saved last among those that can be read, or null.</summary>
    public static SaveSlot? Newest() => Slots().Where(s => s.Save != null).MaxBy(s => s.When);

    /// <summary>The slot to offer first for a save: the run's own, else an empty one, else the oldest.</summary>
    public static int SlotToSave()
    {
        if (RunSlot > 0) return RunSlot;
        var slots = Slots();
        return (slots.FirstOrDefault(s => !s.Used) ?? slots.MinBy(s => s.When)!).Number;
    }

    /// <summary>The save to open from. It is given out once.</summary>
    public static StorySave? TakeNext()
    {
        var save = _pending;
        _pending = null;
        return save;
    }

    /// <summary>The save in a slot, or null when there is none this build can read.</summary>
    public static StorySave? Read(int slot)
    {
        string path = PathOf(slot);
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

    /// <summary>Write <paramref name="save"/> over what <paramref name="slot"/> holds. A write that breaks off leaves the last one whole.</summary>
    public static bool Write(StorySave save, int slot)
    {
        string path = PathOf(slot);
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            File.WriteAllText(path + ".tmp", JsonSerializer.Serialize(save, Json));
            File.Move(path + ".tmp", path, overwrite: true);
            RunSlot = slot;
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"[StorySaves] {path} cannot be written: {e.Message}");
            return false;
        }
    }
}
