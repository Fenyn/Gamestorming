using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Rules;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    private static IReadOnlyList<SkillActionDefinition> Definitions() => BasicDefinitions().Concat(new[]
    {
        new SkillActionDefinition
        {
            Id = "double-slice", OpeningStrike = true, GrantedOnly = true, SignaturePriority = 10,
            Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new DoubleSliceAction(),
            RangeTiles = actor => Math.Min(actor.Equipment?.MainHandWeapon?.GetRangeInTiles() ?? 0,
                actor.Equipment?.OffHandAttackWeapon?.GetRangeInTiles() ?? 0),
            TargetFilter = (_, actor) => target => new DoubleSliceAction().CanPerform(actor, target),
            NoTargetReason = _ => "No foe within reach of both weapons",
        },
        new SkillActionDefinition
        {
            Id = "exacting-strike", OpeningStrike = true, GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new PF2e.Actions.ExactingStrikeAction(),
            RangeTiles = actor => WeaponAttackCalculator.ResolveWeapon(actor).GetRangeInTiles(),
            TargetFilter = (_, actor) => target => new PF2e.Actions.ExactingStrikeAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy in melee reach",
        },
        new SkillActionDefinition
        {
            Id = "snagging-strike", OpeningStrike = true, GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new PF2e.Actions.SnaggingStrikeAction(),
            RangeTiles = actor => WeaponAttackCalculator.ResolveWeapon(actor).GetRangeInTiles(),
            TargetFilter = (_, actor) => target => new PF2e.Actions.SnaggingStrikeAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy in reach, or no free hand",
        },
        new SkillActionDefinition
        {
            Id = "vicious-swing", OpeningStrike = true, GrantedOnly = true, SignaturePriority = 15,
            Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new PF2e.Actions.ViciousSwingAction(),
            RangeTiles = actor => WeaponAttackCalculator.ResolveWeapon(actor).GetRangeInTiles(),
            TargetFilter = (_, actor) => target => new PF2e.Actions.ViciousSwingAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy in melee reach",
        },
        new SkillActionDefinition
        {
            Id = "point-blank-stance", GrantedOnly = true, SignaturePriority = 30,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new PF2e.Actions.PointBlankStanceAction(),
            ShowWhen = actor => !WeaponAttackCalculator.ResolveWeapon(actor).IsMelee,
            NoTargetReason = _ => "Requires a ranged weapon",
        },
        FighterFeatDefinition("assisting-shot", () => new PF2e.Actions.AssistingShotAction(), 20),
        new SkillActionDefinition
        {
            Id = "combat-assessment", GrantedOnly = true, Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new CombatAssessmentAction(),
            RangeTiles = actor => MeleeStrikeChoiceRules.GetWeapons(actor).Select(weapon => weapon.GetRangeInTiles()).DefaultIfEmpty(0).Max(),
            TargetFilter = (_, actor) => target => new CombatAssessmentAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy in melee reach, or target is immune",
        },
        new SkillActionDefinition
        {
            Id = "agile-shield-grip", GrantedOnly = true, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new AgileShieldGripAction(), NoTargetReason = _ => "Requires a one-handed shield boss or shield spikes",
        },
        new SkillActionDefinition
        {
            Id = "everstand-stance", GrantedOnly = true, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new EverstandStanceAction(), NoTargetReason = _ => "Requires a shield and a free hand to brace it",
        },
        FighterFeatDefinition("swipe", () => new SwipeAction(), 20),
        new SkillActionDefinition
        {
            Id = "devoted-guardian", GrantedOnly = true, Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile,
            Factory = () => new DevotedGuardianAction(), RangeTiles = _ => 1, TargetsAny = true,
            TargetFilter = (_, actor) => target => new DevotedGuardianAction().CanPerform(actor, target),
            NoTargetReason = _ => "Raise a Shield immediately before guarding an adjacent creature",
        },
        FighterStrikeChoice("united-assault", () => new UnitedAssaultAction()),
        FighterStrikeChoice("everstand-strike", () => new EverstandStrikeAction()),
        FighterStrikeChoice("haft-strike", () => new HaftStrikeAction()),
        new SkillActionDefinition
        {
            Id = "knock-sense", GrantedOnly = true, Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile,
            Factory = () => new KnockSenseAction(), TargetsEnemies = false,
            RangeTiles = actor => StrikeWeaponChoiceRules.GetWeapons(actor).Select(w => w.GetRangeInTiles()).DefaultIfEmpty(0).Max(),
            TargetFilter = (_, actor) => target => new KnockSenseAction().CanPerform(actor, target),
            NoTargetReason = _ => "No confused ally within weapon range",
        },
        FighterSelfChoice("lightning-swap", () => new LightningSwapAction()),
        FighterSelfChoice("haft-striker-stance", () => new HaftStrikerStanceAction()),
        FighterSelfChoice("barreling-charge", () => new BarrelingChargeAction()),
        FighterFeatDefinition("slam-down", () => new SlamDownAction(), 20),
        FighterFeatDefinition("double-shot", () => new DoubleShotAction(), 20),
        FighterFeatDefinition("triple-shot", () => new DoubleShotAction(3), 20),
        FighterFeatDefinition("dual-handed-assault", () => new DualHandedAssaultAction(), 20),
        FighterFeatDefinition("advantageous-assault", () => new AdvantageousAssaultAction(), 20),
        FighterFeatDefinition("quick-reversal", () => new QuickReversalAction(), 20),
        new SkillActionDefinition
        {
            Id = "parting-shot", GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new PartingShotAction(),
            RangeTiles = actor => (actor.Equipment?.MainHandWeapon?.GetRangeInTiles() ?? 0) * 6 + 1,
            TargetFilter = (_, actor) => target => new PartingShotAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy in range after a legal Step",
        },
        FighterFeatDefinition("dazing-blow", () => new DazingBlowAction(), 20),
        FighterFeatDefinition("shatter-defenses", () => new ShatterDefensesAction(), 20),
        new SkillActionDefinition
        {
            Id = "revealing-stab", GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new RevealingStabAction(),
            RangeTiles = actor => RevealingStabAction.GetWeapons(actor).Select(weapon => weapon.GetRangeInTiles()).DefaultIfEmpty(0).Max(),
            TargetFilter = (_, actor) => target => new RevealingStabAction().CanPerform(actor, target),
            NoTargetReason = _ => "No enemy in reach of a piercing melee weapon",
        },
        new SkillActionDefinition
        {
            Id = "ricochet-stance", GrantedOnly = true, SignaturePriority = 30,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new RicochetStanceAction(), NoTargetReason = _ => "Requires Ricochet Stance",
        },
        new SkillActionDefinition
        {
            Id = "disarming-stance", GrantedOnly = true, SignaturePriority = 30,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new DisarmingStanceAction(),
            NoTargetReason = _ => "Requires one one-handed melee weapon and nothing else held",
        },
        FighterFeatDefinition("intimidating-strike", () => new PF2e.Actions.IntimidatingStrikeAction(), 25),
        FighterFeatDefinition("brutish-shove", () => new PF2e.Actions.BrutishShoveAction(), 20),
        FighterFeatDefinition("combat-grab", () => new PF2e.Actions.CombatGrabAction(), 20),
        FighterFeatDefinition("dragging-strike", () => new PF2e.Actions.DraggingStrikeAction(), 20),
        FighterFeatDefinition("rebounding-toss", () => new PF2e.Actions.ReboundingTossAction(), 18),
        FighterFeatDefinition("sleek-reposition", () => new PF2e.Actions.SleekRepositionAction(), 20),
        new SkillActionDefinition
        {
            Id = "twin-parry", GrantedOnly = true, SignaturePriority = 30,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new TwinParryAction(),
            NoTargetReason = _ => "Requires two melee weapons, one in each hand",
        },
        new SkillActionDefinition
        {
            Id = "dueling-parry", GrantedOnly = true, SignaturePriority = 30,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new PF2e.Actions.DuelingParryAction(),
            NoTargetReason = _ => "Requires one one-handed melee weapon and a free off hand",
        },
        new SkillActionDefinition
        {
            Id = "inspiring-marshal-stance", GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new InspiringMarshalStanceAction(),
            NoTargetReason = _ => "Cannot enter this stance yet",
        },
        new SkillActionDefinition
        {
            Id = "treat-condition", GrantedOnly = true,
            Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile,
            Factory = () => new TreatConditionAction
            {
                ActionName = "Treat Condition", ActionCostCount = 2, RequiresTarget = true,
                TargetMode = TargetMode.Allies,
            },
            RangeTiles = _ => 1, TargetsEnemies = false,
            TargetFilter = (_, actor) => target => new TreatConditionAction
                { ActionCostCount = 2, TargetMode = TargetMode.Allies }.CanPerform(actor, target),
            NoTargetReason = _ => "No ally in reach with Clumsy, Enfeebled or Sickened",
        },
        new SkillActionDefinition
        {
            Id = "lunge", OpeningStrike = true, SignaturePriority = 20,
            GrantedOnly = true,
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.Tile,
            Factory = () => new LungeAction(),
            // +5 ft of reach.
            RangeTiles = actor => WeaponAttackCalculator.ResolveWeapon(actor).GetRangeInTiles() + 1,
            NoTargetReason = _ => "No foes within extended reach",
        },
        new SkillActionDefinition
        {
            Id = "reach-spell", GrantedOnly = true, SignaturePriority = 25,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new ReachSpellAction(),
            NoTargetReason = _ => "Reach Spell is already ready",
        },
        new SkillActionDefinition
        {
            Id = "moment-of-clarity", GrantedOnly = true, SignaturePriority = 25,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new MomentOfClarityAction(), NoTargetReason = _ => "Requires Rage",
        },
        new SkillActionDefinition
        {
            Id = "scare-to-death", GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
            Factory = () => new ScareToDeathAction(), RangeTiles = _ => 6,
            TargetFilter = (_, actor) => target => new ScareToDeathAction().CanPerform(actor, target),
            NoTargetReason = _ => "No eligible target",
        },
        new SkillActionDefinition
        {
            Id = "renewed-vigor", GrantedOnly = true, SignaturePriority = 25,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new RenewedVigorAction(),
            NoTargetReason = _ => "Requires Rage",
        },
        new SkillActionDefinition
        {
            Id = "sudden-charge", OpeningStrike = true, SignaturePriority = 10,
            GrantedOnly = true,
            Kind = TargetingKind.SingleEnemy,
            Mode = SkillExecutionMode.ChargeTile,
            Factory = () => new SuddenChargeAction(),
            // The range scan is a cheap first cut; the filter keeps foes with a tile in reach that a
            // double Stride (2x Speed) can walk to.
            RangeTiles = actor =>
            {
                var weapon = WeaponAttackCalculator.ResolveWeapon(actor);
                int reach = weapon.IsMelee ? weapon.GetRangeInTiles() : 1;
                return MovementActions.SpeedInTiles(actor) * 2 + reach;
            },
            TargetFilter = (skills, actor) => skills.CreateChargeTargetFilter(actor),
            NoTargetReason = _ => "No foes within charge range",
        },
        new SkillActionDefinition
        {
            Id = "shielded-stride", SignaturePriority = 30,
            GrantedOnly = true,
            Kind = TargetingKind.SelfArea,
            Mode = SkillExecutionMode.MoveTile,
            // Never instantiated for the bar: the chip's action comes from the granting feature.
            Factory = () => new ShieldedStrideAction(),
            MoveTiles = (skills, actor, action) => ((ShieldedStrideAction)action).GetReachableTiles(actor, skills.Grid,
                ShieldedStrideAction.GetDefaultMode(actor, skills.Grid)),
            MoveTo = (skills, actor, action, dest) => ((ShieldedStrideAction)action).ExecuteToAsync(actor, skills.Grid, dest,
                ShieldedStrideAction.GetDefaultMode(actor, skills.Grid), skills.Events.Emit),
            NoTargetReason = _ => "No reachable tiles",
        },
    }).Concat(ClassActions.All.Select(spec => new SkillActionDefinition
    {
        Id = spec.Id, GrantedOnly = true,
        SignaturePriority = SignatureAbilities.Priority(spec.Id), OpeningStrike = spec.OpeningStrike,
        Kind = spec.Range == 0 ? TargetingKind.SelfArea : spec.Ally ? TargetingKind.SingleAlly : TargetingKind.SingleEnemy,
        Mode = spec.Range == 0 ? SkillExecutionMode.Self : SkillExecutionMode.Tile,
        Factory = () => spec.Id == "rage" ? new RageAction() : new ClassAction(spec), RangeTiles = spec.Range == 0 ? null : actor => SpellReach.ClassRange(actor,spec),
        TargetsEnemies = !spec.Ally,
        TargetFilter = (_, actor) => target => new ClassAction(spec).CanPerform(actor,target),
        NoTargetReason = _ => "No eligible target in range, or class resource unavailable",
    })).Concat(RosterFeatAction.Ids.Select(FeatDefinition)).Concat(RogueDefinitions()).Concat(BarbarianDefinitions()).Concat(SorcererDefinitions()).Concat(WizardDefinitions()).Concat(ClericDefinitions()).Concat(IllusionDefinitions()).Concat(LightDefinitions()).Concat(PreparedCastingDefinitions()).ToArray();

    private static SkillActionDefinition FeatDefinition(string id)
    {
        var metadata = new RosterFeatAction(id);
        return new SkillActionDefinition
        {
            Id = id, GrantedOnly = true, SignaturePriority = 25,
            Kind = metadata.Range == 0 ? TargetingKind.SelfArea : metadata.Ally ? TargetingKind.SingleAlly : TargetingKind.SingleEnemy,
            Mode = metadata.Range == 0 ? SkillExecutionMode.Self : SkillExecutionMode.Tile,
            Factory = () => new RosterFeatAction(id), RangeTiles = _ => metadata.Range,
            TargetsEnemies = !metadata.Ally,
            TargetFilter = (_, actor) => target => new RosterFeatAction(id).CanPerform(actor, target),
            NoTargetReason = _ => "No eligible feat target",
        };
    }

    private static SkillActionDefinition FighterFeatDefinition(string id, Func<BaseAction> factory, int priority) => new()
    {
        Id = id, GrantedOnly = true, OpeningStrike = true, SignaturePriority = priority,
        Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
        Factory = factory,
        RangeTiles = actor =>
        {
            var weapon = WeaponAttackCalculator.ResolveWeapon(actor);
            return weapon.GetRangeInTiles() * (weapon.IsRanged ? 6 : 1);
        },
        TargetFilter = (_, actor) => target => factory().CanPerform(actor, target),
        NoTargetReason = _ => "No eligible foe in weapon range",
    };

    private static SkillActionDefinition FighterStrikeChoice(string id, Func<BaseAction> factory) => new()
    {
        Id = id, GrantedOnly = true, Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
        Factory = factory,
        RangeTiles = actor => StrikeWeaponChoiceRules.GetWeapons(actor).Select(w => w.GetRangeInTiles()).DefaultIfEmpty(0).Max(),
        TargetFilter = (_, actor) => target => factory().CanPerform(actor, target),
        NoTargetReason = _ => "No eligible enemy within weapon range",
    };
    private static SkillActionDefinition FighterSelfChoice(string id, Func<BaseAction> factory) => new()
    {
        Id = id, GrantedOnly = true, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
        Factory = factory, NoTargetReason = _ => "Requirements are not met",
    };

}
