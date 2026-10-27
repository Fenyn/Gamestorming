using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using Godot;
using PF2e.Conditions;
using PF2e.Data;
using PF2e.Import;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

/// <summary>
/// Measures content loading and checks the content manifest. The autoload already ran the cold
/// load, so its per-stage lines are in the log ("PackLoader: stage ..."). This spike repeats the
/// load in the same process (warm), measures retained memory per pack, and prints two JSON lines:
/// CONTENT-LOAD (timings and memory) and CONTENT-QUERY (the records that freeplay selects by query).
/// </summary>
public partial class ContentLoadSpike : SpikeBase
{
    private const string LoadTag = "CONTENT-LOAD ";
    private const string QueryTag = "CONTENT-QUERY ";
    private const string TempManifestName = "ungilded-content-manifest-missing.json";
    private const string EquipmentFolder = "equipment";
    private const string ConditionsFolder = "conditions";
    private const double BytesPerMegabyte = 1024.0 * 1024.0;
    private const double MillisecondsPerSecond = 1000.0;

    [Export] public int WarmPasses { get; set; } = 3;

    protected override Task RunSpikeAsync(DataManager data)
    {
        ulong engineMilliseconds = Time.GetTicksMsec();
        string root = ProjectSettings.GlobalizePath(
            ProjectSettings.GetSetting(DataManager.PackPathSetting, DataManager.DefaultPackPath).AsString());
        long managedAfterColdLoad = Collected();

        var warm = new List<object>();
        PackLoader? last = null;
        for (int pass = 0; pass < WarmPasses; pass++)
        {
            var loader = new PackLoader(root);
            long before = GC.GetAllocatedBytesForCurrentThread();
            long start = Stopwatch.GetTimestamp();
            loader.LoadAll();
            double elapsed = Milliseconds(start);
            long allocated = GC.GetAllocatedBytesForCurrentThread() - before;
            warm.Add(new
            {
                pass = pass + 1,
                total_ms = elapsed,
                allocated_mb = allocated / BytesPerMegabyte,
                stages = loader.Stages.Select(s => new
                {
                    name = s.Name, records = s.Records, ms = s.Milliseconds, allocated_mb = s.AllocatedBytes / BytesPerMegabyte,
                }),
            });
            last = loader;
        }

        Check("warm load keeps the autoload counts",
            last != null && last.ConditionCount == data.ConditionCount
            && last.EquipmentCount == data.EquipmentCount && last.CreatureCount == data.CreatureCount);

        long indexStart = Stopwatch.GetTimestamp();
        FeatLookup.Index(root);
        double indexMilliseconds = Milliseconds(indexStart);

        var retained = MeasureRetained(root);
        GD.Print(LoadTag + JsonSerializer.Serialize(new
        {
            engine_ms_at_spike = engineMilliseconds,
            managed_mb_after_cold_load = managedAfterColdLoad / BytesPerMegabyte,
            working_set_mb = Process.GetCurrentProcess().WorkingSet64 / BytesPerMegabyte,
            feat_index_ms = indexMilliseconds,
            feat_index_count = FeatLookup.IndexedCount,
            warm,
            retained_mb = retained,
        }));

        CheckManifest(last!, data);
        PrintQuery(last!, data);
        return Task.CompletedTask;
    }

    private static Dictionary<string, double> MeasureRetained(string root)
    {
        var result = new Dictionary<string, double>();
        result[ConditionsFolder] = Retained(() => ConditionImporter.ImportAll(Path.Combine(root, ConditionsFolder)));
        result[EquipmentFolder] = Retained(() => EquipmentImporter.ImportAll(Path.Combine(root, EquipmentFolder)));
        foreach (string pack in new[] { "pathfinder-monster-core", "pathfinder-bestiary" })
        {
            result[pack] = Retained(() =>
            {
                var list = new List<EnemyDefinition>();
                foreach (string file in Directory.EnumerateFiles(Path.Combine(root, pack), "*.json"))
                {
                    try { var def = CreatureImporter.Import(file); if (def != null) list.Add(def); }
                    catch (Exception) { }
                }
                return list;
            });
        }
        return result;
    }

    /// <summary>Managed memory a result keeps alive, in MB, measured after full collections.</summary>
    private static double Retained(Func<object> import)
    {
        long before = Collected();
        object held = import();
        long after = Collected();
        GC.KeepAlive(held);
        return (after - before) / BytesPerMegabyte;
    }

    private static long Collected()
    {
        GC.Collect();
        GC.WaitForPendingFinalizers();
        GC.Collect();
        return GC.GetTotalMemory(true);
    }

