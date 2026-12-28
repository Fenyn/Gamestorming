using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using PF2e.Conditions;
using PF2e.Data;
using PF2e.Import;

namespace Ungilded.Data;

/// <summary>
/// Plain C# adapter over Pf2e.Core's data importers. Owns all pack-loading logic so the
/// DataManager autoload can stay a thin Node adapter (see CLAUDE.md engineering standards).
///
/// Runs the conditions and equipment steps of GameDataLoader.LoadAll, then CreatureImporter.ImportAll
/// for the monster packs. The spell pack is not loaded: the game's spells are authored in
/// PresetSpells and UtilityCantrips, and nothing reads GameDataLoader.Spells.
/// Entries that are not under the ORC licence stay out (<see cref="OpenContent"/>), and so do the packs' creature descriptions.
/// No Godot dependency — diagnostics are surfaced through the optional <c>log</c> callback.
/// </summary>
public sealed class PackLoader
{
    private static readonly string[] CreaturePacks =
    {
        "pathfinder-monster-core",
        "pathfinder-bestiary",
    };

    /// <summary>Project path of the content manifest. The caller globalizes it.</summary>
    public const string ManifestResourcePath = "res://engineering/content-manifest.json";

    private const string ConditionsFolder = "conditions";
    private const string EquipmentFolder = "equipment";
    private const double MillisecondsPerSecond = 1000.0;
    private const double BytesPerMegabyte = 1024.0 * 1024.0;

    private readonly List<EnemyDefinition> _creatures = new();
    private readonly Dictionary<EnemyDefinition, CreatureOrigin> _origins = new();
    private readonly List<PackStage> _stages = new();

    public PackLoader(string dataRoot)
    {
        DataRoot = dataRoot;
    }

    /// <summary>OS-absolute data root (e.g. F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e).</summary>
    public string DataRoot { get; }

    public bool IsLoaded { get; private set; }

    /// <summary>The loader whose packs fill <see cref="GameDataLoader"/>: the last to finish
    /// <see cref="LoadAll"/>. Null before any has.</summary>
    public static PackLoader? Loaded { get; private set; }

    public IReadOnlyList<EnemyDefinition> Creatures => _creatures;

    /// <summary>Time, record count and allocation of each import step in the last <see cref="LoadAll"/>.</summary>
    public IReadOnlyList<PackStage> Stages => _stages;

    /// <summary>The result of the last <see cref="ValidateRequiredContent"/>, or null before it runs.</summary>
    public ContentReport? LastReport { get; private set; }

    public int ConditionCount { get; private set; }
    public int EquipmentCount { get; private set; }
    public int CreatureCount => _creatures.Count;

    /// <summary>Pack folder and file slug that a loaded creature came from.</summary>
    public CreatureOrigin? OriginOf(EnemyDefinition creature) =>
        _origins.TryGetValue(creature, out var origin) ? origin : null;

