using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using Ungilded.Presets;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.TurnManagement;

namespace Ungilded.Rules;

public static class FeatEncounter
{
    private static readonly ConditionalWeakTable<ICharacter,FeatState> States=new();
    public static FeatState State(ICharacter c)=>States.GetValue(c,_=>new());
    public static IDisposable Bind(ICharacter c,TurnManager turns)
    {
        var s=State(c); s.Clear(c); var epoch=s.Epoch=Guid.NewGuid();
        void Start(ICharacter actor)
        {
            if (actor!=c || s.Epoch!=epoch) return;
            if (!s.PsiUnleashed || WayfarerFeature.State(c).PsycheTurns<=0) s.PsiStrikes=false;
            s.Turn++; s.PsiUsed=false;
            c.Modifiers.RemoveModifier(s.BuffId);
            EidolonLink.For(c)?.Eidolon.Modifiers.RemoveModifier(s.BuffId);
            s.Reinforced=false;
            if (RosterFeats.Has(c,"quick-shield-block")) c.Actions.GrantBonusReaction(BonusReactionType.ShieldBlock);
        }
        void End(ICharacter actor)
        {
            if (actor!=c || s.Epoch!=epoch || !s.Prayed) return;
            s.Prayed=false; c.Spellcasting?.ConsumeFocusPoint();
        }
        var health=DivineHealthAura.Bind(c);
        var wounds=ImplementAdept.Watch(c,turns.Runtime);
        void Cast(ICharacter actor) { if (actor==c) s.LastSpellSequence=c.Combat.ActionSequence; }
        var events = EncounterBinding.Events(turns);
        turns.OnTurnStart+=Start; turns.OnTurnEnd+=End; events.SpellCasted+=Cast;
        return new Release(()=> { turns.OnTurnStart-=Start; turns.OnTurnEnd-=End; health.Dispose(); wounds.Dispose(); events.SpellCasted-=Cast; if(s.Epoch==epoch)s.Clear(c); });
    }
    public static void Prepare(IReadOnlyList<ICharacter> team)
    {
        // Initiative warnings resolve in Core immediately before initiative is rolled.
    }
    public static IDisposable MovementGuard(ICharacter c)
    {
        var id=Guid.NewGuid();
        if (RosterFeats.Has(c,"guarded-movement"))
            c.Modifiers.AddModifier(new ConditionModifier { Source="Guarded Movement",SourceInstanceId=id,TargetStat=StatType.AC,Type=ModifierType.Circumstance,Value=4 });
        if (ChampionBlessings.GuardsMovement(c))
            foreach (var stat in new[] { StatType.AC, StatType.Fortitude, StatType.Reflex, StatType.Will })
                c.Modifiers.AddModifier(new ConditionModifier { Source="Blessed Swiftness",SourceInstanceId=id,TargetStat=stat,Type=ModifierType.Status,Value=2 });
        return new Release(()=>c.Modifiers.RemoveModifier(id));
    }
    public static void Ward(ICharacter c,ICharacter target,DegreeOfSuccess degree)
    {
        var s=State(c); s.WardTarget=null; s.WardAC=s.WardSave=0;
        if (!RosterFeats.Has(c,"esoteric-warden") || degree<DegreeOfSuccess.Success || !s.WardedToday.Add(target.UniqueId)) return;
        s.WardTarget=target; s.WardAC=s.WardSave=degree==DegreeOfSuccess.CriticalSuccess?2:1;
    }
    public static bool SameAntithesis(ICharacter c,ICharacter target)
    {
        var prey=WayfarerFeature.State(c).Prey;
        if (prey==target) return true;
        return RosterFeats.Has(c,"sympathetic-vulnerabilities") && prey?.CreatureStats?.CreatureId is { Length:>0 } id &&
            target.CreatureStats?.CreatureId==id && prey.CreatureStats.Traits?.HasTraitById("humanoid")!=true;
    }
    private sealed class Release(Action dispose):IDisposable { public void Dispose()=>dispose(); }
}

public sealed class FeatState
{
    public Guid Epoch,BuffId=Guid.NewGuid();
    public int Turn,LastSpellSequence=-1,UnleashSequence=-1,PsiTurns;
    public bool Aiming,DeadlyAim,Reinforced,PsiStrikes,PsiUsed,PsiUnleashed;
    /// <summary>Desperate Prayer gave a Focus Point that is lost at the end of this turn.</summary>
    public bool Prayed;
    public PF2e.Equipment.WeaponInstance? PsiWeapon;
    public ICharacter? WardTarget;
    public int WardAC,WardSave;
    public HashSet<int> WardedToday=new();
    public void Clear(ICharacter c)
    {
        c.Actions?.TryConsumeBonusReaction(BonusReactionType.ShieldBlock);
        c.Modifiers.RemoveModifier(BuffId); EidolonLink.For(c)?.Eidolon.Modifiers.RemoveModifier(BuffId);
        Turn=0; LastSpellSequence=-1; Aiming=DeadlyAim=Reinforced=PsiStrikes=PsiUsed=false;
        WardTarget=null; WardAC=WardSave=0; PsiWeapon=null; PsiUnleashed=false;
    }
}