    private static double Milliseconds(long start) =>
        (Stopwatch.GetTimestamp() - start) * MillisecondsPerSecond / Stopwatch.Frequency;

    private void CheckManifest(PackLoader loader, DataManager data)
    {
        string manifestPath = ProjectSettings.GlobalizePath(PackLoader.ManifestResourcePath);
        var errors = new List<string>();
        var report = loader.ValidateRequiredContent(manifestPath, errors.Add);
        Check($"manifest found at {manifestPath}", report.ManifestFound);
        if (!report.ManifestFound) return;
        Check($"every required manifest ID loads ({report.Checked} entries, {report.Milliseconds:F1} ms)", report.Ok && errors.Count == 0);
        if (!report.Ok) GD.Print("  " + report.ErrorMessage);

        var manifest = ContentManifest.Parse(File.ReadAllText(manifestPath));
        manifest.Required.Equipment.Add(new ManifestEntry { Id = "missing-test-sword" });
        manifest.Required.Equipment.Add(new ManifestEntry { Id = "missing-test-armor" });
        manifest.Required.Creatures.Add(new ManifestCreature { Pack = "pathfinder-bestiary", Slug = "missing-test-beast", Name = "Missing Test Beast" });
        manifest.Required.Conditions.Add(new ManifestEntry { Id = "MissingTestCondition" });
        string temp = Path.Combine(Path.GetTempPath(), TempManifestName);
        File.WriteAllText(temp, JsonSerializer.Serialize(manifest));
        try
        {
            int equipment = loader.EquipmentCount, creatures = loader.CreatureCount;
            errors.Clear();
            var broken = loader.ValidateRequiredContent(temp, errors.Add);
            Check("four missing IDs are reported in one error", errors.Count == 1 && broken.MissingRequired.Count == 4
                && new[] { "missing-test-sword", "missing-test-armor", "missing-test-beast", "MissingTestCondition" }.All(errors[0].Contains));
            Check("validation changes nothing that is loaded",
                loader.EquipmentCount == equipment && loader.CreatureCount == creatures
                && GameDataLoader.Equipment.Count == equipment);
        }
        finally { File.Delete(temp); }

        errors.Clear();
        var skipped = loader.ValidateRequiredContent(Path.Combine(Path.GetTempPath(), TempManifestName), errors.Add);
        Check("a missing manifest skips the check without an error", !skipped.ManifestFound && skipped.Ok && errors.Count == 0);
    }

    private void PrintQuery(PackLoader loader, DataManager data)
    {
        bool aligned = loader.CreatureCount == data.CreatureCount
            && loader.Creatures.Zip(data.Creatures).All(pair => pair.First.CreatureName == pair.Second.CreatureName);
        Check("warm creature list matches the autoload list in order", aligned);

        var eligible = FreeplayEncounters.EligibleCreatures(data).Select(def =>
        {
            int index = IndexOf(data.Creatures, def);
            var origin = index >= 0 && aligned ? loader.OriginOf(loader.Creatures[index]) : null;
            return new { pack = origin?.Pack ?? "", slug = origin?.Slug ?? "", name = def.CreatureName };
        }).ToArray();

        var query = new
        {
            equipment_ids = GameDataLoader.Equipment.Select(e => e.Slug ?? e.BaseItem)
                .Concat(GameDataLoader.EquipmentBySlug.Keys).Where(id => !string.IsNullOrEmpty(id)).Distinct().ToArray(),
            freeplay_weapons = FreeplayEquipment.Blueprints.Select(b => b.Weapon).Distinct().ToArray(),
            freeplay_armors = FreeplayEquipment.ArmorBlueprints.Select(b => b.Id).ToArray(),
            freeplay_creatures = eligible,
            conditions = ConditionDatabase.Instance!.Conditions.Select(c => c.Condition.ToString()).ToArray(),
            loaded = new
            {
                conditions = loader.ConditionCount,
                equipment = loader.EquipmentCount,
                creatures = loader.CreatureCount,
                feats_indexed = FeatLookup.IndexedCount,
                creatures_monster_core = loader.Creatures.Count(c => loader.OriginOf(c)?.Pack == "pathfinder-monster-core"),
                creatures_bestiary = loader.Creatures.Count(c => loader.OriginOf(c)?.Pack == "pathfinder-bestiary"),
            },
        };
        Check("every eligible freeplay creature has a pack origin", eligible.All(e => e.slug.Length > 0));
        GD.Print(QueryTag + JsonSerializer.Serialize(query));
    }

    private static int IndexOf(IReadOnlyList<EnemyDefinition> list, EnemyDefinition item)
    {
        for (int i = 0; i < list.Count; i++)
            if (ReferenceEquals(list[i], item)) return i;
        return -1;
    }
}
