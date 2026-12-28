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
        foreach (var spec in FeatActions.All)
        {
            if (actor.Health?.IsAlive != true || stopped()) return;
            var action = FeatActions.Create(spec.Id);
            if (!action.CanPerform(actor) || !spec.Autobattle(actor)) continue;
            if (spec.Reach == null) { await executor.ExecuteSelfSkill(actor, spec.Id); continue; }
            var foe = CombatantQuery.TargetsInRange(executor.Runtime?.World.Registry, actor, spec.Reach(actor), true).FirstOrDefault(t => action.CanPerform(actor, t));
            if (foe != null) await executor.ExecuteSkillAction(actor, spec.Id, foe.GridPosition);
        }
        foreach(var id in new[]{"root-to-life","hunters-aim","deadly-aim","psi-strikes","renewed-vigor","reinforce-eidolon"})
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
            if (id=="reinforce-eidolon" && actor.Health.HealthPercentage>0.5f) continue;
            var action=new RosterFeatAction(id);
            if (!action.CanPerform(actor)) continue;
            if (action.Range==0) { await executor.ExecuteSelfSkill(actor,id); continue; }
            var target=CombatantQuery.TargetsInRange(executor.Runtime?.World.Registry,actor,action.Range,!action.Ally).FirstOrDefault(t=>action.CanPerform(actor,t));
            if (target!=null) await executor.ExecuteSkillAction(actor,id,target.GridPosition);
        }
    }
}
