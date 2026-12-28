using System.Collections.Generic;
using System.Linq;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using static PF2e.Companions.FamiliarAbilityCatalog;

namespace Ungilded.Rules;

/// <summary>The witch's familiar: one more ability at levels 1, 6, 12 and 18, and a dead familiar returns at daily preparations.</summary>
public sealed class PatronFamiliar : FamiliarFeature
{
    private const int LevelsPerAbility = 6;

    public PatronFamiliar()
    {
        FeatureId = "witch-familiar"; DisplayName = "Familiar of Freezing Rime"; Category = FeatureCategory.ClassFeature;
        Description = "Your patron sends you a familiar. When you Cast or Sustain a hex, ice can form around it: "
            + "the squares within 5 feet are difficult terrain until your next turn starts.";
    }

    internal static int ExtraAbilities(int level) => 1 + level / LevelsPerAbility;

    public override void OnGranted(ICharacter character, RuleEventBus bus)
    {
        base.OnGranted(character, bus);
        FamiliarBond.For(character).ReturnsAtDailyPreparations = true;
    }
}

/// <summary>The Leaf Order druid's familiar: a plant instead of an animal, at no cost in abilities.</summary>
public sealed class LeshyFamiliar : FamiliarFeature
{
    public LeshyFamiliar()
    {
        FeatureId = "leshy-familiar"; DisplayName = "Leshy Familiar"; Category = FeatureCategory.ClassFeature;
        Description = "You have a leshy familiar, a Tiny plant. Choose two familiar or master abilities each day.";
    }

    public override void OnGranted(ICharacter character, RuleEventBus bus)
    {
        base.OnGranted(character, bus);
        var bond = FamiliarBond.For(character);
        bond.Name = "Leshy"; bond.BonusAbilities = 1;
        bond.SetInnateAbilities([Plant]);
    }
}

/// <summary>The daily abilities of a hero's familiar: what the player can pick, and what it has when the player picked nothing.</summary>
internal static class HeroFamiliars
{
    private static readonly string[] Defaults = [RestorativeFamiliar, Tough, FamiliarFocus, Lifelink, Darkvision, Climber];

    /// <summary>Abilities with rules for a fight that no fight here ever reads.</summary>
    private static readonly HashSet<string> Unused = [AbsorbFamiliar, FocusedRejuvenation, ManualDexterity, PartnerInCrime];

    /// <summary>Every ability the player can pick, once for each choice inside it.</summary>
    internal static readonly IReadOnlyList<FamiliarAbilityPick> Choices = All.Where(a => a.HasCombatEffect && !Unused.Contains(a.Id))
        .SelectMany(a => Inside(a).Select(option => new FamiliarAbilityPick(a.Id, option))).ToList();

    private static IEnumerable<string> Inside(FamiliarAbilityDefinition ability) => ability.Option switch
    {
        FamiliarAbilityOption.Save => ["fortitude", "reflex", "will"],
        FamiliarAbilityOption.TwoResistances => ResistanceTypes.SelectMany((a, i) => ResistanceTypes.Skip(i + 1).Select(b => $"{a},{b}")),
        FamiliarAbilityOption.Speed => SpeedModes,
        FamiliarAbilityOption.Element => Elements,
        _ => [null!],
    };

    /// <summary>The saved picks that are legal now, then defaults up to the number the familiar has.</summary>
    internal static List<FamiliarAbilityPick> Picks(FamiliarBond bond, IEnumerable<string> saved)
    {
        var picks = bond.InnateAbilities.Select(id => new FamiliarAbilityPick(id)).ToList();
        foreach (var pick in saved.Select(CompanionSnapshot.Decode).Concat(Defaults.Select(id => new FamiliarAbilityPick(id))))
            if (picks.Count < bond.Capacity && bond.ValidateAbilities(picks.Append(pick)) == null) picks.Add(pick);
        return picks;
    }

    /// <summary>Daily preparations. Does nothing for a hero with no familiar.</summary>
    internal static void Prepare(ICharacter master, IEnumerable<string> saved, bool heal = false)
    {
        if (FamiliarBond.For(master) is not { } bond) return;
        FollowLevel(master, bond);
        bond.PrepareAbilities(Picks(bond, saved));
        if (heal && !bond.IsDead) bond.Creature.Health.RestoreToFull();
    }

    /// <summary>Keep the number of abilities with the witch's level, and give a familiar with none its defaults.</summary>
    internal static void Upkeep(ICharacter master)
    {
        if (FamiliarBond.For(master) is not { } bond) return;
        FollowLevel(master, bond);
        if (bond.Abilities.Count == 0) Prepare(master, [], heal: true);
    }

    private static void FollowLevel(ICharacter master, FamiliarBond bond)
    {
        if (master.Features?.HasFeature<PatronFamiliar>() == true) bond.BonusAbilities = PatronFamiliar.ExtraAbilities(master.StatProvider.Level);
    }

    /// <summary>Put a saved familiar's wounds, or its death, back on the familiar a rebuilt hero has.</summary>
    internal static void RestoreHealth(ICharacter master, CompanionSnapshot? saved)
    {
        if (saved == null || FamiliarSnapshots.Capture(FamiliarBond.For(master)) is not { } now) return;
        (now.IsDead, now.CurrentHP) = (saved.IsDead, saved.CurrentHP);
        FamiliarSnapshots.Restore(master, now);
    }
}
