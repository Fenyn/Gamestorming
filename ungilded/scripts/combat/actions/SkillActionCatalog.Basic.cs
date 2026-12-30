using System;
using System.Linq;
using Ungilded.Rules;
using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    private static SkillActionDefinition[] BasicDefinitions() => new[]
    {
        new SkillActionDefinition
        {
            Id = "ready", Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new ReadyAction(), NoTargetReason = _ => "Requires your turn",
        },
        new SkillActionDefinition
        {
            Id = "shield-strike", Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new ShieldStrikeAction(), RangeTiles = _ => 1,
            ShowWhen = ShieldWeaponRules.CanStrike,
            TargetFilter = (_, actor) => target => new ShieldStrikeAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy within shield reach",
        },
        new SkillActionDefinition
        {
            Id = "release-weapon", Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new ReleaseWeaponAction(), ShowWhen = actor => new ReleaseWeaponAction().CanPerform(actor),
            NoTargetReason = _ => "No held weapon",
        },
        new SkillActionDefinition
        {
            Id = "throw-weapon", Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new ThrowWeaponAction(),
            ShowWhen = actor => ThrowWeaponAction.GetWeapons(actor).Count > 0,
            RangeTiles = actor => ThrowWeaponAction.GetWeapons(actor).Select(weapon => WeaponRangeRules.RangeTiles(actor, weapon, true)).DefaultIfEmpty(0).Max(),
            TargetFilter = (_, actor) => target => new ThrowWeaponAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy in thrown weapon range",
        },
        new SkillActionDefinition
        {
            Id = "pick-up-released-weapon", Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new RecoverReleasedWeaponAction(),
            ShowWhen = actor => new RecoverReleasedWeaponAction().CanPerform(actor),
            NoTargetReason = _ => "No item in your space, or no free hand",
        },
        new SkillActionDefinition
        {
            Id = "remove-lodged-weapon", Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile, TargetsAny = true,
            Factory = () => new RecoverReleasedWeaponAction(true), RangeTiles = _ => 1,
            ShowWhen = actor => new RecoverReleasedWeaponAction(true).CanPerform(actor),
            TargetFilter = (_, actor) => target => new RecoverReleasedWeaponAction(true).CanPerform(actor, target),
            NoTargetReason = _ => "No adjacent lodged weapon, or no free hand",
        },
        new SkillActionDefinition
        {
            Id = "stand", SignaturePriority = 1,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new StandAction(),
            ShowWhen = actor => actor.Conditions?.HasCondition(Condition.Prone) == true,
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = "escape", SignaturePriority = 2,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new EscapeAction { Description = "Break free of a grab or restraint." },
            ShowWhen = actor => actor.Conditions?.HasCondition(Condition.Grabbed) == true
                || actor.Conditions?.HasCondition(Condition.Restrained) == true || WebBindingRules.Escapable(actor) != null,
            // escape.json: "Choose one creature, object, spell effect, hazard, or other impediment imposing any of
            // those conditions on you." With two or more creatures holding the hero, the player picks one on the board.
            PickTargetWhen = actor => EscapeHolders(actor).Count > 1,
            RangeTiles = _ => AnyRange, TargetsAny = true,
            TargetFilter = (_, actor) => { var holders = EscapeHolders(actor); return holders.Contains; },
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = "cut-free", SignaturePriority = 2,
            Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile, TargetsAny = true,
            Factory = () => new CutFreeAction(), RangeTiles = _ => AnyRange,
            ShowWhen = actor => new CutFreeAction().CanPerform(actor),
            HoverFacts = CutFreeFacts,
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = EatFoodAction.Id, SignaturePriority = 2, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new EatFoodAction(), ShowWhen = actor => DruidFood.Holder(actor) != null,
            NoTargetReason = _ => "You are at full HP",
        },
        new SkillActionDefinition
        {
            Id = "strike-object", SignaturePriority = 2,
            Kind = TargetingKind.SingleAny, Mode = SkillExecutionMode.Tile, TargetsAny = true,
            Factory = () => new StrikeObjectAction(), RangeTiles = _ => AnyRange,
            ShowWhen = actor => new StrikeObjectAction().CanPerform(actor),
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = "end-take-cover",
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new EndTakeCoverAction(),
            ShowWhen = TakeCoverAction.HasTakenCover,
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = "hide",
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new HideAction(),
            ShowWhen = actor => HideAction.Eligible(actor).Count > 0,
            HoverFacts = HideFacts,
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = "trip",
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new TripAction
            {
                ActionName = "Trip", ActionCostCount = 1,
                RequiresTarget = true, TargetMode = TargetMode.Enemies
            },
            RangeTiles = _ => 1,
            NoTargetReason = _ => "No adjacent foe",
        },
        new SkillActionDefinition
        {
            Id = "disarm", Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new DisarmAction(),
            RangeTiles = actor => new DisarmAction().GetReachInTiles(actor),
            TargetFilter = (_, actor) => target => new DisarmAction().CanPerform(actor, target),
            NoTargetReason = _ => "Requires trained Athletics, a free hand or Disarm weapon, and a weapon to disarm",
        },
        new SkillActionDefinition
        {
            Id = "demoralize",
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.Tile,
            LegacyActionType = typeof(DemoralizeAction),
            Factory = () => new DemoralizeAction
            {
                ActionName = "Demoralize", ActionCostCount = 1,
                RequiresTarget = true, TargetMode = TargetMode.Enemies
            },
            RangeTiles = _ => 6, // 30 ft
            NoTargetReason = _ => "No foes within 30 ft",
        },
        new SkillActionDefinition
        {
            Id = "pick-up", SignaturePriority = 3,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new PickUpAction(),
            ShowWhen = PickUpAction.HasDroppedItems,
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            // unconscious.json: "Someone shakes you awake with an Interact action."
            Id = WakeAction.Id, SignaturePriority = 4,
            Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile, TargetsEnemies = false, TargetsAny = true,
            Factory = () => new WakeAction(), RangeTiles = _ => 1,
            ShowWhen = actor => Sleepers(actor).Any(),
            TargetFilter = (_, actor) => target => new WakeAction().CanPerform(actor, target),
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            // sewer-ooze.json: "A creature can spend an Interact action to clean someone off."
            Id = CleanOffAction.Id, SignaturePriority = 5,
            Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile, TargetsEnemies = false,
            Factory = () => new CleanOffAction(), RangeTiles = _ => 1,
            ShowWhen = actor => Soiled(actor).Any(),
            TargetFilter = (_, actor) => target => new CleanOffAction().CanPerform(actor, target),
            HoverFacts = SoiledFacts,
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = ApplyAntiparalysisSalveAction.Id, SignaturePriority = 6,
            Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile, TargetsEnemies = false,
            Factory = () => new ApplyAntiparalysisSalveAction(), RangeTiles = _ => 1,
            ShowWhen = actor => AntiparalysisSalve.Carried(actor) > 0,
            TargetFilter = (_, _) => AntiparalysisSalve.CanHelp,
            HoverFacts = actor => $"Carried: {AntiparalysisSalve.Carried(actor)}.",
            NoTargetReason = _ => "No petrified or paralyzed ally within 5 ft",
        },
        new SkillActionDefinition
        {
            Id = "quick-vial", SignaturePriority = 15,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new QuickAlchemyAction
            {
                RuntimeMode = QuickAlchemyMode.QuickVial,
                Description = "Create a versatile vial at no cost. It works only as a bomb and is gone at the end of your turn.",
            },
            ShowWhen = actor => actor.Features?.GetFeatureById(PF2e.Classes.AlchemistClass.QuickAlchemyFeatureId) != null,
            NoTargetReason = _ => "",
        },
        new SkillActionDefinition
        {
            Id = "administer-first-aid",
            Kind = TargetingKind.SingleAlly,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new AdministerFirstAidAction(),
            ShowWhen = actor => SkillCalculator.GetProficiency(actor, Skill.Medicine) >= ProficiencyLevel.Trained,
            RangeTiles = _ => 1,
            TargetsEnemies = false,
            // The ailment decides the target; the action cost is the chip's own gate.
            TargetFilter = (_, _) => t => new AdministerFirstAidAction().ResolveMode(t) != AdministerFirstAidAction.FirstAidMode.Auto,
            NoTargetReason = _ => "No dying or bleeding ally within reach",
        },
        new SkillActionDefinition
        {
            Id = "battle-medicine",
            SignaturePriority = 20,
            Kind = TargetingKind.SingleAlly,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new BattleMedicineAction
            {
                ActionName = "Battle Medicine", ActionCostCount = 1,
                RequiresTarget = true, TargetMode = TargetMode.Allies, CanTargetSelf = true
            },
            // The feat grants the action, and it needs a healer's toolkit in hand (battle-medicine.json).
            ShowWhen = actor => actor.Features?.HasFeature<BattleMedicineFeature>() == true && HealersToolkit.Carries(actor),
            RangeTiles = _ => 1,
            TargetsEnemies = false,
            TargetFilter = (_, actor) => t => !BattleMedicineAction.IsImmune(actor.UniqueId, t.UniqueId),
            NoTargetReason = actor => CombatantQuery.AnyTargetInRange(CombatantQuery.RegistryOf(actor), actor, 1, enemies: false)
                ? "Everyone in reach already treated"
                : "No ally within reach",
        },
        new SkillActionDefinition
        {
            Id = "recall-knowledge",
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new RecallKnowledgeAction
            {
                ActionName = "Recall Knowledge", ActionCostCount = 1,
                RequiresTarget = true, TargetMode = TargetMode.Enemies,
                Description = "Reveals the next unknown field of the creature's bestiary page, or two on a "
                    + "critical success. The skill depends on the creature's type, and each character gets "
                    + "one attempt per species each fight.",
            },
            // No range: any foe the actor perceives (RecallKnowledgeAction.IsPerceivedBy). RAW gives
            // each character ONE attempt per creature per encounter, and knowledge is per-SPECIES
            // here, so a foe whose species this actor already studied this fight drops out of the
            // target set. With every species studied the plan is empty, which greys the chip out.
            RangeTiles = _ => AnyRange,
            TargetFilter = (skills, actor) => t =>
            {
                if (!RecallKnowledgeAction.IsPerceivedBy(actor, t)) return false;
                string? creatureId = t.CreatureStats?.KnowledgeId;
                return string.IsNullOrEmpty(creatureId)
                    || skills.HasRecallAttempted?.Invoke(actor.UniqueId, creatureId!) != true;
            },
            NoTargetReason = actor => CombatantQuery.ScanCombatants(CombatantQuery.RegistryOf(actor), actor, enemies: true,
                    t => RecallKnowledgeAction.IsPerceivedBy(actor, t)).Any()
                ? "Every perceived species studied this fight"
                : "No perceived foes",
        },
        new SkillActionDefinition
        {
            Id = "shove",
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new ShoveAction(),
            RangeTiles = _ => 1, // Athletics maneuver — adjacent foe.
            NoTargetReason = _ => "No adjacent foe",
        },
        new SkillActionDefinition
        {
            Id = "tumble-through",
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new TumbleThroughAction(),
            // Adjacent foe with a legal exit tile — the tile continuing the actor->foe straight line,
            // one full footprint beyond. Simplification: only that single collinear exit is considered
            // (matches TumbleThroughAction.ComputeExitPosition); diagonal re-routes are not offered.
            // If that exit is off-grid/blocked/occupied the foe is not a legal target.
            RangeTiles = _ => 1,
            TargetFilter = (skills, actor) => t => skills.HasValidTumbleExit(actor, t),
            NoTargetReason = _ => "No adjacent foe with an open exit tile",
        },
        new SkillActionDefinition
        {
            Id = "seek",
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new SeekAction(),
            RangeTiles = _ => 12,
            // Detection is per observer: a foe one hero found can still be hidden from another.
            TargetFilter = (_, actor) => t => DetectionRules.StateOf(actor, t) > DetectionState.Observed
                || PF2e.Utilities.DisguiseRules.Current(t) != null && PF2e.Utilities.ObservationRules.CanSee(actor, t),
            NoTargetReason = _ => "No hidden, undetected, or disguised foes in range",
        },
        new SkillActionDefinition
        {
            Id = "parry",
            Kind = TargetingKind.SelfArea,
            Mode = SkillExecutionMode.Self,
            Factory = () => new ParryAction(),
            NoTargetReason = _ => "No valid targets in range",
        },
        new SkillActionDefinition
        {
            Id = "reload",
            Kind = TargetingKind.SelfArea,
            Mode = SkillExecutionMode.Self,
            Factory = () => new ReloadAction(),
            ShowWhen = ReloadAction.HeldNeedsLoading,
            HoverFacts = actor => ReloadAction.HeldLoader(actor) is { } weapon ? ConditionMarks.ReloadsLeft(weapon) : "",
            NoTargetReason = _ => "",
        },
    };

    /// <summary>The creatures beside <paramref name="actor"/>, of either side, that it can shake awake now.</summary>
    internal static IEnumerable<ICharacter> Sleepers(ICharacter actor)
    {
        var registry = CombatantQuery.RegistryOf(actor);
        var wake = new WakeAction();
        return CombatantQuery.TargetsInRange(registry, actor, 1, enemies: false)
            .Concat(CombatantQuery.TargetsInRange(registry, actor, 1, enemies: true))
            .Where(creature => wake.CanPerform(actor, creature));
    }

    /// <summary><paramref name="actor"/> and the allies beside it with filth on them.</summary>
    internal static IEnumerable<ICharacter> Soiled(ICharacter actor)
        => CombatantQuery.TargetsInRange(CombatantQuery.RegistryOf(actor), actor, 1, enemies: false).Append(actor).Distinct()
            .Where(creature => CleanOffRules.CanBeCleaned(creature));

    internal static string SoiledFacts(ICharacter actor)
        => string.Join("\n", Soiled(actor).Select(creature => CleanOffRules.IsFanBolt(creature)
            ? $"{creature.Name}: -{CleanOffRules.PenaltyFeet(creature)} ft swim Speed. Athletics DC {CleanOffRules.FanBoltDC}."
            : $"{creature.Name}: -{CleanOffRules.PenaltyFeet(creature)} ft Speed."));

    /// <summary>Each tongue or strand the actor can cut and the damage one hit has to deal.</summary>
    internal static string CutFreeFacts(ICharacter actor)
        => string.Join("\n", (CombatantQuery.RegistryOf(actor)?.All ?? Enumerable.Empty<ICharacter>()).Where(held => LimbRules.CanCutFree(actor, held))
            .SelectMany(held => LimbRules.LimbsOn(held).Select(limb => $"{limb.Holder.Name}'s {limb.Limb} on {held.Name}: {limb.Damage} slashing damage.")).Distinct());

    /// <summary>The creatures whose grab or restraint holds <paramref name="actor"/>, each once.</summary>
    internal static HashSet<ICharacter> EscapeHolders(ICharacter actor)
        => EscapeAction.Impediments(actor).Select(impediment => impediment.Creature).OfType<ICharacter>().ToHashSet();

    /// <summary>Hide's tooltip facts: the actor's Stealth bonus, then each observer it rolls against
    /// and why (cover adds its circumstance bonus to the check). An observer's Perception DC joins
    /// its line once the journal reveals its Perception.</summary>
    internal static string HideFacts(ICharacter actor)
    {
        var observers = HideAction.Eligible(actor);
        if (observers.Count == 0) return "";
        int stealth = SkillCalculator.CalculateSkillBonus(actor, Skill.Stealth);
        var hide = new HideAction();
        var lines = observers.Select(observer => StealthRules.CoverAt(observer, actor, actor.GridPosition) switch
        {
            >= CoverLevel.Greater => $"{observer.Name}: greater cover, +4 to the check.",
            >= CoverLevel.Standard => $"{observer.Name}: standard cover, +2 to the check.",
            _ => $"{observer.Name}: concealed, no bonus.",
        } + (BestiaryGate.Known(BestiaryGate.KnowledgeOf(actor), observer, CreatureKnowledgeField.Perception)
            ? $" Perception DC {PerceptionCheckRules.CalculateDC(observer, actor, hide)}." : ""));
        return $"Stealth {stealth:+0;-0;0}.\n" + string.Join("\n", lines);
    }
}
