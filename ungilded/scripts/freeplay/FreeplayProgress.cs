using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;

namespace Ungilded.Freeplay;

public sealed class FreeplayProgress
{
    public int Version { get; set; } = 1;
    public int Points { get; set; }
    public int Experience { get; set; }
    public int StartingLevel { get; set; } = 1;
    public int Victories { get; set; }
    public HashSet<string> Unlocked { get; set; } = new(FreeplayOptions.StarterUnlocks)
        { "sudden-charge", "nimble-dodge", "battle-medicine", "toughness", "fleet", "incredible-initiative" };
    public HashSet<string> Heroes { get; set; } = FreeplayRoster.All.Where(h => h.Starter).Select(h => h.Id).ToHashSet();
    public HashSet<string> Blueprints { get; set; } = new();
    public HashSet<string> ArmorBlueprints { get; set; } = new() { "leather-armor", "hide-armor", "splint-mail" };
    public HashSet<string> Achievements { get; set; } = new();
    public List<string> Party { get; set; } = new() { "player", "elara", "fenwick", "tharr" };
    public Dictionary<string, FreeplayBuild> Builds { get; set; } = new();
    /// <summary>Freeplay's own monster manual, by species slug. Story mode keeps a separate journal.</summary>
    public Dictionary<string, Knowledge.JournalEntryData> Bestiary { get; set; } = new();
    public FreeplayRun? Run { get; set; }

    public FreeplayBuild BuildFor(string id)
    {
        if (!Builds.TryGetValue(id, out var build))
            Builds[id] = build = new() { HeroId = id, Weapon = FreeplayRoster.Find(id).Weapon };
        return build;
    }
    public FreeplayBuild PreviewBuild(string id) => Builds.TryGetValue(id, out var build)
        ? build.Copy() : new() { HeroId = id, Weapon = FreeplayRoster.Find(id).Weapon };
    public bool BuyOption(string id, int cost)
    {
        var option = FreeplayOptions.Find(id);
        if (option.Factory().Category == PF2e.RuleEvents.FeatureCategory.ClassFeature) return false;
        if (option.Boss != null || Unlocked.Contains(id) || Points < cost) return false;
        Points -= cost; Unlocked.Add(id); return true;
    }
    public bool BuyHero(string id, int cost)
    {
        if (!FreeplayRoster.All.Any(h => h.Id == id) || Heroes.Contains(id) || Points < cost) return false;
        Points -= cost; Heroes.Add(id); return true;
    }
    public void Bank(int xp, int points, int levelThreshold, int maxLevel)
    {
        Experience += xp; Points += points;
        while (StartingLevel < maxLevel && Experience >= levelThreshold * StartingLevel)
        { Experience -= levelThreshold * StartingLevel; StartingLevel++; }
    }
}

/// <summary>Atomic replacement keeps the previous valid save if a write is interrupted.</summary>
public sealed class FreeplaySave
{
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, IncludeFields = true };
    private readonly string _path;
    public FreeplaySave(string path) => _path = path;
    public FreeplayProgress Load()
    {
        if (!File.Exists(_path)) return new();
        var result = JsonSerializer.Deserialize<FreeplayProgress>(File.ReadAllText(_path), Json)
            ?? throw new InvalidDataException("Freeplay save is empty.");
        if (result.Version != 1) throw new InvalidDataException($"Unsupported freeplay save version: {result.Version}");
        result.Unlocked.UnionWith(FreeplayOptions.StarterUnlocks);
        FreeplaySaveRepair.Repair(result);
        FreeplayPickRepair.Repair(result);
        FreeplayAchievements.Reconcile(result);
        return result;
    }
    public void Write(FreeplayProgress progress)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
        string temp = _path + ".tmp";
        File.WriteAllText(temp, JsonSerializer.Serialize(progress, Json));
        File.Move(temp, _path, overwrite: true);
    }
}