    /// <summary>
    /// Load every pack under <see cref="DataRoot"/>. Safe to call once at startup.
    /// </summary>
    public void LoadAll(Action<string>? log = null)
    {
        if (!Directory.Exists(DataRoot))
        {
            log?.Invoke($"PackLoader: data root does not exist: {DataRoot}");
            return;
        }

        log?.Invoke($"PackLoader: loading packs from {DataRoot}");
        _stages.Clear();
        _origins.Clear();

        // Two of the three GameDataLoader.LoadAll steps, split so each one is timed.
        string conditionsDir = Path.Combine(DataRoot, ConditionsFolder);
        if (Directory.Exists(conditionsDir))
            Measure(ConditionsFolder, () =>
            {
                ConditionDatabase.Instance = GameDataLoader.LoadConditions(conditionsDir);
                return ConditionDatabase.Instance?.Conditions.Count ?? 0;
            }, log);

        string equipmentDir = Path.Combine(DataRoot, EquipmentFolder);
        if (Directory.Exists(equipmentDir))
            Measure(EquipmentFolder, () =>
            {
                GameDataLoader.LoadEquipment(equipmentDir);
                DropClosedEquipment(equipmentDir);
                return GameDataLoader.Equipment.Count;
            }, log);

        ConditionCount = ConditionDatabase.Instance?.Conditions.Count ?? 0;
        EquipmentCount = GameDataLoader.Equipment.Count;

        // Import creatures file-by-file so a single malformed JSON (e.g. a null splashDamage.value
        // that the engine's ImportAll would rethrow) can't abort the whole catalog.
        _creatures.Clear();
        int skipped = 0;
        foreach (var pack in CreaturePacks)
        {
            var dir = Path.Combine(DataRoot, pack);
            if (!Directory.Exists(dir))
                continue;

            Measure(pack, () =>
            {
                int before = _creatures.Count;
                foreach (var file in Directory.EnumerateFiles(dir, "*.json"))
                {
                    try
                    {
                        var def = ImportCreature(file);
                        if (def == null) continue;
                        string slug = Path.GetFileNameWithoutExtension(file);
                        _creatures.Add(def);
                        _origins[def] = new CreatureOrigin(pack, slug);
                    }
                    catch (Exception ex)
                    {
                        skipped++;
                        log?.Invoke($"PackLoader: skipped {Path.GetFileName(file)} ({ex.GetType().Name}: {ex.Message})");
                    }
                }
                return _creatures.Count - before;
            }, log);
        }
        if (skipped > 0)
            log?.Invoke($"PackLoader: skipped {skipped} malformed creature file(s)");

        IsLoaded = true;
        Loaded = this;
        log?.Invoke(
            $"PackLoader: loaded {ConditionCount} conditions, {EquipmentCount} equipment, {CreatureCount} creatures");
    }

    /// <summary>
    /// Check that every required ID in the manifest file exists in the loaded content. It loads
    /// nothing and changes nothing. A missing manifest skips the check, so development imports
    /// run without one. All missing required IDs go to <paramref name="reportError"/> in one message.
    /// </summary>
    public ContentReport ValidateRequiredContent(
        string manifestPath, Action<string> reportError, Action<string>? log = null)
    {
        if (!File.Exists(manifestPath))
        {
            log?.Invoke($"PackLoader: no content manifest at {manifestPath}; content check skipped");
            return LastReport = new ContentReport { ManifestFound = false };
        }

        long start = Stopwatch.GetTimestamp();
        var manifest = ContentManifest.Parse(File.ReadAllText(manifestPath));
        var missing = new List<string>();
        int count = 0;

        // Freeplay armor is found by slug or base item without the level 0 limit that FindEquipment applies.
        var equipmentIds = GameDataLoader.Equipment
            .Select(item => item.Slug ?? item.BaseItem).Where(id => !string.IsNullOrEmpty(id)).ToHashSet();
        foreach (var entry in manifest.Required.Equipment)
        {
            count++;
            if (!equipmentIds.Contains(entry.Id) && GameDataLoader.FindEquipment(entry.Id) == null)
                missing.Add($"equipment:{entry.Id}");
        }

        foreach (var entry in manifest.Required.Conditions)
        {
            count++;
            bool known = Enum.TryParse<Condition>(entry.Id, out var condition)
                && ConditionDatabase.Instance?.HasCondition(condition) == true;
            if (!known) missing.Add($"condition:{entry.Id}");
        }

        foreach (var creature in manifest.Required.Creatures)
        {
            count++;
            bool loaded = FindCreature(creature.Name) != null;
            bool onDisk = File.Exists(Path.Combine(DataRoot, creature.Pack, creature.Slug + ".json"));
            if (!loaded && !onDisk) missing.Add($"creature:{creature.Pack}/{creature.Slug}");
        }

        var missingDisplay = new List<string>();
        foreach (var entry in manifest.Display.Feats)
        {
            count++;
            if (FeatLookup.Find(entry.Id) == null) missingDisplay.Add($"feat:{entry.Id}");
        }

        double elapsed = (Stopwatch.GetTimestamp() - start) * MillisecondsPerSecond / Stopwatch.Frequency;
        var report = new ContentReport
        {
            ManifestFound = true,
            Checked = count,
            MissingRequired = missing,
            MissingDisplay = missingDisplay,
            Milliseconds = elapsed,
        };
        LastReport = report;

        if (!report.Ok) reportError($"PackLoader: {report.ErrorMessage}");
        if (missingDisplay.Count > 0)
            log?.Invoke($"PackLoader: {missingDisplay.Count} display entries have no pack record: {string.Join(", ", missingDisplay)}");
        log?.Invoke($"PackLoader: checked {count} manifest entries in {elapsed:F1} ms, {missing.Count} required missing");
        return report;
    }

