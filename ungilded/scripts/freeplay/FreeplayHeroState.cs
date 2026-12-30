using System;

namespace Ungilded.Freeplay;

/// <summary>What a hero brings to the setup screens: level, XP and gear. The screens and the lock read them only
/// here. Gear is part of the build. In Freeplay all heroes share one level and one XP total; at home each has their own.</summary>
public sealed class FreeplayHeroState(FreeplayProgress progress, FreeplayRules rules)
{
    public int Level(string heroId) => progress.LevelOf(heroId);

    /// <summary>XP toward the next level.</summary>
    public int Experience(string heroId) => progress.Home?.Peek(heroId).Experience ?? progress.Experience;

    /// <summary>XP the next level takes, or null at the highest level. At home every level takes the same.</summary>
    public int? ExperienceNeeded(string heroId) => Level(heroId) >= rules.MaxLevel ? null
        : progress.Home != null ? rules.StartingLevelXp : rules.StartingLevelXp * Level(heroId);

    /// <summary>Why a hero can't go out, or null.</summary>
    public Func<string, string?> Absence { get; set; } = _ => null;

    /// <summary>Why nobody can go out, or null.</summary>
    public Func<string?> Barred { get; set; } = () => null;

    public string Weapon(string heroId) => progress.PreviewBuild(heroId).Weapon is { Length: > 0 } weapon ? weapon : FreeplayRoster.Find(heroId).Weapon;

    /// <summary>An armor id. Empty is no armor.</summary>
    public string Armor(string heroId) => FreeplayEquipment.ArmorId(progress.PreviewBuild(heroId));

    /// <summary>An off-hand selection: a weapon, a shield, a light or nothing.</summary>
    public string OffHand(string heroId) => FreeplayEquipment.OffHandId(progress.PreviewBuild(heroId));
}
