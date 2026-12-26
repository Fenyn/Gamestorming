using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

public enum FreeplayNodeKind { Battle, Boss, Camp, Merchant, Treasure, Retraining, Exit }
public sealed record FreeplayNode(int Id, FreeplayNodeKind Kind, int Hours, string Biome, string Boss);
public sealed class FreeplayDraft
{
    public string HeroId { get; set; } = "";
    public int Level { get; set; }
    public string Slot { get; set; } = "";
    public string[] Options { get; set; } = Array.Empty<string>();
}

public sealed class FreeplayRun
{
    public int Seed { get; set; }
    public int Step { get; set; }
    public int Hours { get; set; }
    public int PreparationMinutes { get; set; }
    /// <summary>Run time in minutes at the last daily preparations. Preparation stays open until time passes.</summary>
    public long PreparedAtMinute { get; set; }
    public int ExplorationSeconds { get; set; }
    public Dictionary<string, PF2e.Data.ExplorationActivity> Exploration { get; set; } = new();
    public int Level { get; set; } = 1;
    public int StartingLevel { get; set; } = 1;
    public int Experience { get; set; }
    public int Gold { get; set; }
    public int Potions { get; set; }
    public int Wins { get; set; }
    public int Bosses { get; set; }
    public int BankedPoints { get; set; }
    public int BankedExperience { get; set; }
    public List<FreeplayBuild> Party { get; set; } = new();
    public Dictionary<string, FreeplayResources> Resources { get; set; } = new();
    /// <summary>The mount each hero owns, by hero id.</summary>
    public Dictionary<string, FreeplayMount> Mounts { get; set; } = new();
    public List<FreeplayNode> Frontier { get; set; } = new();
    public List<FreeplayNode> History { get; set; } = new();
    public FreeplayNode? Current { get; set; }
    public bool CurrentResolved { get; set; }
    public bool Defeated { get; set; }
    public bool? PendingOutcome { get; set; }
    public List<FreeplayDraft> Drafts { get; set; } = new();
    public int Day => Hours / 24 + 1;
    /// <summary>The dungeon of the run, or null for a run on the old route.</summary>
    public DungeonRun? Dungeon { get; set; }

    /// <summary>Rest points (<see cref="DungeonRun.RestPoints"/>) that raise the danger of a dungeon by one.</summary>
    private const int RestsPerThreat = 4;

    public int Threat => StartingLevel + (Dungeon is { } dungeon ? dungeon.Floor + dungeon.RestPoints / RestsPerThreat : Day - 1);

    public static FreeplayRun Start(FreeplayProgress progress, int seed)
    {
        if (progress.Party.Count != 4 || progress.Party.Distinct().Count() != 4
            || progress.Party.Any(id => !progress.Heroes.Contains(id)))
            throw new InvalidOperationException("Choose four different unlocked characters.");
        var run = new FreeplayRun { Seed = seed, Level = progress.StartingLevel, StartingLevel = progress.StartingLevel,
            Party = progress.Party.Select(id => progress.BuildFor(id).Copy()).ToList() };
        run.GenerateFrontier(); return run;
    }

    /// <summary>A run through a generated dungeon.</summary>
    public static FreeplayRun StartDungeon(FreeplayProgress progress, int seed, int floors, int rooms)
    {
        var run = Start(progress, seed);
        run.Frontier.Clear();
        run.Dungeon = DungeonRun.New(seed, floors, rooms, run.Party.Count);
        return run;
    }

    public void GenerateFrontier()
    {
        if (Dungeon != null) return;
        var rng = new Random(Mix(Seed, Step, 7));
        var choices = new[] { FreeplayNodeKind.Battle, FreeplayNodeKind.Battle, FreeplayNodeKind.Boss,
            FreeplayNodeKind.Camp, FreeplayNodeKind.Merchant, FreeplayNodeKind.Treasure, FreeplayNodeKind.Retraining };
        Frontier.Clear();
        for (int i = 0; i < 3; i++)
        {
            var kind = i == 0 ? FreeplayNodeKind.Battle : choices[rng.Next(choices.Length)];
            if (i == 2 && Step % 4 == 3) kind = FreeplayNodeKind.Exit;
            if (i == 1 && Step % 5 == 2) kind = FreeplayNodeKind.Boss;
            Frontier.Add(new(Step * 3 + i, kind, rng.Next(3, 7), RoomChoice.Themes[rng.Next(RoomChoice.Themes.Length)], rng.Next(2) == 0 ? "iron" : "wild"));
        }
    }

    public bool Travel(int id)
        => Travel(id, 1);
    public bool Travel(int id, int timeMultiplier)
    {
        if (timeMultiplier < 1) throw new ArgumentOutOfRangeException(nameof(timeMultiplier));
        if (Current != null || Drafts.Count > 0 || Defeated) return false;
        var node = Frontier.FirstOrDefault(n => n.Id == id);
        if (node == null) return false;
        Current = node; Hours += node.Hours * timeMultiplier; CurrentResolved = false;
        return true;
    }
    public bool Continue()
    {
        if (Current == null || !CurrentResolved || Drafts.Count > 0 || Defeated) return false;
        History.Add(Current);
        // Retain a bounded trail while the world keeps expanding.
        if (History.Count > 12) History.RemoveAt(0);
        Current = null; Step++; GenerateFrontier(); return true;
    }
    /// <summary>Stable id of <paramref name="node"/>'s board in this run, for spell zones that stay on a map.</summary>
    public string MapKey(FreeplayNode node) => $"freeplay/{Seed}/{node.Id}";
    public static int Mix(int seed, int a, int b) => unchecked(seed * 397 ^ a * 7919 ^ b * 104729) & int.MaxValue;
}
