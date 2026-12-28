using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;

namespace Ungilded.Rules;

/// <summary>Class bonuses that follow the hero's level and gear. Set them again when a hero is built, restored or enters a fight.</summary>
internal static class ClassUpkeep
{
    internal static void Refresh(ICharacter c)
    {
        var state = WayfarerFeature.State(c);
        c.Modifiers?.RemoveModifier(state.SpeedModifier);
        int level = c.StatProvider?.Level ?? 0;
        bool monk = WayfarerFeature.Find(c)?.Class == "Monk" && level >= 3 && c.Equipment?.WornArmorDef == null;
        var (source, feet) = monk ? ("Incredible Movement", 10 + 5 * ((level - 3) / 4))
            : ChampionBlessings.IsSwift(c) ? ("Blessed Swiftness", 5) : ("", 0);
        if (feet > 0)
            c.Modifiers?.AddModifier(new ConditionModifier { Source = source, SourceInstanceId = state.SpeedModifier, TargetStat = StatType.Speed,
                Type = ModifierType.Status, Value = feet });
        ChampionBlessings.ReinforceShield(c);
        HeroFamiliars.Upkeep(c);
    }
}

/// <summary>Clarity of Focus: the psychic's third Focus Point.</summary>
public sealed class ClarityOfFocus : CharacterFeature
{
    private const int MaxPool = 3;
    private bool _added;

    public ClarityOfFocus()
    {
        FeatureId = "clarity-of-focus"; DisplayName = "Clarity of Focus"; Category = FeatureCategory.ClassFeature; LevelRequirement = 5;
        Description = "Your focus pool increases by 1 Focus Point, to a maximum of 3.";
    }

    public override void OnGranted(ICharacter c, RuleEventBus bus)
    {
        if (_added || c.Spellcasting == null || c.Spellcasting.MaxFocusPoints >= MaxPool) return;
        c.Spellcasting.IncrementMaxFocusPoints(1); _added = true;
    }

    public override void OnRevoked(ICharacter c, RuleEventBus bus)
    {
        if (_added) c.Spellcasting?.DecrementMaxFocusPoints(1);
        _added = false;
    }
}
