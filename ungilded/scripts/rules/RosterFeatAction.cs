using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Presets;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;

namespace Ungilded.Rules;

public sealed class RosterFeatAction : BaseAction, IOpeningStrike, IOptionedAction
{
    private const string Stabilize = "stabilize", Tend = "tend";

    /// <summary>Root to Life takes 1 action, or 2 to end persistent damage as well.</summary>
    public IReadOnlyList<ActionOption> Options(ICharacter actor) => Id == "root-to-life"
        ? [new(Stabilize, "1 action", "The ally is stable at 0 HP."), new(Tend, "2 actions", "The ally is stable at 0 HP. Roll a DC 10 flat check to end each kind of persistent damage on it.")]
        : [];

    public string? Option { get; private init; }

    public BaseAction With(string key) => new RosterFeatAction(Id) { Option = key, Runtime = Runtime, ActionCostCount = key == Tend ? 2 : ActionCostCount };

    /// <summary>A concealed target needs no flat check for Hunter's Aim.</summary>
    public override bool IgnoresConcealment => Id == "hunters-aim";

    /// <summary>Hunter's Aim and Deadly Aim Strike the prey; Hunter's Aim ignores lesser cover.</summary>
    public StrikeRequest? OpeningStrike(ICharacter c, ICharacter target) => Id switch
    {
        "hunters-aim" => new StrikeRequest { Source = this,
            MaxCoverLevel = EffectiveCover(c,target)==CoverLevel.Lesser ? CoverLevel.None : null },
        "deadly-aim" => new StrikeRequest { Source = this },
        _ => null,
    };

    /// <summary>The defender's cover against the attacker on the attacker's own encounter board.</summary>
    private CoverLevel EffectiveCover(ICharacter attacker, ICharacter defender)
    {
        var condition = CoverHelper.GetConditionCoverLevel(defender);
        var positional = RequireRuntime(attacker).Spatial.GetPositionalCover?.Invoke(attacker, defender) ?? CoverLevel.None;
        return positional > condition ? positional : condition;
    }

    public static readonly string[] Ids=["hunters-aim","deadly-aim","root-to-life","reinforce-eidolon","psi-strikes"];
    public override bool SupportsExplicitExecutionResults => true;
    public string Id { get; }
    public int Range => Id is "hunters-aim" or "deadly-aim" ? 24 : Id=="root-to-life"?1:0;
    public bool Ally => Id=="root-to-life";
    public RosterFeatAction(string id)
    {
        if (!Ids.Contains(id)) throw new ArgumentOutOfRangeException(nameof(id), id, "No host feat action registered.");
        Id=id; ActionId=id; ActionName=RosterFeats.Name(id);
        ActionCostCount=id=="hunters-aim"?2:id=="psi-strikes"?0:1;
        IsFreeAction=ActionCostCount==0; RequiresTarget=Range>0; TargetMode=Ally?TargetMode.Allies:TargetMode.Enemies;
        CanTargetSelf=Ally; Traits=new TraitCollection();
        if (id is "hunters-aim" or "psi-strikes" or "reinforce-eidolon")
            Traits.AddTrait(new TraitDefinition { TraitId="concentrate",DisplayName="Concentrate" });
        if (id is "hunters-aim" or "deadly-aim")
            Traits.AddTrait(new TraitDefinition { TraitId="attack",DisplayName="Attack" });
        if (id=="deadly-aim") Traits.AddTrait(new TraitDefinition { TraitId=TraitIds.Flourish,DisplayName="Flourish" });
        Description=id switch
        {
            "hunters-aim"=>"Two actions: a ranged Strike against your hunted prey with +2 circumstance to the attack. Ignores lesser cover and concealment.",
            "deadly-aim"=>"One action: a ranged Strike against your hunted prey at -2 to hit and +4 circumstance damage (+6 at level 11). One flourish per turn.",
            "root-to-life"=>"One or two actions: stabilize an adjacent dying ally at 0 HP. The ally remains unconscious. With two actions, also roll a DC 10 flat check to end each kind of persistent damage on it.",
            "reinforce-eidolon"=>"One action: your eidolon gains +1 status AC and saves, and resistance to all damage equal to half spell rank (minimum 1), until your next turn. Replaces Boost Eidolon.",
            "psi-strikes"=>"Free action after casting or unleashing: your wielded weapon gains 1d6 force damage this turn, or until your active psyche subsides. Once per turn.",
            _=>throw new InvalidOperationException("No description registered for this feat action."),
        };
    }
    public override bool CanPerform(ICharacter c,ICharacter target=null!)
    {
        if (!RosterFeats.Has(c,Id) || !base.CanPerform(c,target)) return false;
        var s=FeatEncounter.State(c);
        if (target!=null && (target.TeamId==c.TeamId)!=Ally) return false;
        if (Id=="root-to-life") return target==null || target.Health.DyingSystem?.IsDying()==true && !target.Health.IsDead && FlankingCalculator.IsWithinReach(c.GridPosition,c.TileWidth,target.GridPosition,target.TileWidth,1);
        if (target!=null && !target.Health.IsAlive) return false;
        if (target!=null && Range>0 && AreaCalculator.GetPF2eDistance(c.GridPosition,c.TileWidth,target.GridPosition,target.TileWidth)>Range) return false;
        return Id switch
        {
            "hunters-aim" or "deadly-aim"=>!WeaponAttackCalculator.ResolveWeapon(c).IsMelee && WayfarerFeature.State(c).Prey!=null && (target==null || WayfarerFeature.State(c).Prey==target),
            "reinforce-eidolon"=>EidolonLink.For(c)?.CanAct==true && !s.Reinforced,
            "psi-strikes"=>!s.PsiUsed && (s.LastSpellSequence==c.Combat.ActionSequence || WayfarerFeature.State(c).PsycheTurns>0 && c.Combat.ActionSequence==s.UnleashSequence),
            _=>true,
        };
    }
    public override void Execute(ICharacter c,ICharacter target=null!)=>RequireRuntime(c).Lifetime.Track(ExecuteAsync(c,target));
    public override async Task ExecuteAsync(ICharacter c,ICharacter target=null!)
        => await ExecuteWithResultAsync(c,target);

