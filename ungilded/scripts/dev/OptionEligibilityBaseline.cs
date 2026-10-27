using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Rules;

namespace Ungilded.Dev;

// Frozen from FreeplayOptions before the option-state refactor. This oracle must stay independent.
internal static class OptionEligibilityBaseline
{
    private static IReadOnlyList<FreeplayOption> All => FreeplayOptions.All;
    public static List<FreeplayOption> Eligible(FreeplayBuild build, FreeplaySlot slot, PF2eCharacter hero,
        IReadOnlySet<string>? unlocked = null)
    {
        var chosen = build.Picks.Where(p => p.Level <= slot.Level).Select(p => p.Option).ToHashSet();
        return All.Where(o => o.Slot == slot.Kind && o.Level <= slot.Level && !chosen.Contains(o.Id)
            && (o.Heroes.Length == 0 || o.Heroes.Contains(build.HeroId))
            && (unlocked == null || unlocked.Contains(o.Id))
            && (o.Requires == null || chosen.Contains(o.Requires))
            && Prerequisites(o, hero, chosen)).ToList();
    }

    private static bool Prerequisites(FreeplayOption o, PF2eCharacter hero, HashSet<string> chosen)
    {
        var feature = o.Factory(); feature.LevelRequirement = o.Level;
        if (!feature.MeetsPrerequisites(hero)) return false;
        if (o.Id == "intimidating-prowess" && hero.Stats.Strength < 16) return false;
        if (o.Id == "cat-fall" && hero.Skills.GetProficiency(PF2e.Data.Skill.Acrobatics) < ProficiencyLevel.Trained) return false;
        if ((o.Id.StartsWith("widen-spell-") || o.Id.StartsWith("quickened-casting-")) && hero.Spellcasting == null) return false;
        if (o.Id == "spell-penetration" && hero.Spellcasting == null) return false;
        if (o.Id == "advanced-school-spell" && !hero.Features.ActiveFeatures.Any(f => f is WizardSchoolFeature)) return false;
        if (o.Id == "quick-shield-block" && !hero.Features.ActiveFeatures.Any(f => f is ShieldBlockFeature)) return false;
        if (o.Id is "battle-medicine" or "medic-dedication")
            return hero.Skills.GetProficiency(PF2e.Data.Skill.Medicine) >= ProficiencyLevel.Trained;
        if (o.Id == "bastion-dedication" && !hero.Features.ActiveFeatures.Any(f => f is ShieldBlockFeature)) return false;
        if (o.Id == "shield-warden-fighter" && !hero.Features.ActiveFeatures.Any(f => f is ShieldBlockFeature)) return false;
        if (o.Id == "aggressive-block-fighter" && !hero.Features.ActiveFeatures.Any(f => f is ShieldBlockFeature)) return false;
        if (o.Id == "furious-focus-fighter" && !chosen.Contains("vicious-swing-fighter")) return false;
        if (o.Id == "triple-shot-fighter" && !chosen.Contains("double-shot-fighter")) return false;
        if (o.Id.StartsWith("advanced-weapon-training-") && chosen.Any(id => id.StartsWith("advanced-weapon-training-") && id != o.Id)) return false;
        if (o.Id == "archer-dedication" && hero.Stats.CharacterClass.MartialWeaponProficiency < ProficiencyLevel.Trained) return false;
        if (o.Id == "marshal-dedication" && (hero.Stats.CharacterClass.MartialWeaponProficiency < ProficiencyLevel.Trained
            || (hero.Skills.GetProficiency(PF2e.Data.Skill.Diplomacy) < ProficiencyLevel.Trained
                && hero.Skills.GetProficiency(PF2e.Data.Skill.Intimidation) < ProficiencyLevel.Trained))) return false;
        if (o.Id == "inspiring-marshal-stance" && hero.Skills.GetProficiency(PF2e.Data.Skill.Diplomacy) < ProficiencyLevel.Trained) return false;
        // A dedication cannot be replaced by another until two additional archetype feats are owned.
        if (o.Id.EndsWith("-dedication") && chosen.Any(id => id.EndsWith("-dedication"))) return false;
        return true;
    }

}
