using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Reactions;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>Opportune Riposte: a foe in reach critically fails a Strike against the swashbuckler, who Strikes back or Disarms it.</summary>
public sealed class OpportuneRiposte : SubscribedFeature<AttackResolvedContext>
{
    private const string Name = "Opportune Riposte", Strike = "Strike", Disarm = "Disarm";

    public OpportuneRiposte()
    {
        FeatureId = "opportune-riposte"; DisplayName = Name; Category = FeatureCategory.ClassFeature; LevelRequirement = 3;
        Description = "Reaction when a foe in your reach critically fails a Strike against you: Strike that foe or Disarm the weapon it used. A success gives you panache.";
    }

    protected override int SubscriptionPriority => RuleEventPriority.Final;
    protected override IRuleEventHandler<AttackResolvedContext> CreateHandler(ICharacter character) => new Handler(character);

    private sealed class Handler(ICharacter owner) : IRuleEventHandler<AttackResolvedContext>
    {
        public void HandleEvent(AttackResolvedContext attack)
        {
            if (attack.Target != owner || attack.Strike == null || attack.Degree != DegreeOfSuccess.CriticalFailure || !CanAnswer(attack.Attacker)) return;
            if (EncounterRuntime.Of(owner) is not { } runtime) return;
            runtime.Start(() => Answer(runtime, attack.Attacker, attack.Strike.Weapon));
        }

        private bool CanAnswer(ICharacter? foe) => foe?.Health?.IsAlive == true && foe.TeamId != owner.TeamId && owner.Health?.IsAlive == true
            && owner.Actions?.ReactionAvailable == true && owner.Conditions?.AreReactionsBlocked() != true
            && ReachRules.IsWithinReach(owner, foe, WeaponAttackCalculator.ResolveWeapon(owner).GetRangeInTiles());

        private async Task Answer(EncounterRuntime runtime, ICharacter foe, WeaponInstance? used)
        {
            var info = new ReactionPromptInfo { Title = Name, Description = $"Strike {foe.Name} or Disarm the weapon it used." };
            if (!await ReactionManager.OfferFeatureReaction(owner, foe, info, () => CanAnswer(foe), () => true)) return;
            string[] ways = DisarmAction.CanDisarmAsSubordinate(owner, foe) && used != null && foe.Appendages?.FindSlotWithItem(used) != null ? [Strike, Disarm] : [Strike];
            string way = ways.Length == 1 ? Strike : await runtime.Choices.RequestOption(owner, Name, ways.ToList()) ?? Strike;
            var state = WayfarerFeature.State(owner);
            state.Riposting = true;
            try
            {
                if (way == Disarm) await new DisarmAction { TargetWeapon = used, Runtime = runtime }.ExecuteSubordinateAsync(owner, foe, map: 0);
                else await StrikeResolver.ExecuteStrike(owner, foe, new StrikeAction { Runtime = runtime }, actionName: Name, mapOverride: 0, suppressMapAccrual: true);
            }
            finally { state.Riposting = false; }
        }
    }
}

/// <summary>Binds <see cref="Panache.Bravado"/> to the swashbuckler's own rolls.</summary>
public sealed class BravadoFeature : SubscribedFeature<DegreeAdjustmentContext>
{
    public BravadoFeature()
    {
        FeatureId = "bravado"; DisplayName = "Bravado"; Category = FeatureCategory.ClassFeature; LevelRequirement = 1;
        Description = "Demoralize and Tumble Through give you panache on a success. On a failure you have panache until the end of your next turn.";
    }

    protected override int SubscriptionPriority => RuleEventPriority.Final;
    protected override IRuleEventHandler<DegreeAdjustmentContext> CreateHandler(ICharacter character) => new Panache.Bravado(character);
}
