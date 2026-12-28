using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public sealed record FreeplayRequirement(string Label, bool Met);

/// <summary>The same prerequisite facts drive eligibility and inspection.</summary>
public static class FreeplayOptionRequirements
{
    private sealed record Requirement(string Label, Func<PF2eCharacter, HashSet<string>, bool> IsMet);

    public static IReadOnlyList<FreeplayRequirement> Check(FreeplayOption option, PF2eCharacter hero,
        HashSet<string> chosen)
    {
        var feature = FreeplayFaithSelections.Feature(option, hero);
        feature.LevelRequirement = option.Level;
        var errors = feature.GetPrerequisiteErrors(hero).ToHashSet();
        var facts = NativeFacts(option, feature).ToArray();
        var requirements = facts
            .Select(f => new FreeplayRequirement(f.Label, !errors.Contains(f.Error)))
            .Concat(errors.Where(error => !facts.Any(fact => fact.Error == error)).Select(error =>
                new FreeplayRequirement(error.StartsWith("Requires ") ? error[9..] : error, false)))
            .Concat(CustomFacts(option).Select(f => new FreeplayRequirement(f.Label, f.IsMet(hero, chosen))));
        return requirements.GroupBy(r => r.Label)
            .Select(g => new FreeplayRequirement(g.Key, g.All(r => r.Met))).ToArray();
    }

    public static IReadOnlyList<string> Describe(FreeplayOption option)
    {
        var feature = option.Factory();
        return NativeFacts(option, feature).Select(f => f.Label)
            .Concat(CustomFacts(option).Select(f => f.Label)).Distinct().ToArray();
    }

    private static IEnumerable<(string Label, string Error)> NativeFacts(FreeplayOption option, CharacterFeature feature)
    {
        yield return ($"Level {option.Level}", $"Requires level {option.Level}");
        foreach (string label in feature.AdditionalPrerequisiteLabels) yield return (label, "Requires " + label);
        if (feature.MinimumSneakAttackDice > 0)
            yield return ($"Sneak Attack {feature.MinimumSneakAttackDice}d6", $"Requires Sneak Attack {feature.MinimumSneakAttackDice}d6");
        foreach (var skill in feature.SkillPrerequisites)
            yield return ($"{skill.MinimumProficiency} {skill.Skill}", $"Requires {skill.MinimumProficiency} in {skill.Skill}");
        foreach (var feat in feature.FeatPrerequisites)
            yield return (feat.DisplayName, $"Requires {feat.DisplayName}");
        foreach (var save in feature.SavePrerequisites)
            yield return ($"{save.Minimum} {save.Save} saves", $"Requires {save.Minimum} in {save.Save} saves");
        foreach (var armor in feature.ArmorPrerequisites)
            yield return ($"{armor.Minimum} {armor.Armor} armor", $"Requires {armor.Minimum} in {armor.Armor} armor");
    }

    private static IEnumerable<Requirement> CustomFacts(FreeplayOption option)
    {
        if (option.Requires is { } required)
            yield return new(OptionName(required), (_, chosen) => chosen.Contains(required));
        if (option.Id == "intimidating-prowess")
            yield return new("Strength 16", (hero, _) => hero.Stats.Strength >= 16);
        if (option.Slot == FreeplayOptions.Skill && Presets.SkillFeats.All.FirstOrDefault(row => row.Id == option.Id) is { } feat)
            yield return new("Trained " + string.Join(" or ", feat.Skills), (hero, _) => feat.Skills.Any(skill => hero.Skills.GetProficiency(skill) >= ProficiencyLevel.Trained));
        if (option.Id.StartsWith("mercy-")) yield return Devotion("lay-on-hands");
        if (option.Id == Rules.ChampionFeats.Security) yield return Devotion("shields-of-the-spirit");
        if (option.Id == "cat-fall")
            yield return Trained(Skill.Acrobatics);
        if (option.Id == "powerful-leap")
            yield return new("Expert Athletics", (hero, _) => hero.Skills.GetProficiency(Skill.Athletics) >= ProficiencyLevel.Expert);
        if (option.Id.StartsWith("widen-spell-") || option.Id.StartsWith("quickened-casting-")
            || option.Id == "spell-penetration")
            yield return new("Spellcasting", (hero, _) => hero.Spellcasting != null);
        if (option.Id == "advanced-school-spell")
            yield return new("Wizard school", (hero, _) => hero.Features.ActiveFeatures.Any(f => f is WizardSchoolFeature));
        if (option.Id == "quick-shield-block")
            yield return ShieldBlock();
        // These two options return before the dedication restriction in the original gate.
        if (option.Id is "battle-medicine" or "medic-dedication")
        {
            yield return Trained(Skill.Medicine);
            yield break;
        }
        if (option.Id is "bastion-dedication" or "shield-warden-fighter" or "aggressive-block-fighter")
            yield return ShieldBlock();
        if (option.Id == "furious-focus-fighter")
            yield return new(OptionName("vicious-swing-fighter"), (_, chosen) => chosen.Contains("vicious-swing-fighter"));
        if (option.Id == "triple-shot-fighter")
            yield return new(OptionName("double-shot-fighter"), (_, chosen) => chosen.Contains("double-shot-fighter"));
        if (option.Id.StartsWith("advanced-weapon-training-"))
            yield return new("One Advanced Weapon Training group", (_, chosen) => !chosen.Any(id => id.StartsWith("advanced-weapon-training-") && id != option.Id));
        if (option.Id is "archer-dedication" or "marshal-dedication")
            yield return new("Trained martial weapons", (hero, _) =>
                hero.Stats.CharacterClass.MartialWeaponProficiency >= ProficiencyLevel.Trained);
        if (option.Id == "marshal-dedication")
            yield return new("Trained Diplomacy or Intimidation", (hero, _) =>
                hero.Skills.GetProficiency(Skill.Diplomacy) >= ProficiencyLevel.Trained
                || hero.Skills.GetProficiency(Skill.Intimidation) >= ProficiencyLevel.Trained);
        if (option.Id == "inspiring-marshal-stance")
            yield return Trained(Skill.Diplomacy);
        if (option.Id.EndsWith("-dedication"))
            yield return new("No other dedication", (_, chosen) => !chosen.Any(id => id.EndsWith("-dedication")));
    }

    private static Requirement Trained(Skill skill) => new($"Trained {skill}",
        (hero, _) => hero.Skills.GetProficiency(skill) >= ProficiencyLevel.Trained);
    private static Requirement Devotion(string id) => new(OptionName(id), (hero, _) => Presets.RosterFeats.Has(hero, id));
    private static Requirement ShieldBlock() => new("Shield Block",
        (hero, _) => hero.Features.ActiveFeatures.Any(f => f is ShieldBlockFeature));
    private static string OptionName(string id) => FreeplayOptions.Find(id).Name;
}
