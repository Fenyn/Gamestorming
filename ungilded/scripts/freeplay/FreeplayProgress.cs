using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Ungilded.Freeplay;

public sealed class FreeplayProgress
{
    public const int CurrentVersion = 2;
    public const int PartySize = 4;
    public int Version { get; set; } = CurrentVersion;
    public int Experience { get; set; }
    public int StartingLevel { get; set; } = 1;
    public int Victories { get; set; }
    /// <summary>Options this save keeps open for every hero. <see cref="OpenFor"/> adds what else is open.</summary>
    public HashSet<string> Unlocked { get; set; } = new(FreeplayUnlocks.Starters);
    /// <summary>Story events that have happened, by <see cref="FreeplayStory"/> id.</summary>
    public HashSet<string> Stories { get; set; } = new();
    public HashSet<string> Heroes { get; set; } = FreeplayRoster.All.Where(h => h.Starter).Select(h => h.Id).ToHashSet();
    public HashSet<string> Blueprints { get; set; } = new();
    public HashSet<string> ArmorBlueprints { get; set; } = new() { "leather-armor", "hide-armor", "splint-mail" };
    public HashSet<string> Achievements { get; set; } = new();
    public List<string> Party { get; set; } = new() { "player", "elara", "fenwick", "tharr" };
    public Dictionary<string, FreeplayBuild> Builds { get; set; } = new();
    /// <summary>What each hero has confirmed, by hero id.</summary>
    public Dictionary<string, FreeplayCommitment> Commitments { get; set; } = new();
    /// <summary>Lets <see cref="Respec"/> and retraining change confirmed choices.</summary>
    public bool RespecAllowed { get; set; }
    /// <summary>Freeplay's own monster manual, by species slug. Story mode keeps a separate journal.</summary>
    public Dictionary<string, Knowledge.JournalEntryData> Bestiary { get; set; } = new();
    public FreeplayRun? Run { get; set; }
    /// <summary>Heroes with a level each. Null in Freeplay, where the roster shares <see cref="StartingLevel"/>.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] public HomeRoster? Home { get; set; }
    /// <summary>The hero the player made. Null in Freeplay, and in a homestead until its trip under way ends.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] public OwnHero? Own { get; set; }

    /// <summary>Every build the save keeps outside a run.</summary>
    [JsonIgnore] public IEnumerable<FreeplayBuild> KeptBuilds => Builds.Values.Concat(Commitments.Values.Select(c => c.Build)).Concat(Own?.Builds.Values.AsEnumerable() ?? []);

    public int LevelOf(string heroId) => Home?.Peek(heroId).Level ?? StartingLevel;

    /// <summary>The highest level a hero has.</summary>
    [JsonIgnore] public int TopLevel => Home == null ? StartingLevel : Heroes.Max(LevelOf);

    /// <summary>The level the monsters and the shops go by: the party's average, a half rounded down.</summary>
    [JsonIgnore] public int PartyLevel => Home == null ? StartingLevel : Math.Max(1, (int)Math.Ceiling(Party.Average(LevelOf) - 0.5));

    public FreeplayBuild BuildFor(string id)
    {
        if (!Builds.TryGetValue(id, out var build))
            Builds[id] = build = new() { HeroId = id, Weapon = FreeplayRoster.Find(id).Weapon };
        return build;
    }
    public FreeplayBuild PreviewBuild(string id) => Builds.TryGetValue(id, out var build)
        ? build.Copy() : new() { HeroId = id, Weapon = FreeplayRoster.Find(id).Weapon };
    /// <summary>Change a hero's build between runs. False when it changes a confirmed choice or uses a locked option.</summary>
    public bool SetBuild(FreeplayBuild build)
    {
        if (Run != null || !Heroes.Contains(build.HeroId) || !FreeplayLock.Allows(Commitments.GetValueOrDefault(build.HeroId), build)
            || !FreeplayUnlocks.Used(build).All(key => FreeplayUnlocks.IsOpen(key, build.HeroId, this))) return false;
        if (Home != null && !Home.Change(build.HeroId, GearOwnership.Worn(PreviewBuild(build.HeroId)).ToArray(), build)) return false;
        Builds[build.HeroId] = build;
        return true;
    }

    /// <summary>Put a hero in a place of the party. False when the hero is locked or already in it.</summary>
    public bool SetPartyMember(int slot, string heroId)
    {
        if (Run != null || slot < 0 || slot > Party.Count || slot >= PartySize || !Heroes.Contains(heroId) || Party.Contains(heroId)) return false;
        if (slot == Party.Count) Party.Add(heroId); else Party[slot] = heroId;
        return true;
    }

    /// <summary>Confirm a hero's choices up to a level. They cannot change after this. The player's own hero confirms nothing.</summary>
    /// <param name="heroLevel">The level the hero has reached.</param>
    public bool Commit(string heroId, int level, int heroLevel)
    {
        if (Run != null || !Heroes.Contains(heroId)) return false;
        if (heroId == OwnHero.Id) return true;
        var build = BuildFor(heroId);
        var hero = Presets.PresetCharacters.BuildFreeplay(build, heroLevel);
        Commitments[heroId] = FreeplayLock.Take(Commitments.GetValueOrDefault(heroId), build, hero, Math.Min(level, heroLevel));
        return true;
    }

