using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueBatch()
    {
        foreach (var definition in RogueFeatCatalog.Definitions.Where(row => row.Level == 4))
        {
            var option = FreeplayOptions.Find(definition.Id);
            Check($"{definition.Id}: Core implementation and source level", option.Level == 4
                && option.Factory().GetType().Assembly == typeof(BaseAction).Assembly);
            Check($"{definition.Id}: every granted action has host metadata", option.Factory().GrantedActions
                .All(action => SkillActionCatalog.IdForGrantedAction(action) != null));
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("head-stomp"));
            arena.Grid.PlaceCreature(arena.Target, new(2, 1));
            arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
            arena.Runtime.Random.EnqueueD20(20);
            Check("Head Stomp executes through the host", await arena.Executor.ExecuteSkillAction(arena.Actor, "head-stomp", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Head Stomp presents its native attack once", arena.Events.Count(evt => evt.Type == BattleEventType.AttackRolled) == 1);
            Check("Head Stomp applies stupefied through Core", arena.Target.Conditions.HasCondition(Condition.Stupefied));
        }
    }
}
