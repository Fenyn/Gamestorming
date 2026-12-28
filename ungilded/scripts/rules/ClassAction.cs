using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.ActionSystem;
using PF2e.Actions.SkillActions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;

namespace Ungilded.Rules;

public sealed class ClassAction : BaseAction, IOpeningStrike, IOptionedAction
{
    public override bool SupportsExplicitExecutionResults => true;

    /// <summary>The first Strike of a Strike-making class action. The host previews Dimensional Assault from its
    /// landing square (<see cref="MagusActions.Landing"/>).</summary>
    public StrikeRequest? OpeningStrike(ICharacter actor, ICharacter target) => Spec.Id switch
    {
        "spellstrike" => new SpellstrikeAction { Spell = MagusActions.ChosenSpell(actor, Option), Source = this }.OpeningStrike(actor, target),
        "flurry-of-blows" => new StrikeRequest { Source = this, MapAttacks = 2 },
        "dimensional-assault" or "confident-finisher" => new StrikeRequest { Source = this },
        _ => null,
    };
    public ClassActionSpec Spec { get; }
    /// <summary>The key of the option the player chose, or null when none is chosen yet.</summary>
    public string? Option { get; private init; }
    public System.Collections.Generic.IReadOnlyList<ActionOption> Options(ICharacter actor) => ClassActionOptions.For(Spec.Id, actor);
    public BaseAction With(string key) => new ClassAction(Spec)
        { Option = key, Runtime = Runtime, ActionCostCount = key is ChampionFeats.Mercy or ChampionFeats.Security ? 2 : Spec.Cost };

    public ClassAction(ClassActionSpec spec)
    {
        Spec = spec; ActionId = spec.Id; ActionName = spec.Name; Description = spec.Description; ActionCostCount = spec.Cost;
        IsFreeAction = spec.Cost == 0; RequiresTarget = spec.Range > 0;
        TargetMode = spec.AnyTarget ? TargetMode.Any : spec.Ally ? TargetMode.Allies : TargetMode.Enemies; CanTargetSelf = spec.Ally;
        Traits = new TraitCollection();
        foreach (string trait in TraitsOf(spec.Id))
            Traits.AddTrait(new TraitDefinition { TraitId = trait, DisplayName = char.ToUpperInvariant(trait[0]) + trait[1..] });
    }

    private static string[] TraitsOf(string id) => id switch
    {
        "braggarts-boast" => ["emotion", "fear", "mental"],
        "amped-daze" => ["concentrate", "manipulate", "mental"],
        "amped-message" => ["auditory", "concentrate", "linguistic", "mental"],
        "calculate-threats" => ["mental"],
        ForbiddenThought.Id or ForbiddenThought.Amped => ["concentrate", "manipulate", "mental", "psychic"],
        ContagiousIdea.Id or ContagiousIdea.Amped => ["concentrate", "emotion", "manipulate", "mental", "psychic"],
        "hunt-prey" or "recharge-spellstrike" or "boost-eidolon" or "weapon-trance" or "lingering-composition" or "shields-of-the-spirit" => ["concentrate"],
        "exploit-vulnerability" => ["manipulate"],
        "lay-on-hands" or "life-boost" => ["healing", "manipulate", "vitality"],
        "cornucopia" => ["concentrate", "healing", "manipulate", "plant", "vitality"],
        "chalice" => ["magical", "manipulate"],
        "courageous-anthem" => ["concentrate", "emotion", "mental"],
        "clinging-ice" => ["cold", "concentrate", "manipulate"],
        "veil-of-dreams" => ["concentrate", "manipulate", "mental"],
        "needle-of-vengeance" => ["concentrate", "manipulate", "mental"],
        "blood-ward" or "elemental-betrayal" => ["concentrate", "manipulate"],
        "arcane-cascade" => ["concentrate", "stance"],
        "dimensional-assault" => ["concentrate", "teleportation"],
        "evolution-surge" => ["concentrate", "manipulate", "morph"],
        "manifest-eidolon" => ["concentrate", "manipulate", "teleportation", "primal"],
        "act-together" or "act-together-arc" => ["tandem"],
        "primal-roar" => ["auditory", EidolonLink.EidolonTraitId],
        "eidolon-strike" or "eidolon-jab" or "advanced-weaponry" or "beasts-charge" or "eidolon-advance" => [EidolonLink.EidolonTraitId],
        _ => [],
    };

