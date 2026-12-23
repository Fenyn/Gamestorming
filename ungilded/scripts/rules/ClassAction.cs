using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;

namespace Ungilded.Rules;

public sealed class ClassAction : BaseAction, IOpeningStrike
{
    public override bool SupportsExplicitExecutionResults => true;

    /// <summary>The first Strike of a Strike-making class action. The host previews Dimensional Assault from its
    /// landing square (<see cref="TeleportDestination"/>).</summary>
    public StrikeRequest? OpeningStrike(ICharacter actor, ICharacter target) => Spec.Id switch
    {
        "flurry-of-blows" or "spellstrike" => new StrikeRequest { Source = this, MapAttacks = 2 },
        "dimensional-assault" or "confident-finisher" => new StrikeRequest { Source = this },
        _ => null,
    };
    public ClassActionSpec Spec { get; }
    public ClassAction(ClassActionSpec spec)
    {
        Spec = spec; ActionId = spec.Id; ActionName = spec.Name; Description = spec.Description; ActionCostCount = spec.Cost;
        IsFreeAction = spec.Cost == 0; RequiresTarget = spec.Range > 0;
        TargetMode = spec.Ally ? TargetMode.Allies : TargetMode.Enemies; CanTargetSelf = spec.Ally;
        Traits = new TraitCollection();
        foreach (string trait in spec.Id switch { "braggarts-boast" => new[] { "emotion", "fear", "mental" }, "amped-daze" => new[] { "mental" }, _ => Array.Empty<string>() })
            Traits.AddTrait(new TraitDefinition { TraitId = trait, DisplayName = char.ToUpperInvariant(trait[0]) + trait[1..] });
        if (spec.Id is "recharge-spellstrike" or "hunt-prey" or "exploit-vulnerability" or "manifest-eidolon")
            Traits.AddTrait(new TraitDefinition { TraitId = "concentrate", DisplayName = "Concentrate" });
        if (spec.Id == "manifest-eidolon")
        {
            Traits.AddTrait(new TraitDefinition { TraitId = TraitIds.Manipulate, DisplayName = "Manipulate" });
            Traits.AddTrait(new TraitDefinition { TraitId = "teleportation", DisplayName = "Teleportation" });
            Traits.AddTrait(new TraitDefinition { TraitId = "primal", DisplayName = "Primal" });
        }
        if (spec.Id is "eidolon-strike" or "eidolon-advance")
            Traits.AddTrait(new TraitDefinition { TraitId = EidolonLink.EidolonTraitId, DisplayName = "Eidolon" });
    }

    public override bool CanPerform(ICharacter actor, ICharacter target = null!)
    {
        if (WayfarerFeature.Find(actor)?.Class != Spec.Class || !base.CanPerform(actor,target)) return false;
        if (Spec.Focus > 0 && actor.Spellcasting?.HasFocusPoints != true) return false;
        if (Spec.Id=="life-boost" && !Ungilded.Presets.RosterFeats.Has(actor,"basic-lesson")) return false;
        if (target != null)
        {
            if (target.Health?.IsDead != false || (Spec.Ally != (target.TeamId == actor.TeamId))) return false;
            if (actor != target && !FlankingCalculator.IsWithinReach(actor.GridPosition,actor.TileWidth,target.GridPosition,target.TileWidth,SpellReach.ClassRange(actor,Spec))) return false;
        }
        var s = WayfarerFeature.State(actor);
        return Spec.Id switch
        {
            "lingering-composition" => !s.LingeringUsed,
            "weapon-trance" => !s.WeaponTrance,
            "dimensional-assault" => target == null || TeleportDestination(RuntimeFor(actor),actor,target).HasValue,
            "rage" => !s.Raging,
            "flurry-of-blows" => !actor.Combat.UsedFlourishThisTurn,
            "hunt-prey" or "exploit-vulnerability" => target == null || s.Prey != target,
            "spellstrike" => s.SpellstrikeReady,
            "recharge-spellstrike" => !s.SpellstrikeReady,
            "arcane-cascade" => !s.Cascade && (actor.Combat.CastSpellThisTurn || s.SpellCastThisTurn),
            "clinging-ice" or "life-boost" => !s.HexUsed,
            "chalice" => !s.ChaliceDrained,
            "unleash-psyche" => s.CastLastTurn && s.PsycheTurns == 0 && s.PsycheRecovery == 0,
            "confident-finisher" => s.Panache && !s.FinisherUsed,
            "act-together" => !s.ActTogetherUsed && EidolonLink.For(actor)?.CanActTogether(target)==true,
            "eidolon-strike" => EidolonLink.For(actor)?.CanStrike(target) == true,
            "eidolon-advance" or "boost-eidolon" => EidolonLink.For(actor)?.CanAct == true,
            "manifest-eidolon" => EidolonLink.For(actor)?.CanManifest == true,
            _ => true,
        };
    }

