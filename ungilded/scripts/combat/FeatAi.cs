using System;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Presets;
using Ungilded.Rules;
using PF2e.Core;

namespace Ungilded.Combat;

internal static class FeatAi
{
    internal static async Task Act(ICharacter actor,PlayerActionExecutor executor,Func<bool> stopped)
    {
        foreach(var id in new[]{"root-to-life","hunters-aim","deadly-aim","psi-strikes","renewed-vigor","spell-parry","reinforce-eidolon"})
        {
            if (actor.Health?.IsAlive!=true || stopped()) return;
            if (!RosterFeats.Has(actor,id)) continue;
            if (id == "renewed-vigor")
            {
                var vigor = new PF2e.Actions.RenewedVigorAction();
                if (vigor.CanPerform(actor) && actor.Health.TempHP < vigor.GetTemporaryHitPoints(actor))
                    await executor.ExecuteSelfSkill(actor, id);
                continue;
            }
            var action=new RosterFeatAction(id);
            if (!action.CanPerform(actor)) continue;
            if (id=="reinforce-eidolon" && actor.Health.HealthPercentage>0.5f) continue;
            if (action.Range==0) { await executor.ExecuteSelfSkill(actor,id); continue; }
            var target=CombatantQuery.TargetsInRange(executor.Runtime?.World.Registry,actor,action.Range,!action.Ally).FirstOrDefault(t=>action.CanPerform(actor,t));
            if (target!=null) await executor.ExecuteSkillAction(actor,id,target.GridPosition);
        }
    }
}
