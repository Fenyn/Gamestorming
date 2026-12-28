using System;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Rules;
using PF2e.Core;

namespace Ungilded.Combat;

internal static class ClassAi
{
    /// <param name="stopped">Asked before each action; true leaves the rest of the turn alone.</param>
    internal static async Task Act(ICharacter actor,PlayerActionExecutor executor,Func<bool> stopped)
    {
        var feature=WayfarerFeature.Find(actor);
        if (feature==null) { await FeatAi.Act(actor,executor,stopped); return; }
        string[] sequence=feature.Class switch
        {
            "Champion"=>["lay-on-hands"], "Witch"=>["clinging-ice"], "Monk"=>["flurry-of-blows"],
            "Ranger"=>["hunt-prey"], "Druid"=>["cornucopia"],
            "Oracle"=>["weapon-trance"],
            "Magus"=>WayfarerFeature.State(actor).SpellstrikeReady?["arcane-cascade","spellstrike"]:["dimensional-assault","force-fang","recharge-spellstrike"],
            "Summoner"=>["manifest-eidolon","eidolon-advance","act-together","beasts-charge","eidolon-strike"],
            "Thaumaturge"=>["chalice","exploit-vulnerability"], "Bard"=>["courageous-anthem"],
            "Psychic"=>["unleash-psyche","amped-daze"], "Swashbuckler"=>["braggarts-boast","confident-finisher"],
            _=>[],
        };
        foreach (string id in sequence)
        {
            if (actor.Health?.IsAlive!=true || stopped()) return;
            if (id=="force-fang" && !Ungilded.Presets.RosterFeats.Has(actor,id)) continue;
            var action=new ClassAction(ClassActions.All.Single(a=>a.Id==id));
            if (action.Spec.Range==0)
            {
                if (action.CanPerform(actor)) await executor.ExecuteSelfSkill(actor,id);
                continue;
            }
            var targets=CombatantQuery.TargetsInRange(executor.Runtime?.World.Registry,actor,action.Spec.Range,!action.Spec.Ally)
                .Where(t=>action.CanPerform(actor,t) && !PF2e.Utilities.EmotionSaveRules.IsImmune(t,action));
            if (action.Spec.Ally) targets=targets.Where(t=>t.Health.CurrentHP<t.Health.MaxHP/2);
            var target=targets.OrderBy(t=>action.Spec.Ally?t.Health.HealthPercentage:PF2e.Utilities.AreaCalculator.GetPF2eDistance(actor.GridPosition,actor.TileWidth,t.GridPosition,t.TileWidth)).FirstOrDefault();
            if (target!=null) await executor.ExecuteSkillAction(actor,id,target.GridPosition);
        }
        await FeatAi.Act(actor,executor,stopped);
    }
}