    public override async Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter c,ICharacter target=null!)
    {
        if (c == null || !CanPerform(c,target) || RequiresTarget && target==null) return ActionExecutionResult.Rejected;
        if (Option==null && Options(c) is { Count: > 0 } options)
        {
            string? pick = await RequireRuntime(c).Choices.RequestOption(c, ActionName, options.Select(option => option.Name).ToList());
            return options.FirstOrDefault(option => option.Name==pick) is { } chosen
                ? await With(chosen.Key).ExecuteWithResultAsync(c,target) : ActionExecutionResult.Rejected;
        }
        var commitment = CommitCost(c);
        if (commitment == ActionCommitResult.Rejected) return ActionExecutionResult.Rejected;
        if (commitment == ActionCommitResult.Disrupted) return ActionExecutionResult.Disrupted;
        var result = ActionExecutionResult.Completed;
        var s=FeatEncounter.State(c);
        switch(Id)
        {
            case "root-to-life":
                target.Health.DyingSystem.Stabilize();
                if (Option==Tend)
                    foreach (var type in Enum.GetValues<DamageType>())
                        if (target.Conditions.FindPersistentDamage(type)!=null) target.Conditions.AttemptAssistedRecovery(type);
                break;
            case "reinforce-eidolon":
                WayfarerFeature.State(c).ClearBuffs();
                s.Reinforced=true; var eidolon=EidolonLink.For(c)!.Eidolon;
                eidolon.Modifiers.RemoveModifier(s.BuffId);
                foreach(var stat in new[]{StatType.AC,StatType.Fortitude,StatType.Reflex,StatType.Will}) Buff(eidolon,s.BuffId,stat,1,ModifierType.Status);
                break;
            case "psi-strikes": s.PsiStrikes=true; s.PsiUsed=true; s.PsiTurns=s.Turn; s.PsiUnleashed=WayfarerFeature.State(c).PsycheTurns>0; s.PsiWeapon=WeaponAttackCalculator.ResolveWeapon(c); break;
            case "hunters-aim": case "deadly-aim":
                s.Aiming=Id=="hunters-aim"; s.DeadlyAim=Id=="deadly-aim";
                try { result = await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteRequest(c,target,OpeningStrike(c,target)!,onComplete:done)); }
                finally { s.Aiming=s.DeadlyAim=false; }
                break;
        }
        return result == ActionExecutionResult.Rejected ? ActionExecutionResult.Disrupted : result;
    }
    internal static void Buff(ICharacter c,Guid id,StatType stat,int value,ModifierType type)=>c.Modifiers.AddModifier(new ConditionModifier { Source="Class feat",SourceInstanceId=id,TargetStat=stat,Value=value,Type=type });
}
