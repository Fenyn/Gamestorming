using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Dev;

public enum BrawlAbilityKind { Strike, Ability, Spell, Reaction, Passive }

/// <summary>What sets a reaction off.</summary>
public enum BrawlCue { None, HeroStrikes, OwnStrike, HeroLeaves, HeroArrives, TurnEnds, Death, FailedEscape, Trip, FailedSave }

/// <summary>One line of a creature's stat block.</summary>
public sealed record BrawlAbility(BrawlAbilityKind Kind, string Id, string Name, BaseAction? Action = null, BrawlCue Cue = BrawlCue.None);

/// <summary>Reads a creature's Strikes, abilities, spells, reactions and passives.</summary>
internal static class BrawlAbilities
{
    private const BindingFlags Hidden = BindingFlags.Instance | BindingFlags.NonPublic;

    public static List<BrawlAbility> Of(ICharacter creature)
    {
        var found = new List<BrawlAbility>();
        var features = creature.Features.ActiveFeatures.ToList();
        var actions = (creature.CreatureStats?.SourceDefinition?.AvailableActions ?? System.Array.Empty<BaseAction>())
            .Concat(features.SelectMany(f => f.GrantedActions)).Where(a => a != null).Distinct();
        foreach (var action in actions)
        {
            if (action is StrikeAction { CreatureStrikeIndex: >= 0 } strike)
            {
                bool ranged = creature.CreatureStats!.GetStrike(strike.CreatureStrikeIndex)?.IsRanged == true;
                found.Add(new(BrawlAbilityKind.Strike, "strike-" + strike.CreatureStrikeIndex, action.ActionName + (ranged ? " (ranged)" : ""), action));
            }
            else if (action is SpellAction) found.Add(new(BrawlAbilityKind.Spell, action.ActionId, action.ActionName, action));
            else if (!IsBasic(action) && !action.IsReaction) found.Add(new(BrawlAbilityKind.Ability, action.ActionId, action.ActionName, action));
        }
        foreach (var feature in features.Where(f => f.GrantedActions.Count == 0 && !string.IsNullOrEmpty(f.DisplayName)))
        {
            var cue = CueOf(feature);
            found.Add(new(cue == BrawlCue.None ? BrawlAbilityKind.Passive : BrawlAbilityKind.Reaction, feature.FeatureId, feature.DisplayName, Cue: cue));
        }
        return found.DistinctBy(a => (a.Kind, a.Id, a.Name)).OrderBy(a => a.Kind).ToList();
    }

    private static bool IsBasic(BaseAction action)
        => action is StrideAction or StepAction or StandAction or CrawlAction or ReloadAction or TumbleThroughAction or StrikeAction;

    private static BrawlCue CueOf(CharacterFeature feature) => feature switch
    {
        MonsterReactionFeature reaction => CueOf(typeof(MonsterReactionFeature).GetField("trigger", Hidden)?.GetValue(reaction)?.ToString()),
        MonsterDodgeFeature or MonsterDamageReaction => BrawlCue.HeroStrikes,
        ReactiveStrikeFeature => BrawlCue.HeroLeaves,
        LastStrikeFeature => BrawlCue.Death,
        SaveRerollFeature => BrawlCue.FailedSave,
        _ => BrawlCue.None,
    };

    private static BrawlCue CueOf(string? trigger) => trigger switch
    {
        "OwnStrikeDamaged" => BrawlCue.OwnStrike,
        "LeavesSquare" or "MoveAction" => BrawlCue.HeroLeaves,
        "EnteredSquare" or "EndedMove" => BrawlCue.HeroArrives,
        "EndedTurn" or "StartedTurn" => BrawlCue.TurnEnds,
        "EscapeFumbled" => BrawlCue.FailedEscape,
        "Tripped" => BrawlCue.Trip,
        _ => BrawlCue.HeroStrikes,
    };
}
