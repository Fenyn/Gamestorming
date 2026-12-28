using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

public sealed record FreeplayAchievement(string Id, string Name, int Target, string Goal,
    string? Boss = null, string? HeroId = null)
{
    public IReadOnlyList<string> OptionIds => FreeplayOptions.All.Where(option => Boss != null && option.Boss == Boss)
        .Select(option => option.Id).ToArray();
    public IReadOnlyList<string> Rewards => OptionIds.Select(optionId => FreeplayOptions.Find(optionId).Name)
        .Concat(HeroId is { } heroId ? new[] { $"{FreeplayRoster.Find(heroId).Name} / {FreeplayRoster.Find(heroId).Class}" }
            : Array.Empty<string>()).ToArray();
}

public sealed record FreeplayAchievementState(FreeplayAchievement Definition, int Current, int Target, bool Earned);

/// <summary>Existing battle rewards and their durable completion state.</summary>
public static class FreeplayAchievements
{
    public static readonly IReadOnlyList<FreeplayAchievement> All = new FreeplayAchievement[]
    {
        new("boss-iron", "Iron boss", 1, "Defeat the Iron boss", Boss: "iron"),
        new("boss-wild", "Wild boss", 1, "Defeat the Wild boss", Boss: "wild"),
        new("ten-victories", "Ten victories", 10, "Win 10 battles", HeroId: "aldric"),
    };

    /// <summary>The achievements of a save. At home a won fight opens nothing: options cost points or come with the story.</summary>
    public static IReadOnlyList<FreeplayAchievement> For(FreeplayProgress progress)
        => progress.Home == null ? All : [];

    public static FreeplayAchievement? ForOption(FreeplayOption option) => option.Boss == null ? null
        : All.FirstOrDefault(achievement => achievement.Boss == option.Boss);
    public static FreeplayAchievement? ForHero(FreeplayHero hero) => All.FirstOrDefault(achievement => achievement.HeroId == hero.Id);

    public static FreeplayAchievementState State(FreeplayAchievement achievement, FreeplayProgress progress)
    {
        bool completed = progress.Achievements.Contains(achievement.Id);
        int current = completed ? achievement.Target : achievement.Boss != null ? 0
            : Math.Clamp(progress.Victories, 0, achievement.Target);
        return new(achievement, current, achievement.Target, current >= achievement.Target);
    }

    public static IReadOnlyList<FreeplayAchievement> RecordVictory(FreeplayProgress progress, string? boss)
    {
        var earned = PreviewVictory(progress, boss);
        progress.Victories++;
        if (boss != null && progress.Home == null) progress.Achievements.Add($"boss-{boss}");
        Reconcile(progress);
        return earned;
    }

    public static IReadOnlyList<FreeplayAchievement> PreviewVictory(FreeplayProgress progress, string? boss)
    {
        var after = new FreeplayProgress { Victories = progress.Victories + 1, Achievements = new(progress.Achievements) };
        if (boss != null) after.Achievements.Add($"boss-{boss}");
        return For(progress).Where(achievement => !progress.Achievements.Contains(achievement.Id) && State(achievement, after).Earned).ToArray();
    }

    /// <summary>Repairs earned rewards in older saves without repeating currency or random rewards.</summary>
    public static void Reconcile(FreeplayProgress progress)
    {
        foreach (var achievement in For(progress))
        {
            if (!State(achievement, progress).Earned) continue;
            progress.Achievements.Add(achievement.Id);
            progress.UnlockStory(achievement.Id);
        }
    }
}
