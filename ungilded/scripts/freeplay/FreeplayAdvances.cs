using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>Attribute boosts and skill increases of a build.</summary>
public static class FreeplayAdvances
{
    public const int BoostCount = 4;
    /// <summary>Skill ranks are 2 apart in Core.</summary>
    private const int RankStep = 2;

    public static bool HasBoosts(int level) => LevelUpSchedule.IsAbilityBoostLevel(level);

    public static bool HasSkillIncrease(PF2eCharacter hero, int level)
        => LevelUpSchedule.GetGrants(level, hero.Stats.CharacterClass).HasFlag(LevelGrant.SkillIncrease);

    public static AbilityScore[]? Boosts(FreeplayBuild build, int level)
        => build.Boosts.FirstOrDefault(b => b.Level == level)?.Abilities is { } chosen
            && chosen.Distinct().Count() == BoostCount && chosen.Length == BoostCount ? chosen : null;

    public static Skill? SkillIncrease(FreeplayBuild build, int level) => build.SkillIncreases.FirstOrDefault(s => s.Level == level)?.Skill;

    public static bool CanIncrease(PF2eCharacter hero, Skill skill, int level)
        => (int)hero.Skills.GetProficiency(skill) + RankStep <= (int)LevelUpSchedule.GetSkillProficiencyCap(level);

    /// <summary>What the player chose for a level, or null. A skill already at the level's highest rank does not count.</summary>
    public static IReadOnlyList<LevelUpChoices>? Choices(FreeplayBuild build, int level, PF2eCharacter hero)
    {
        var boosts = Boosts(build, level);
        var skill = SkillIncrease(build, level) is { } chosen && CanIncrease(hero, chosen, level) ? chosen : (Skill?)null;
        if (boosts == null && skill == null) return null;
        return [new LevelUpChoices { Level = level, AbilityBoosts = boosts?.ToList() ?? new(), SkillIncrease = skill }];
    }

    /// <summary>The hero as the choices of <paramref name="level"/> find them.</summary>
    public static PF2eCharacter Before(FreeplayBuild build, int level) => PresetCharacters.BuildFreeplay(build, Math.Max(1, level - 1));

    private static readonly AbilityScore[] CommonBoosts = [AbilityScore.Constitution, AbilityScore.Dexterity, AbilityScore.Wisdom];

    /// <summary>Classes with more use for Charisma than for Strength.</summary>
    private static readonly HashSet<string> CharismaClasses = ["Rogue", "Swashbuckler", "Champion", "Druid"];

    /// <summary>The key attribute, then Constitution, Dexterity and Wisdom. Heavy armor drops Dexterity. A free boost goes to Strength or Charisma.</summary>
    private static AbilityScore[] SuggestedBoosts(FreeplayBuild build, PF2eCharacter hero)
    {
        bool heavy = FreeplayEquipment.ArmorItem(FreeplayEquipment.ArmorId(build))?.ToArmorDefinition()?.Category == ArmorCategory.Heavy;
        AbilityScore[] spare = CharismaClasses.Contains(FreeplayRoster.Find(build.HeroId).Class)
            ? [AbilityScore.Charisma, AbilityScore.Strength] : [AbilityScore.Strength, AbilityScore.Charisma];
        return CommonBoosts.Where(score => !heavy || score != AbilityScore.Dexterity).Prepend(hero.Stats.CharacterClass.KeyAbility)
            .Concat(spare).Distinct().Take(BoostCount).ToArray();
    }

    /// <summary>Boosts that suit the hero, and the skill increase the engine makes when the player makes none.</summary>
    public static (AbilityScore[] Boosts, Skill? Skill) Suggested(FreeplayBuild build, int level)
    {
        if (level < 2) return ([], null);
        var hero = Before(build, level);
        var boosts = HasBoosts(level) ? SuggestedBoosts(build, hero) : [];
        return (boosts, LevelUpApplicator.ApplyLevelUp(hero, level - 1, level).FirstOrDefault()?.SkillIncrease);
    }

    public static FreeplayBuild With(FreeplayBuild build, int level, AbilityScore[] boosts)
    {
        var next = build.Copy(); next.Boosts.RemoveAll(b => b.Level == level);
        next.Boosts.Add(new(level, boosts)); return next;
    }

    public static FreeplayBuild With(FreeplayBuild build, int level, Skill skill)
    {
        var next = build.Copy(); next.SkillIncreases.RemoveAll(s => s.Level == level);
        next.SkillIncreases.Add(new(level, skill)); return next;
    }
}
