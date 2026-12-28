using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>Changes to a build that keep the rest of it legal.</summary>
public static class FreeplayBuildEdit
{
    public static FreeplayBuild WithSpecialty(FreeplayBuild build, FreeplaySpecialty option, int level)
        => Settle(FreeplaySpecialties.With(build, option), level);

    public static FreeplayBuild WithPick(FreeplayBuild build, FreeplaySlot slot, string optionId, int level)
    {
        var next = build.Copy();
        next.Picks.RemoveAll(pick => pick.Level == slot.Level && pick.Slot == slot.Kind);
        next.Picks.Add(new(slot.Level, slot.Kind, optionId));
        return Settle(next, level);
    }

    /// <summary>Picks in slot order without the ones the hero can no longer take, and gear the hero is trained with.</summary>
    public static FreeplayBuild Settle(FreeplayBuild build, int level)
    {
        var next = build.Copy(); next.Picks.Clear();
        foreach (var slot in FreeplayOptions.Slots(build.HeroId, level, build.Instinct))
        {
            if (build.Picks.FirstOrDefault(pick => pick.Level == slot.Level && pick.Slot == slot.Kind) is not { } pick) continue;
            var actor = PresetCharacters.BuildFreeplay(next, slot.Level);
            if (FreeplayOptions.Eligible(next, slot, actor).Any(option => option.Id == pick.Option)) next.Picks.Add(pick);
        }
        next.Picks.AddRange(build.Picks.Where(pick => pick.Level > level));
        SettleGear(next, PresetCharacters.BuildFreeplay(next, level));
        return next;
    }

    /// <summary>The build as it stands before a slot is filled: the picks of the slots ahead of it.</summary>
    public static FreeplayBuild Before(FreeplayBuild build, FreeplaySlot slot, int level)
    {
        var earlier = FreeplayOptions.Slots(build.HeroId, level, build.Instinct).TakeWhile(other => other != slot).ToHashSet();
        var next = build.Copy();
        next.Picks = next.Picks.Where(pick => earlier.Contains(new(pick.Level, pick.Slot))).ToList();
        return next;
    }

    private static void SettleGear(FreeplayBuild build, PF2eCharacter hero)
    {
        var armor = FreeplayEquipment.ArmorItem(FreeplayEquipment.ArmorId(build))?.ToArmorDefinition();
        if (armor != null && FreeplayEquipment.ArmorProficiency(hero, armor.Category) < ProficiencyLevel.Trained) build.Armor = "";
        var roster = FreeplayRoster.Find(build.HeroId);
        if (roster.Class == "Cleric" && !FreeplayEquipment.Proficient(hero, string.IsNullOrEmpty(build.Weapon) ? roster.Weapon : build.Weapon))
            build.Weapon = FreeplayFaith.StarterWeapon(build);
        if (build.OffHand is { Length: > 0 } offHand && !FreeplayEquipment.IsShieldSelection(offHand) && !FreeplayLights.IsLight(offHand)
            && offHand != FreeplaySymbols.SelectionId && !FreeplayEquipment.Proficient(hero, offHand)) build.OffHand = "";
    }
}
