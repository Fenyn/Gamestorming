using System;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Rules;
using PF2e.Core;

namespace Ungilded.Combat;

internal static class ClassAi
{
    /// <summary>The creatures on the actor's side within <paramref name="tiles"/> that are below half their HP, the actor included.</summary>
    private static System.Collections.Generic.IEnumerable<ICharacter> Hurt(ICharacter actor,int tiles)
        => CombatantQuery.TargetsInRange(CombatantQuery.RegistryOf(actor),actor,tiles,enemies:false).Where(c=>c.Health.CurrentHP<c.Health.MaxHP/2);

    /// <param name="stopped">Asked before each action; true leaves the rest of the turn alone.</param>
    internal static async Task Act(ICharacter actor,PlayerActionExecutor executor,Func<bool> stopped)
    {
        if (Hurt(actor,0).Any() && new EatFoodAction().CanPerform(actor)) await executor.ExecuteSelfSkill(actor,EatFoodAction.Id);
        var feature=WayfarerFeature.Find(actor);
        if (feature==null) { await FeatAi.Act(actor,executor,stopped); return; }
        string[] sequence=feature.Class switch
        {
            "Champion"=>["lay-on-hands","shields-of-the-spirit"], "Witch"=>["clinging-ice"], "Monk"=>["flurry-of-blows"],
            "Ranger"=>["hunt-prey"], "Druid"=>["cornucopia"],
            "Oracle"=>["weapon-trance"],
            "Magus"=>WayfarerFeature.State(actor).SpellstrikeReady?["arcane-cascade","spellstrike"]:["dimensional-assault","force-fang","recharge-spellstrike"],
            "Summoner"=>["manifest-eidolon","eidolon-advance","act-together-arc","beasts-charge","eidolon-strike"],
            "Thaumaturge"=>["chalice","exploit-vulnerability"], "Bard"=>["courageous-anthem"],
            "Psychic"=>["unleash-psyche","amped-daze",ContagiousIdea.Id], "Swashbuckler"=>["braggarts-boast","confident-finisher"],
            _=>[],
        };
        foreach (string id in sequence)
        {
            if (actor.Health?.IsAlive!=true || stopped()) return;
            if (id=="manifest-eidolon" && EidolonLink.For(actor)?.IsManifested==true) continue;
            if (id is "force-fang" or "lay-on-hands" or "shields-of-the-spirit" or ContagiousIdea.Id && !Ungilded.Presets.RosterFeats.Has(actor,id)) continue;
            if (id=="exploit-vulnerability" && WayfarerFeature.State(actor).Prey?.Health?.IsAlive==true) continue;
            if (id=="cornucopia" && (DruidFood.Pieces(actor)>0 || !Hurt(actor,1).Any())) continue;
            var action=new ClassAction(ClassActions.All.Single(a=>a.Id==id));
            if (id==ContagiousIdea.Id) action=(ClassAction)action.With(ContagiousIdea.Terrifying);
            if (action.Spec.Range==0)
            {
                if (action.CanPerform(actor)) await executor.ExecuteSelfSkill(actor,id);
                continue;
            }
            var targets=CombatantQuery.TargetsInRange(executor.Runtime?.World.Registry,actor,SpellReach.ClassRange(actor,action.Spec),!action.Spec.Ally)
                .Where(t=>action.CanPerform(actor,t) && !PF2e.Utilities.EmotionSaveRules.IsImmune(t,action));
            if (action.Spec.AnyTarget && action.Spec.Ally) targets=targets.Where(t=>t.TeamId==actor.TeamId);
            if (action.Spec.Ally) targets=targets.Where(t=>t.Health.CurrentHP<t.Health.MaxHP/2);
            var target=targets.OrderBy(t=>action.Spec.Ally?t.Health.HealthPercentage:PF2e.Utilities.AreaCalculator.GetPF2eDistance(actor.GridPosition,actor.TileWidth,t.GridPosition,t.TileWidth)).FirstOrDefault();
            if (target!=null) await executor.ExecuteSkillAction(actor,action.Option is { } way?ActionOptionIds.Join(id,way):id,target.GridPosition);
        }
        await FeatAi.Act(actor,executor,stopped);
    }
}