    public override bool CanPerform(ICharacter actor, ICharacter target = null!)
    {
        actor = EidolonLink.MasterOf(actor) ?? actor;
        if (WayfarerFeature.Find(actor)?.Class != Spec.Class || !base.CanPerform(actor,target)) return false;
        if (Spec.Focus > 0 && actor.Spellcasting?.HasFocusPoints != true) return false;
        if (ClassActions.GrantedBy(Spec.Id) is { } feature && !Ungilded.Presets.RosterFeats.Has(actor, feature)) return false;
        if (target != null)
        {
            if (target.Health?.IsDead != false || !Spec.AnyTarget && Spec.Ally != (target.TeamId == actor.TeamId)) return false;
            if (actor != target && !ReachRules.IsWithinReach(actor,target,SpellReach.ClassRange(actor,Spec))) return false;
        }
        var s = WayfarerFeature.State(actor);
        return Spec.Id switch
        {
            "spellstrike" => s.SpellstrikeReady && MagusActions.CanSpellstrike(actor, target, Option),
            "recharge-spellstrike" => !s.SpellstrikeReady,
            "arcane-cascade" => !ArcaneCascadeFeature.IsActive(actor) && !actor.Combat.EnteredStanceThisTurn,
            "dimensional-assault" => target == null || MagusActions.Landing(RuntimeFor(actor),actor,target).HasValue,
            "act-together" => EidolonLink.For(actor) is { CanAct: true } tandem && tandem.Companion.CanActTogether,
            "act-together-arc" => !s.ActTogetherUsed && EidolonLink.For(actor)?.CanActTogether(target) == true,
            "eidolon-strike" or "eidolon-jab" or "advanced-weaponry" => EidolonLink.For(actor)?.CanStrike(target) == true,
            "beasts-charge" => EidolonLink.For(actor) is { CanAct: true } link && (target == null || link.ChargeSquare(target).HasValue),
            "evolution-surge" => EidolonLink.For(actor)?.CanSurge(Option) == true,
            "eidolon-advance" or "boost-eidolon" or "primal-roar" => EidolonLink.For(actor)?.CanAct == true,
            "manifest-eidolon" => EidolonLink.For(actor)?.CanManifest == true,
            "lingering-composition" => !s.LingeringUsed,
            "weapon-trance" => !s.WeaponTrance,
            "rage" => !s.Raging,
            "flurry-of-blows" => !actor.Combat.UsedFlourishThisTurn,
            "hunt-prey" => target == null || s.Prey != target,
            "exploit-vulnerability" => !s.ExploitUsed,
            _ when ClassMagic.IsHex(Spec.Id) => !s.HexUsed && ClassMagic.CanHex(actor, target, Spec.Id, Option),
            "chalice" => !s.ChaliceUsed,
            "lay-on-hands" => target == null || ChampionActions.CanTouch(actor, target)
                && (Option != ChampionFeats.Mercy || ChampionFeats.Afflicting(actor, target).Count > 0),
            "shields-of-the-spirit" => ChampionActions.CanShield(actor)
                && (Option != ChampionFeats.Security || ChampionActions.Shieldable(actor).Count > 0),
            "amped-message" => PsychicActions.CanMessage(actor, target, Option),
            "calculate-threats" => s.PsycheTurns > 0,
            ForbiddenThought.Id or ForbiddenThought.Amped => ForbiddenThought.CanLock(target, Option),
            ContagiousIdea.Id or ContagiousIdea.Amped => ContagiousIdea.CanPlant(actor, target, Option),
            "unleash-psyche" => s.CastLastTurn && s.PsycheTurns == 0 && s.PsycheRecovery == 0 && !actor.Combat.HasActedThisTurn
                && actor.Conditions?.HasCondition(Condition.Stupefied) != true,
            "confident-finisher" => SwashbucklerFeats.CanFinish(actor),
            _ => true,
        };
    }

