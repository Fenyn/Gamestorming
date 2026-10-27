using System;

namespace Ungilded.Freeplay;

/// <summary>Account acquisition is independent of a character's current feat or equipment slot.</summary>
public sealed record FreeplayAccess(bool Owned, string Status, string Method, string Action,
    bool CanAcquire, int? Cost = null, int? Balance = null, string Alternative = "")
{
    public int Shortfall => Math.Max(0, (Cost ?? 0) - (Balance ?? 0));
    public static string BossName(string id) => id == "iron" ? "Iron" : "Wild";

    public static FreeplayAccess Option(FreeplayOption option, FreeplayProgress progress, int cost)
    {
        bool owned = progress.Unlocked.Contains(option.Id);
        if (owned) return new(true, "Unlocked", "", "Unlocked", false);
        if (option.Boss != null)
            return new(false, "Locked", FreeplayAchievements.ForOption(option)?.Goal
                ?? $"Defeat the {BossName(option.Boss)} boss", "Boss reward", false);
        return new(false, "Locked", $"{cost} points", $"Unlock / {cost} points", progress.Points >= cost, cost, progress.Points);
    }

    public static FreeplayAccess Hero(FreeplayHero hero, FreeplayProgress progress, int cost)
    {
        if (progress.Heroes.Contains(hero.Id))
            return new(true, progress.Party.Contains(hero.Id) ? "In party" : "Available", "", "Unlocked", false);
        var achievement = FreeplayAchievements.ForHero(hero);
        var state = achievement == null ? null : FreeplayAchievements.State(achievement, progress);
        string alternative = state == null ? "" : $"{achievement!.Goal} ({state.Current} / {state.Target})";
        return new(false, "Locked", $"{cost} points", $"Unlock / {cost} points", progress.Points >= cost,
            cost, progress.Points, alternative);
    }

    public static FreeplayAccess Blueprint(bool owned) => new(owned, owned ? "Unlocked" : "Locked",
        owned ? "" : "Random treasure or boss reward", owned ? "Unlocked" : "Undiscovered", false);
}