    public bool IsCommitted(string heroId, FreeplaySlot slot) => Commitments.GetValueOrDefault(heroId)?.Build.Picks
        .Any(pick => pick.Level == slot.Level && pick.Slot == slot.Kind) == true;

    /// <summary>Open a hero's confirmed choices again. Does nothing until <see cref="RespecAllowed"/>.</summary>
    public bool Respec(string heroId) => RespecAllowed && Run == null && Commitments.Remove(heroId);

    /// <summary>Put confirmed choices back in every build that differs from them.</summary>
    public void EnforceCommitments()
    {
        foreach (var (heroId, commitment) in Commitments) FreeplayLock.Restore(commitment.Build, BuildFor(heroId));
    }

    /// <summary>Record a story event and open what it gives.</summary>
    /// <param name="join">The level of a hero it brings, in a save where each has their own.</param>
    public bool UnlockStory(string id, JoinLevel join = JoinLevel.Average)
    {
        if (FreeplayUnlocks.Stories.FirstOrDefault(story => story.Id == id) is not { } story) return false;
        Stories.Add(id); Unlocked.UnionWith(story.Options);
        var there = Heroes.ToArray();
        foreach (string hero in story.Heroes) if (Heroes.Add(hero)) Home?.Seat(hero, there, join);
        return true;
    }

    /// <summary>The options a hero can choose from now.</summary>
    public HashSet<string> OpenFor(string heroId) => FreeplayUnlocks.Known.Where(key => FreeplayUnlocks.IsOpen(key, heroId, this)).ToHashSet();

    public void Bank(int xp, int levelThreshold, int maxLevel)
    {
        Experience += xp;
        while (StartingLevel < maxLevel && Experience >= levelThreshold * StartingLevel)
        { Experience -= levelThreshold * StartingLevel; StartingLevel++; }
    }
}

/// <summary>Atomic replacement keeps the previous valid save if a write is interrupted.</summary>
public sealed class FreeplaySave
{
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, IncludeFields = true };
    private readonly string _path;
    private bool _checked;
    public FreeplaySave(string path) => _path = path;
    /// <param name="log">Takes a line for each repair.</param>
    public FreeplayProgress Load(Action<string>? log = null)
    {
        if (!File.Exists(_path)) return new();
        var result = JsonSerializer.Deserialize<FreeplayProgress>(File.ReadAllText(_path), Json)
            ?? throw new InvalidDataException("Freeplay save is empty.");
        if (result.Version is < 1 or > FreeplayProgress.CurrentVersion) throw new InvalidDataException($"Unsupported freeplay save version: {result.Version}");
        Mend(result, log);
        return result;
    }

    /// <summary>Bring what was read up to what the game has now.</summary>
    /// <param name="log">Takes a line for each repair.</param>
    public static void Mend(FreeplayProgress result, Action<string>? log = null)
    {
        FreeplaySaveRepair.SeatOwn(result);
        result.Unlocked.UnionWith(FreeplayUnlocks.Starters);
        FreeplaySaveRepair.Repair(result, log);
        FreeplayPickRepair.Repair(result);
        FreeplayAchievements.Reconcile(result);
        if (result.Version < FreeplayProgress.CurrentVersion) Upgrade(result);
        result.EnforceCommitments();
        // What a hero has chosen stays open when the game later locks it.
        foreach (var build in result.Builds.Values.Concat(result.Own?.Builds.Values.AsEnumerable() ?? []).Where(build => FreeplayRoster.Has(build.HeroId)))
            result.Unlocked.UnionWith(FreeplayUnlocks.Used(build));
    }
    /// <summary>A save from before specialties were locked: whatever its builds use stays open, and no choice is confirmed.</summary>
    private static void Upgrade(FreeplayProgress progress)
    {
        foreach (var build in progress.Builds.Values.Concat(progress.Run?.Party ?? new()))
            if (FreeplayRoster.Has(build.HeroId)) progress.Unlocked.UnionWith(FreeplayUnlocks.Used(build).SelectMany(FreeplayUnlocks.Bundle));
        progress.Version = FreeplayProgress.CurrentVersion;
    }

    /// <summary>The path an older save is copied to before the first write in the new form.</summary>
    public string BackupPath => _path + ".v1-backup";

    private void BackUpOlder()
    {
        if (!File.Exists(_path) || File.Exists(BackupPath)) return;
        using var saved = JsonDocument.Parse(File.ReadAllText(_path));
        if (saved.RootElement.TryGetProperty(nameof(FreeplayProgress.Version), out var version) && version.GetInt32() == FreeplayProgress.CurrentVersion) return;
        File.Copy(_path, BackupPath);
    }

    public void Write(FreeplayProgress progress)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
        if (!_checked) BackUpOlder();
        _checked = true;
        string temp = _path + ".tmp";
        File.WriteAllText(temp, JsonSerializer.Serialize(progress, Json));
        File.Move(temp, _path, overwrite: true);
    }
}
