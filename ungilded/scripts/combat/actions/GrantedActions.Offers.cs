using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Events;
using PF2e.Spellcasting.Compulsion;
using PF2e.Spellcasting.Effects;
using PF2e.Spellcasting.Reactions;
using PF2e.Spellcasting.Summoning;
using PF2e.Spellcasting.Sustain;

namespace Ungilded.Combat;

/// <summary>Builds the offers, one table per source.</summary>
internal sealed partial class GrantedActions
{
    private IEnumerable<Offer> Offers(ICharacter actor)
        => SustainOffers(actor).Concat(LightOffers(actor)).Concat(DismissOffers(actor)).Concat(GrantOffers(actor))
            .Concat(ReactionOffers(actor)).Concat(CompanionOffers(actor)).Concat(MountOffers(actor)).Concat(WaterOffers(actor)).Concat(RoomOffers(actor));

    /// <summary>Sustain, once per sustained spell not yet sustained this turn.</summary>
    private IEnumerable<Offer> SustainOffers(ICharacter actor)
    {
        var entries = actor.Spellcasting?.SustainedSpells?.GetActiveSpells();
        if (entries == null) yield break;
        for (int i = 0; i < entries.Count; i++)
        {
            var entry = entries[i];
            if (entry.SustainedThisTurn || entry.SpellAction == null) continue;
            var sustain = new SpellSustainAction();
            yield return new Offer($"{Prefix}sustain:{i}", $"Sustain {entry.SpellAction.ActionName}", sustain, Targeting.Self)
            {
                Description = entry.SpellAction.Description ?? "",
                Blocked = () => Validation(sustain, actor),
                Run = async (_, _) =>
                {
                    var runtime = Encounter(actor) ?? throw new System.InvalidOperationException("Sustain runs only inside an encounter runtime.");
                    int before = actor.Actions?.TotalActionsRemaining ?? 0;
                    if (ActiveSpell.For(entry.SpellAction) is { } active)
                    {
                        if (!SustainRules.Sustain(actor, active)) return ActionExecutionResult.Rejected;
                    }
                    else sustain.ExecuteForSpell(actor, entry.SpellAction);
                    await runtime.Lifetime.DrainAsync();
                    return (actor.Actions?.TotalActionsRemaining ?? 0) < before ? ActionExecutionResult.Completed : ActionExecutionResult.Rejected;
                },
            };
        }
    }

    /// <summary>Dismiss, once per dismissable spell effect cast and once per summon.</summary>
    private static IEnumerable<Offer> DismissOffers(ICharacter actor)
    {
        var effects = SpellEffects.Dismissable(actor);
        for (int i = 0; i < effects.Count; i++)
        {
            var effect = effects[i];
            var dismiss = new DismissSpellEffectAction();
            yield return new Offer($"{Prefix}dismiss-effect:{i}", $"Dismiss {effect.Definition.Name}", dismiss, Targeting.Self)
            {
                Blocked = () => Validation(dismiss, actor),
                Run = (_, _) => System.Threading.Tasks.Task.FromResult(dismiss.ExecuteFor(actor, effect)),
            };
        }
        var summons = ActiveSpell.Of(actor).Where(s => SummonSpellBehavior.CompanionOf(s) != null).ToList();
        for (int i = 0; i < summons.Count; i++)
        {
            var dismiss = new DismissActiveSpellAction(summons[i]);
            yield return new Offer($"{Prefix}dismiss-summon:{i}", dismiss.ActionName, dismiss, Targeting.Self)
            {
                Blocked = () => Validation(dismiss, actor),
                Run = (_, _) => dismiss.ExecuteWithResultAsync(actor),
            };
        }
    }

    /// <summary>Actions a lasting spell or a compulsion grants through the actor's features. Feat
    /// actions stay with the catalog chips; only these sources are offered here.</summary>
    private IEnumerable<Offer> GrantOffers(ICharacter actor)
    {
        var features = actor.Features?.ActiveFeatures;
        if (features == null) yield break;
        var seen = new HashSet<BaseAction>();
        var keys = new Dictionary<string, int>();
        foreach (var feature in features.ToList())
        {
            string featureId = feature.FeatureId ?? "";
            bool spellGrant = featureId.StartsWith(SpellGrantFeature, System.StringComparison.Ordinal);
            bool compulsion = featureId.StartsWith(CompulsionFeature, System.StringComparison.Ordinal);
            foreach (var action in feature.GrantedActions?.ToList() ?? new List<BaseAction>())
            {
                if (action == null || action.IsReaction || action is SustainSpellAction || !seen.Add(action)) continue;
                if (SkillActionCatalog.IdForGrantedAction(action) != null) continue;
                bool compelled = compulsion || action.GetType().Namespace == typeof(CompelledAction).Namespace;
                if (!spellGrant && !compelled) continue;

                string key = string.IsNullOrEmpty(action.ActionId) ? action.GetType().Name : action.ActionId;
                int n = keys.TryGetValue(key, out var count) ? count : 0;
                keys[key] = n + 1;
                yield return GrantOffer(actor, action, $"{Prefix}action:{key}#{n}", compelled);
            }
        }
    }

    private Offer GrantOffer(ICharacter actor, BaseAction action, string id, bool compelled)
    {
        var aim = action.RequiresAreaTarget && action.Area != null ? Targeting.Area
            : action.EffectiveRequiresTarget ? Targeting.Creature : Targeting.Self;
        return new Offer(id, action.ActionName, action, aim)
        {
            Group = compelled ? ActionMenuGroups.For(action.ActionId ?? "", action, owned: true) : ActionMenuGroup.Spells,
            Pinned = compelled,
            Description = action.Description ?? "",
            TargetOk = target => action.CanPerform(actor, target),
            Blocked = () => aim == Targeting.Creature ? null : Validation(action, actor),
            Run = (target, area) => RunAsync(action, actor, target, area),
        };
    }

    /// <summary>Reaction spells whose trigger the engine does not see (Air Bubble): the player
    /// names the creature, and the spell is cast for it at once.</summary>
    private IEnumerable<Offer> ReactionOffers(ICharacter actor)
    {
        foreach (var spell in ReactionSpells.Known(actor))
        {
            if (spell.TriggerKind != ReactionSpellTriggerKind.Manual) continue;
            yield return new Offer($"{Prefix}react:{spell.SpellId}", spell.ActionName, spell, Targeting.Creature)
            {
                Description = spell.Description ?? "",
                TargetOk = target => ReactionSpells.CanCast(actor, spell, Trigger(actor, spell, target)),
                Blocked = () => actor.Actions?.ReactionAvailable == true ? null : "Reaction already used",
                Run = async (target, _) =>
                {
                    if (target == null) return ActionExecutionResult.Rejected;
                    await _events.Emit(new BattleEvent
                    {
                        Type = BattleEventType.SpellCast, Source = actor, Target = target,
                        Description = $"{actor.Name} casts {spell.ActionName}",
                    });
                    return await ReactionSpells.CastAsync(actor, spell, Trigger(actor, spell, target))
                        ? ActionExecutionResult.Completed : ActionExecutionResult.Rejected;
                },
            };
        }
    }

    private static ReactionSpellTrigger Trigger(ICharacter actor, SpellCastAction spell, ICharacter subject)
        => new(ReactionSpellTriggerKind.Manual) { Source = actor, Subject = subject, Label = spell.ActionName };
}
