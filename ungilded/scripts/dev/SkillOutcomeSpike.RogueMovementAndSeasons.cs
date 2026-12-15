using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using PF2e.TurnManagement;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueMovementAndSeasons()
    {
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(new MasqueradeOfSeasonsFeature());
            string trait = "water";
            Task<string> Choose(ICharacter _, string __, IReadOnlyList<string> ___) => Task.FromResult(trait);
            arena.Runtime.Choices.OptionRequested += Choose;
            try
            {
                Check("Masquerade uses self targeting", SkillActionCatalog.Get(MasqueradeOfSeasonsFeature.Id)?.Mode == SkillExecutionMode.Self);
                Check("Masquerade enters through the host", await arena.Executor.ExecuteSelfSkill(arena.Actor, MasqueradeOfSeasonsFeature.Id) == ActionExecutionResult.Completed);
                trait = "cold";
                Check("Masquerade reenters in the same turn through the host", await arena.Executor.ExecuteSelfSkill(arena.Actor, MasqueradeOfSeasonsFeature.Id) == ActionExecutionResult.Completed);
                Check("Masquerade retains the chosen trait with two action payments", MasqueradeOfSeasonsFeature.SelectedTrait(arena.Actor) == "cold"
                    && arena.Actor.Actions.TotalActionsRemaining == 1);
                var hit = new DamageResult { TotalDamage = 8, DamageType = DamageType.Bludgeoning, EffectTraits = new[] { "cold" } };
                arena.Actor.Health.TakeDamage(hit);
                Check("Masquerade mitigates physical damage from a matching effect", hit.ResistanceApplied == 5);
            }
            finally { arena.Runtime.Choices.OptionRequested -= Choose; }
        }
        using (var arena = new Arena())
        {
            var ally = PrologueCast.BuildFriend(teamId: 1); arena.Register(ally); arena.Grid.PlaceCreature(ally, new(1, 2));
            arena.Actor.Features.GrantFeature(new ScoutsWarningFeature());
            ally.Conditions.AddCondition(ConditionDatabase.Instance.Deafened);
            Task<string> Gesture(ICharacter _, string __, IReadOnlyList<string> ___) => Task.FromResult("Gesture");
            arena.Runtime.Choices.OptionRequested += Gesture;
            IReadOnlyDictionary<ICharacter, ScoutWarningMode> choices;
            var participants = new List<ICharacter> { ally, arena.Target, arena.Actor };
            try { choices = await ScoutWarningRules.ChooseAsync(participants); }
            finally { arena.Runtime.Choices.OptionRequested -= Gesture; }
            // deafened.json: "You take a –2 status penalty to Perception checks for initiative".
            const int deafenedInitiative = -2;
            int perception = StatsCalculator.CalculatePerception(ally) + deafenedInitiative;
            arena.Runtime.Random.EnqueueD20(10, 10, 10);
            var order = InitiativeTracker.GenerateTurnOrder(participants, null, choices);
            int rolled = order.Single(entry => entry.Character == ally).Initiative;
            Check($"Scout's Warning shares circumstance stacking with Incredible Initiative ({rolled})", rolled == 12 + perception);
            foreach (var feature in ally.Features.ActiveFeatures.OfType<IncredibleInitiativeFeature>().ToArray()) ally.Features.RevokeFeature(feature);
            arena.Runtime.Random.EnqueueD20(10, 10, 10); order = InitiativeTracker.GenerateTurnOrder(participants, null, choices);
            rolled = order.Single(entry => entry.Character == ally).Initiative;
            Check($"Native Scout's Warning gives a visual bonus to a deafened ally rolled first ({rolled})", rolled == 11 + perception);
            Check("Scout's Warning unlock is shared by rogue and ranger", FreeplayOptions.Find("scouts-warning").Heroes.Contains("elara")
                && FreeplayOptions.Find("scouts-warning").Heroes.Contains("thistle")
                && FreeplayOptions.Find("scouts-warning").Factory() is ScoutsWarningFeature);
            Check("Scout's Warning leaves no host initiative modifier", !ally.Modifiers.GetAllModifiers(StatType.Initiative).Any(modifier => modifier.Source == "Scout's Warning"));
        }
        using (var arena = new Arena())
        {
            foreach (var feature in arena.Actor.Features.ActiveFeatures.OfType<ReactiveStrikeFeature>().ToArray()) arena.Actor.Features.RevokeFeature(feature);
            arena.Actor.Features.GrantFeature(new ReactivePursuitFeature());
            arena.Grid.PlaceCreature(arena.Target, new(2, 1));
            Task<PF2e.Vector2Int?> Choose(ICharacter _, ICharacter __, IReadOnlyList<PF2e.Vector2Int> options)
                => Task.FromResult<PF2e.Vector2Int?>(new(2, 1));
            arena.Runtime.Choices.DestinationRequested += Choose;
            try
            {
                Check("Enemy Stride completes with hosted Reactive Pursuit", await arena.Executor.ExecuteStride(arena.Target, new(3, 1)) == ActionExecutionResult.Completed);
                Check("Reactive Pursuit moves the reactor and spends only its reaction", arena.Actor.GridPosition == new PF2e.Vector2Int(2, 1)
                    && !arena.Actor.Actions.ReactionAvailable && arena.Actor.Actions.TotalActionsRemaining == 3);
                Check("Reactive Pursuit presents one movement path through the encounter runner", arena.Events.Count(evt => evt.Type == BattleEventType.MovementStep && evt.Source == arena.Actor) == 1
                    && arena.Events.Count(evt => evt.Type == BattleEventType.ReactionTriggered && evt.Source == arena.Actor) == 1);
            }
            finally { arena.Runtime.Choices.DestinationRequested -= Choose; }
        }
    }
}