    private void Measure(string name, Func<int> import, Action<string>? log)
    {
        long bytesBefore = GC.GetAllocatedBytesForCurrentThread();
        long start = Stopwatch.GetTimestamp();
        int records = import();
        double elapsed = (Stopwatch.GetTimestamp() - start) * MillisecondsPerSecond / Stopwatch.Frequency;
        long allocated = GC.GetAllocatedBytesForCurrentThread() - bytesBefore;
        _stages.Add(new PackStage(name, records, elapsed, allocated));
        log?.Invoke($"PackLoader: stage {name}: {records} records, {elapsed:F1} ms, {allocated / BytesPerMegabyte:F1} MB allocated");
    }

    /// <summary>Find an imported creature definition by display name (case-insensitive).</summary>
    public EnemyDefinition? FindCreature(string creatureName)
    {
        return _creatures.FirstOrDefault(
            c => string.Equals(c.CreatureName, creatureName, StringComparison.OrdinalIgnoreCase));
    }

    /// <summary>Load a single creature JSON directly by pack subfolder + file slug.</summary>
    public EnemyDefinition LoadCreatureFile(string packSubfolder, string slug)
    {
        var path = Path.Combine(DataRoot, packSubfolder, slug + ".json");
        return ImportCreature(path)
            ?? throw new InvalidDataException($"{packSubfolder}/{slug} is not under the ORC licence.");
    }

    /// <summary>The creature without its pack description, or null when the ORC licence does not cover it.</summary>
    private EnemyDefinition? ImportCreature(string file)
    {
        string? json = OpenContent.Creature(File.ReadAllText(file), Path.Combine(DataRoot, EquipmentFolder));
        if (json == null) return null;
        var def = CreatureImporter.ImportJson(json, file);
        def.Description = "";
        return def;
    }

    private static void DropClosedEquipment(string folder)
    {
        var closed = Directory.EnumerateFiles(folder, "*.json").AsParallel()
            .Where(file => !OpenContent.Allows(File.ReadAllText(file)))
            .Select(file => Path.GetFileNameWithoutExtension(file)!).ToHashSet();
        GameDataLoader.Equipment.RemoveAll(item => closed.Contains(item.Slug));
        var index = GameDataLoader.EquipmentBySlug;
        foreach (string slug in index.Where(entry => closed.Contains(entry.Value.Slug)).Select(entry => entry.Key).ToList()) index.Remove(slug);
        // A base item whose alias went with a closed entry takes the next open one, as the importer does.
        foreach (var item in GameDataLoader.Equipment)
            if (!string.IsNullOrEmpty(item.BaseItem) && item.Level == 0 && item.PotencyRune == 0) index.TryAdd(item.BaseItem, item);
    }
}

/// <summary>Timing and allocation of one import step.</summary>
public sealed record PackStage(string Name, int Records, double Milliseconds, long AllocatedBytes);

/// <summary>The pack folder and file slug a creature was imported from.</summary>
public sealed record CreatureOrigin(string Pack, string Slug);
