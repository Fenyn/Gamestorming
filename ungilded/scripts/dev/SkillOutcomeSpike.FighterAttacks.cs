using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.Utilities;
using Ungilded.Content;
using Ungilded.Freeplay;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckFighterAttackCommands()
    {
        foreach (string id in new[] { "slam-down", "double-shot", "triple-shot", "dual-handed-assault", "advantageous-assault", "quick-reversal", "dazing-blow", "shatter-defenses", "parting-shot" })
        {
            using var arena = new Arena();
            arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Actor.Stats.Level = 6;
            arena.Grid.MoveCreature(arena.Actor, new PF2eVec(4, 4));
            arena.Grid.MoveCreature(arena.Target, new PF2eVec(5, 4));
            arena.Target.Health.OverrideMaxHP(1000);
            var other = PrologueCast.BuildFriend(teamId: 2);
            arena.Grid.PlaceCreature(other, id == "quick-reversal" ? new PF2eVec(3, 4) : new PF2eVec(5, 5));
            other.Health.OverrideMaxHP(1000); arena.Register(other);
            var option = FreeplayOptions.Find(id + "-fighter");
            arena.Actor.Features.GrantFeature(option.Factory());
            if (id == "triple-shot") arena.Actor.Features.GrantFeature(FreeplayOptions.Find("double-shot-fighter").Factory());
            if (id is "double-shot" or "triple-shot" or "parting-shot")
            {
                arena.Actor.Equipment.StowMainHand();
                arena.Actor.Equipment.DrawMainHand(new WeaponDefinition { ItemName = "Spike bow", RangeFeet = 30, Reload = 0 });
            }
            if (id is "advantageous-assault" or "quick-reversal" or "dazing-blow" or "shatter-defenses")
                arena.Actor.Combat.IncrementAttackCount();
            if (id == "advantageous-assault") arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
            if (id == "dazing-blow") arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.Grabbed, source: arena.Actor);
            if (id == "shatter-defenses") arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, 2);
            Func<ICharacter, IReadOnlyList<ICharacter>, Task<ICharacter>> choose = (_, choices) =>
                Task.FromResult(choices.Contains(other) ? (ICharacter)other : choices.First());
            arena.Runtime.Choices.TargetRequested += choose;
            Func<ICharacter, ICharacter, IReadOnlyList<PF2eVec>, Task<PF2eVec?>> step = (_, _, options) => Task.FromResult<PF2eVec?>(options.First());
            arena.Runtime.Choices.DestinationRequested += step;
            try
            {
                arena.Runtime.Random.EnqueueD20(20, 20, 20, 20);
                var result = await arena.Executor.ExecuteSkillAction(arena.Actor, id, arena.Target.GridPosition);
                Check($"{id}: owned command completes", result == ActionExecutionResult.Completed);
                int cost = id == "triple-shot" ? 3 : id is "double-shot" or "slam-down" or "parting-shot" ? 2 : 1;
                Check($"{id}: pays activity cost once", arena.Actor.Actions.TotalActionsRemaining == 3 - cost);
                if (id is "double-shot" or "triple-shot" or "quick-reversal")
                    Check($"{id}: presents secondary damage", arena.Events.Any(e => e.Type == BattleEventType.DamageDealt && e.Target == other));
                if (id == "slam-down") Check("Slam Down applies Core Trip", arena.Target.Conditions.HasCondition(Condition.Prone));
                if (id == "parting-shot") Check("Parting Shot uses Core Step", arena.Actor.GridPosition != new PF2eVec(4, 4));
            }
            finally
            {
                arena.Runtime.Choices.TargetRequested -= choose;
                arena.Runtime.Choices.DestinationRequested -= step;
            }
        }
    }
}