    /// <summary>Studious Spells: Arcane Cascade is a free action right after a studious spell.</summary>
    public override ActionCost GetEffectiveCost(ICharacter actor)
        => Spec.Id == "arcane-cascade" && StudiousSpells.JustCast(actor) ? ActionCost.Free : base.GetEffectiveCost(actor);

    public override void Execute(ICharacter actor, ICharacter target = null!) => RequireRuntime(actor).Lifetime.Track(ExecuteAsync(actor,target));
    public override async Task ExecuteAsync(ICharacter actor, ICharacter target = null!)
        => await ExecuteWithResultAsync(actor, target);

    public override async Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
    {
        if (actor == null || !CanPerform(actor,target) || (RequiresTarget && target == null)) return ActionExecutionResult.Rejected;
        actor = EidolonLink.MasterOf(actor) ?? actor;
        if (Option == null && Options(actor) is { Count: > 0 } options)
        {
            var picked = options.Count == 1 ? options[0] : await ChooseOption(actor, options);
            return picked == null ? ActionExecutionResult.Rejected : await With(picked.Key).ExecuteWithResultAsync(actor, target);
        }
        var s = WayfarerFeature.State(actor);
        if (Spec.Id == "spellstrike") return await MagusActions.Spellstrike(RequireRuntime(actor), actor, target, this);
        PF2e.Vector2Int? landing = null;
        if (Spec.Id == "dimensional-assault" && (landing = await MagusActions.PickLanding(RequireRuntime(actor), actor, target)) == null)
            return ActionExecutionResult.Rejected;
        // Putting it away again is no use of the action, so it reports no use.
        if (Spec.Id == "act-together") return EidolonLink.For(actor)!.ToggleTandem() ? ActionExecutionResult.Completed : ActionExecutionResult.Rejected;
        if (Spec.Id == "beasts-charge" && (landing = await EidolonLink.For(actor)!.PickChargeSquare(RequireRuntime(actor), target)) == null)
            return ActionExecutionResult.Rejected;
        if (Spec.Id == "manifest-eidolon")
        {
            (bool goes, landing) = await EidolonLink.For(actor)!.PickManifestSquare(RequireRuntime(actor));
            if (!goes) return ActionExecutionResult.Rejected;
        }
        if (ClassMagic.Build(Spec, actor, Option) is { } spell)
        {
            spell.Runtime = RuntimeFor(actor);
            var spellResult = await spell.ExecuteWithResultAsync(actor,target);
            if (ClassMagic.IsHex(Spec.Id) && spellResult != ActionExecutionResult.Rejected) s.HexUsed = true;
            if (ClassMagic.IsHex(Spec.Id) && spellResult == ActionExecutionResult.Completed) FreezingRime.Offer(actor);
            if (Spec.Id == "force-fang" && spellResult == ActionExecutionResult.Completed) s.SpellstrikeReady = true;
            return spellResult;
        }
        if (Spec.Id == "braggarts-boast")
        {
            return await new PF2e.Actions.SkillActions.DemoralizeAction { ActionName = "Demoralize", ActionCostCount = 1, Runtime = RuntimeFor(actor) }
                .ExecuteWithResultAsync(actor,target);
        }
        if (Spec.Id == "eidolon-advance") return await EidolonLink.For(actor)!.Advance(target);
        var runtime = RequireRuntime(actor);
        ClassActionBody? body = null;
        if (ClassActionBodies.Has(Spec.Id) && (body = await ClassActionBodies.Choose(this, runtime, actor, target)) == null) return ActionExecutionResult.Rejected;
        var commitment = CommitCost(actor);
        if (commitment == ActionCommitResult.Rejected) return ActionExecutionResult.Rejected;
        if (commitment == ActionCommitResult.Disrupted) return ActionExecutionResult.Disrupted;
        var result = ActionExecutionResult.Completed;
        if (Spec.Focus > 0) actor.Spellcasting.ConsumeFocusPoint();
        if (!await CheckManipulateReactionAsync(actor)) return ActionExecutionResult.Disrupted;
        if (body != null)
        {
            result = await body(runtime);
            if (result == ActionExecutionResult.Completed) runtime.Events.Log($"{actor.Name}: {ActionName}");
            return result;
        }
        int level = actor.StatProvider.Level, rank = (level + 1) / 2;
        switch (Spec.Id)
        {
            case "rage": EnterRage(actor); break;
            case "life-boost": s.HexUsed = true; s.Regeneration.Add(new(target,2*rank,4)); FreezingRime.Offer(actor); break;
            case "hunt-prey": s.Prey = target; break;
            case "weapon-trance":
                s.WeaponTrance = true; s.TranceUntil = s.Turns+10;
                actor.Stats.CharacterClass.MartialWeaponProficiency = actor.Stats.CharacterClass.SimpleWeaponProficiency;
                break;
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
            case "dimensional-assault": result = await MagusActions.DimensionalAssault(runtime,actor,target,this,landing!.Value); break;
            case "recharge-spellstrike": s.SpellstrikeReady = true; break;
            case "arcane-cascade": result = MagusActions.ArcaneCascade(runtime,actor,Option); break;
            case "act-together-arc":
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
            case "eidolon-strike": case "eidolon-jab": case "advanced-weaponry":
                result = await EidolonLink.For(actor)!.Strike(target,this);
                if (result == ActionExecutionResult.Rejected) result = ActionExecutionResult.Disrupted;
                break;
            case "beasts-charge":
                result = await EidolonLink.For(actor)!.Charge(target,this,landing!.Value);
                if (result == ActionExecutionResult.Rejected) result = ActionExecutionResult.Disrupted;
                break;
            case "primal-roar": await new PrimalRoar { Runtime = runtime }.ResolveAsync(runtime,EidolonLink.For(actor)!.Eidolon); break;
            case "manifest-eidolon":
                if (!EidolonLink.For(actor)!.Manifest(landing)) result = ActionExecutionResult.Disrupted;
                break;
            case "evolution-surge":
                EidolonLink.For(actor)!.Surge(Option);
                break;
            case "boost-eidolon":
                FeatEncounter.State(actor).Reinforced=false; EidolonLink.For(actor)!.Eidolon.Modifiers.RemoveModifier(FeatEncounter.State(actor).BuffId);
                s.Buff(EidolonLink.For(actor)!.Eidolon,"Boost Eidolon",StatType.DamageDealt,2*EidolonLink.For(actor)!.DamageDice); break;
            case "confident-finisher":
                result = await SwashbucklerFeats.Finish(actor,target,this,onFailure: async _ =>
                    {
                        int damage = runtime.Random.Roll(new DiceFormula(2+(level>=5?1:0)+(level>=9?1:0),6,0)).Total/(Ungilded.Presets.RosterFeats.Has(actor,"precise-finisher")?1:2);
                        // Damage from the finisher's attack roll: Shield Block may answer it. TakeDamage fills HpBefore/HpAfter.
                        await runtime.Reactions.DeliverDamage(actor,target,new DamageResult { TotalDamage=damage,DamageType=WeaponAttackCalculator.ResolveWeapon(actor).WeaponDef.DamageType,PrecisionDamage=damage,
                            DamageLabel="Confident Finisher",Source=actor,Cause=DamageCause.Strike,UsedAttackRoll=true });
                    });
                break;
        }
        if (result == ActionExecutionResult.Completed) runtime.Events.Log($"{actor.Name}: {ActionName}");
        return result;
    }

    /// <summary>The option its actor picks from a list, or null when the player backs out.</summary>
    private async Task<ActionOption?> ChooseOption(ICharacter actor, System.Collections.Generic.IReadOnlyList<ActionOption> options)
    {
        string? pick = await RequireRuntime(actor).Choices.RequestOption(actor, ActionName, options.Select(option => option.Name).ToList());
        return options.FirstOrDefault(option => option.Name == pick);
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
