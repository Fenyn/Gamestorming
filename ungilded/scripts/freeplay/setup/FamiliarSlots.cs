using System.Collections.Generic;
using System.Linq;
using PF2e.Companions;
using PF2e.Data;
using Ungilded.Rules;

namespace Ungilded.Freeplay.Setup;

/// <summary>The daily abilities of a hero's familiar, one row for each.</summary>
public static class FamiliarSlots
{
    public static SetupSlotGroup? Group(SetupState state)
    {
        if (FamiliarBond.For(state.Hero) is not { } bond) return null;
        var picks = bond.Abilities.ToList();
        var slots = Enumerable.Range(0, picks.Count).Where(i => !bond.InnateAbilities.Contains(picks[i].AbilityId)).Select(i => Slot(state, bond, picks, i));
        return new("Familiar", slots.ToArray());
    }

    private static OptionSlot Slot(SetupState state, FamiliarBond bond, List<FamiliarAbilityPick> picks, int at)
    {
        IEnumerable<FamiliarAbilityPick> Swapped(FamiliarAbilityPick pick) => picks.Select((old, i) => i == at ? pick : old);
        string chosen = picks[at].ToString();
        return new(state, $"familiar:{at}", "Familiar ability")
        {
            Lead = "Ability", Value = Name(picks[at]), Chosen = chosen,
            Options = () => new[] { ("Familiar", FamiliarAbilityKind.Familiar), ("Master", FamiliarAbilityKind.Master) }
                .Select(kind => new SetupSection(kind.Item1, HeroFamiliars.Choices.Where(pick => FamiliarAbilityCatalog.Get(pick.AbilityId).Kind == kind.Item2
                        && bond.ValidateAbilities(Swapped(pick)) == null)
                    .Select(pick => new SetupItem(pick.ToString(), Name(pick)) { Ticked = pick.ToString() == chosen ? true : null }).ToArray()))
                .Where(section => section.Items.Count > 0).ToArray(),
            Describe = id => new(Name(CompanionSnapshot.Decode(id)), FamiliarAbilityCatalog.Get(CompanionSnapshot.Decode(id).AbilityId).Description)
                { Action = id == chosen ? "Chosen" : "Choose", Enabled = id != chosen },
            With = id =>
            {
                var next = state.Build;
                next.Familiar = Swapped(CompanionSnapshot.Decode(id)).Where(pick => !bond.InnateAbilities.Contains(pick.AbilityId)).Select(pick => pick.ToString()).ToList();
                return next;
            },
        };
    }

    private static string Name(FamiliarAbilityPick pick)
    {
        string name = FamiliarAbilityCatalog.Get(pick.AbilityId).Name;
        return string.IsNullOrEmpty(pick.Option) ? name : $"{name} ({pick.Option.Replace(",", ", ")})";
    }
}