    public override void Execute(ICharacter actor, ICharacter target = null!) => RequireRuntime(actor).Lifetime.Track(ExecuteAsync(actor,target));
    public override async Task ExecuteAsync(ICharacter actor, ICharacter target = null!)
        => await ExecuteWithResultAsync(actor, target);

    public override async Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
    {
        if (actor == null || !CanPerform(actor,target) || (RequiresTarget && target == null)) return ActionExecutionResult.Rejected;
        var s = WayfarerFeature.State(actor);
        if (ClassMagic.Build(Spec, actor) is { } spell)
        {
            spell.Runtime = RuntimeFor(actor);
            var spellResult = await spell.ExecuteWithResultAsync(actor,target);
            if (Spec.Id == "clinging-ice" && spellResult != ActionExecutionResult.Rejected) s.HexUsed = true;
            return spellResult;
        }
        if (Spec.Id == "braggarts-boast")
        {
            return await new BraggartDemoralize { ActionName = "Demoralize", ActionCostCount = 1, Runtime = RuntimeFor(actor) }
                .ExecuteWithResultAsync(actor,target);
        }
        if (Spec.Id=="eidolon-advance")
        {
            return await EidolonLink.For(actor)!.Advance(target);
        }
        var runtime = RequireRuntime(actor);
        var commitment = CommitCost(actor);
        if (commitment == ActionCommitResult.Rejected) return ActionExecutionResult.Rejected;
        if (commitment == ActionCommitResult.Disrupted) return ActionExecutionResult.Disrupted;
        var result = ActionExecutionResult.Completed;
        if (Spec.Focus > 0) actor.Spellcasting.ConsumeFocusPoint();
        int level = actor.StatProvider.Level, rank = (level + 1) / 2;
        switch (Spec.Id)
        {
            case "rage": EnterRage(actor); break;
            case "lay-on-hands": target.Health.Heal(6*rank); s.Buff(target,"Lay on Hands",StatType.AC,2); break;
            case "life-boost": s.HexUsed = true; s.Regeneration.Add(new(target,2*rank,4)); break;
            case "cornucopia": target.Health.Heal(runtime.Random.Roll(new DiceFormula(rank,6,4*rank)).Total); break;
            case "flurry-of-blows":
                actor.Combat.MarkFlourishUsed();
                bool damaged=false;
                void FlurryHit(StrikeContext hit) { damaged |= hit.DamageResult?.TotalDamage>0; }
                result = await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor,target,this,onHit:FlurryHit,onComplete:done));
                if (result != ActionExecutionResult.Completed) return result;
                if (target.Health.IsAlive && actor.Health.IsAlive)
                    result = await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor,target,this,onHit:FlurryHit,onComplete:done));
                if (damaged && target.Health.IsAlive && Ungilded.Presets.RosterFeats.Has(actor,"stunning-blows")) await StunningBlows.Resolve(runtime,actor,target,this);
                break;
            case "hunt-prey": s.Prey = target; break;
            case "spellstrike":
                s.SpellstrikeReady = false; s.Spellstriking = true; s.SpellCastThisTurn = true;
                try { result = await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor,target,this,onComplete:done)); }
                finally { s.Spellstriking = false; actor.Combat.IncrementAttackCount(); }
                break;
            case "weapon-trance":
                s.WeaponTrance = true; s.TranceUntil = s.Turns+10;
                actor.Stats.CharacterClass.MartialWeaponProficiency = actor.Stats.CharacterClass.SimpleWeaponProficiency;
                break;
            case "dimensional-assault":
                var landing = TeleportDestination(runtime,actor,target);
                if (!landing.HasValue) return ActionExecutionResult.Disrupted;
                runtime.MovementPolicy.Grid.MoveCreature(actor,landing.Value);
                s.SpellstrikeReady=true; s.SpellCastThisTurn=true;
                result = await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor,target,this,onComplete:done));
                break;
            case "recharge-spellstrike": s.SpellstrikeReady = true; break;
            case "arcane-cascade": s.Cascade = true; break;
            case "exploit-vulnerability":
                int[] dc = {14,15,16,18,19,20,22,23,24,26,27};
                var check = await SkillCheckResolver.ResolveVsDCAsync(actor,Skill.Occultism,dc[Math.Clamp(target.StatProvider.Level,0,10)],false,this,
                    baseBonusOverride:level+2+(level>=7?4:level>=3?2:0)+(actor.Stats.Charisma-10)/2,checkLabel:"Esoteric Lore");
                FeatEncounter.Ward(actor,target,check.Degree);
                if (check.Degree != DegreeOfSuccess.CriticalFailure) s.Prey = target;
                break;
            case "chalice": s.ChaliceDrained = true; target.Health.Heal(3*level); break;
            case "lingering-composition":
                s.LingeringUsed=true;
                int[] performanceDc={14,15,16,18,19,20,22,23,24,26,27};
                var performance=await SkillCheckResolver.ResolveVsDCAsync(actor,Skill.Performance,performanceDc[Math.Clamp(level,0,10)],false,this);
                s.NextAnthemRounds=performance.Degree==DegreeOfSuccess.CriticalSuccess?4:performance.Degree==DegreeOfSuccess.Success?3:1;
                if (s.NextAnthemRounds==1) actor.Spellcasting.RestoreFocusPoint();
                break;
            case "courageous-anthem":
                s.ClearBuffs();
                s.BuffsExpireAt=s.Turns+s.NextAnthemRounds; s.NextAnthemRounds=1;
                foreach (var ally in Ungilded.Combat.CombatantQuery.TargetsInRange(runtime.World.Registry,actor,12,false))
                { s.Buff(ally,"Courageous Anthem",StatType.AttackRoll,1); s.Buff(ally,"Courageous Anthem",StatType.DamageDealt,1); s.FearSaves(ally); }
                break;
            case "unleash-psyche": s.PsycheTurns = 2; FeatEncounter.State(actor).UnleashSequence=actor.Combat.ActionSequence; break;
            case "confident-finisher":
                s.ResolvingFinisher = true;
                try
                {
                    bool failed = false;
                    result = await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor,target,this,onMiss: ctx =>
                    {
                        failed = ctx.Degree == DegreeOfSuccess.Failure;
                    },onComplete:done));
                    if (failed)
                    {
                        int damage = runtime.Random.Roll(new DiceFormula(2+(level>=5?1:0)+(level>=9?1:0),6,0)).Total/(Ungilded.Presets.RosterFeats.Has(actor,"precise-finisher")?1:2);
                        // Damage from the finisher's attack roll: Shield Block may answer it. TakeDamage fills HpBefore/HpAfter.
                        await runtime.Reactions.DeliverDamage(actor,target,new DamageResult { TotalDamage=damage,DamageType=DamageType.Piercing,PrecisionDamage=damage,
                            DamageLabel="Confident Finisher",Source=actor,Cause=DamageCause.Strike,UsedAttackRoll=true });
                    }
                }
                finally { WayfarerFeature.SetPanache(actor,false); s.ResolvingFinisher = false; s.FinisherUsed = true; }
                break;
            case "act-together":
                s.ActTogetherUsed=true; EidolonLink.For(actor)!.UseActTogether();
                var arc=Ungilded.Data.PresetSpells.Get(Ungilded.Data.PresetSpells.ElectricArcId)!;
                var linkedSpell=new SpellCastAction { Runtime=runtime,SpellId="act-together-arc",ActionName="Act Together: Electric Arc",Spell=arc.Spell,
                    ActionCostCount=0,IsFreeAction=true,RequiresTarget=true,TargetMode=TargetMode.Enemies,Area=arc.Area,
                    Traits = new TraitCollection(new[]
                    {
                        new TraitDefinition { TraitId = TraitIds.Concentrate, DisplayName = "Concentrate" },
                        new TraitDefinition { TraitId = TraitIds.Manipulate, DisplayName = "Manipulate" },
                    }) };
                var linkedResult = await linkedSpell.ExecuteWithResultAsync(actor,target);
                if (linkedResult != ActionExecutionResult.Completed) result = ActionExecutionResult.Disrupted;
                if (target.Health.IsAlive && actor.Health.IsAlive
                    && await EidolonLink.For(actor)!.Strike(target,this) != ActionExecutionResult.Completed)
                    result = ActionExecutionResult.Disrupted;
                break;
            case "eidolon-strike":
                result = await EidolonLink.For(actor)!.Strike(target,this);
                if (result == ActionExecutionResult.Rejected) result = ActionExecutionResult.Disrupted;
                break;

            case "manifest-eidolon":
                if (!await CheckManipulateReactionAsync(actor) || !EidolonLink.For(actor)!.Manifest()) result = ActionExecutionResult.Disrupted;
                break;
            case "evolution-surge":
                EidolonLink.For(actor)!.Surge(); break;
            case "boost-eidolon": FeatEncounter.State(actor).Reinforced=false; EidolonLink.For(actor)!.Eidolon.Modifiers.RemoveModifier(FeatEncounter.State(actor).BuffId); s.Buff(EidolonLink.For(actor)!.Eidolon,"Boost Eidolon",StatType.DamageDealt,2); break;
        }
        if (result == ActionExecutionResult.Completed) runtime.Events.Log($"{actor.Name}: {ActionName}");
        return result;
    }

    /// <summary>The square Dimensional Assault lands the actor on next to <paramref name="target"/>, or null.</summary>
    internal static PF2e.Vector2Int? TeleportDestination(EncounterRuntime? runtime,ICharacter actor,ICharacter target)
    {
        var grid=runtime?.MovementPolicy.Grid;
        if (grid==null) return null;
        int range=Math.Max(1,Ungilded.Combat.MovementActions.SpeedInTiles(actor)/2);
        for (int dx=-1;dx<=target.TileWidth;dx++)
            for (int dy=-1;dy<=target.TileWidth;dy++)
            {
                var p=target.GridPosition+new PF2e.Vector2Int(dx,dy);
                if (Math.Max(Math.Abs(p.x-actor.GridPosition.x),Math.Abs(p.y-actor.GridPosition.y))<=range && grid.CanCreatureFit(p,actor.TileWidth,ignore:actor)) return p;
            }
        return null;
    }

    public static string? Restriction(ICharacter actor, BaseAction action)
    {
        bool attack=action is StrikeAction || action.Traits?.HasTraitById("attack")==true ||
            ActionIdentity.IsAny(action, ActionIds.Trip, ActionIds.Shove, ActionIds.Disarm, ActionIds.Grapple);
        if (attack && WayfarerFeature.AttacksLocked(actor)) return "A finisher prevents further attacks this turn";
        return RageRules.Restriction(actor, action);
    }

    public static void EnterRage(ICharacter actor)
    {
        RageRules.Begin(actor);
    }
}
