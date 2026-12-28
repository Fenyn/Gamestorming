using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Actions;
using PF2e.Actions.SkillActions;

namespace Ungilded.Rules;

/// <summary>A swashbuckler's panache: how it starts and ends, and the Speed it gives.</summary>
internal static class Panache
{
    /// <param name="temporary">It fades at the end of the swashbuckler's next turn. It never shortens panache that stays.</param>
    /// <param name="turns">For temporary panache: 0 ends it with the current turn.</param>
    internal static void Set(ICharacter c, bool active, bool temporary = false, int turns = 1)
    {
        var state = WayfarerFeature.State(c);
        if (active && temporary && state.Panache && state.PanacheExpires == 0) return;
        state.Panache = active;
        state.PanacheExpires = active && temporary ? state.Turns + turns : 0;
        c.Modifiers.RemoveModifier(state.PanacheModifier);
        if (WayfarerFeature.Find(c)?.Class != "Swashbuckler" || Speed(c.StatProvider.Level, active) is not (> 0 and var feet)) return;
        c.Modifiers.AddModifier(new ConditionModifier { Source = active ? "Panache" : "Vivacious Speed", SourceInstanceId = state.PanacheModifier,
            TargetStat = StatType.Speed, Type = ModifierType.Status, Value = feet });
    }

    /// <summary>Panache gives +5 feet. From level 3 the bonus grows, and half of it stays without panache, rounded down to 5 feet.</summary>
    internal static int Speed(int level, bool active)
    {
        int full = level >= 7 ? 15 : level >= 3 ? 10 : 5;
        return active ? full : level >= 3 ? full / 2 / 5 * 5 : 0;
    }

    internal static void TurnEnded(ICharacter c)
    {
        var state = WayfarerFeature.State(c);
        if (state.Panache && state.PanacheExpires > 0 && state.Turns >= state.PanacheExpires) Set(c, false);
    }

    /// <summary>Bravado: a success gives panache, an ordinary failure gives it until the end of the next turn.</summary>
    internal sealed class Bravado(ICharacter owner) : IRuleEventHandler<DegreeAdjustmentContext>
    {
        public void HandleEvent(DegreeAdjustmentContext roll)
        {
            if (roll.Actor != owner || !Shows(roll)) return;
            if (roll.AdjustedDegree >= DegreeOfSuccess.Success) Set(owner, true);
            else if (roll.AdjustedDegree == DegreeOfSuccess.Failure) Set(owner, true, temporary: true);
        }

        private bool Shows(DegreeAdjustmentContext roll) => roll.CheckType switch
        {
            DegreeCheckType.SkillCheck => roll.SourceAction is DemoralizeAction || ActionIdentity.Is(roll.SourceAction, ActionIds.TumbleThrough)
                || WayfarerFeature.State(owner).Riposting,
            DegreeCheckType.AttackRoll => WayfarerFeature.State(owner).Riposting,
            _ => false,
        };
    }
}
