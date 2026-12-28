using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Reactions;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>The monk's stances and Crushing Grab.</summary>
internal static class MonkStances
{
    internal const string Tiger = "tiger-stance", Crane = "crane-stance";

    /// <summary>A Step in Tiger Stance covers 10 feet at Speed 20 or more.</summary>
    private const int LongStep = 10, LongStepSpeed = 20;

    internal static readonly IReadOnlyList<FeatActionSpec> Actions =
    [
        Stance(Tiger, "Tiger Stance", "Your Strikes are tiger claws: 1d8 slashing, agile, finesse. A critical hit also deals 1d4 persistent bleed. You can Step 10 feet."),
        Stance(Crane, "Crane Stance", "Gain +1 circumstance AC. Your only Strikes are crane wings: 1d6 bludgeoning, agile, finesse. You jump farther."),
    ];

    private static FeatActionSpec Stance(string id, string name, string description) => new(id, name, 1, description)
    {
        Traits = ["stance"],
        Allowed = (actor, _) => actor.Equipment?.WornArmorDef == null && actor.Combat is not { EnteredStanceThisTurn: true } && !StanceState.IsIn(actor, id),
        Choose = (_, runtime, actor, _) => FeatActions.Ready(() => StanceRules.EnterStance(runtime, actor, id)),
        Badge = actor => StanceState.IsIn(actor, id) ? "Active" : "",
        Autobattle = actor => StanceState.Active(actor) == null,
    };

    /// <summary>How far the creature can Step, in feet.</summary>
    internal static int StepFeet(ICharacter actor)
        => StanceState.IsIn(actor, Tiger) && StatsCalculator.GetEffectiveSpeed(actor) >= LongStepSpeed ? LongStep : PF2eRules.FeetPerTile;
}

/// <summary>A monk stance with its own unarmed attack. The attack keeps the runes on the monk's fist.</summary>
public abstract class MonkStanceFeat(string id, WeaponDefinition attack) : CharacterFeature, IStanceWeapon
{
    private readonly WeaponInstance _attack = new(attack);

    public string StanceId => id;
    public abstract bool Exclusive { get; }

    public WeaponInstance GetWeapon(ICharacter monk)
    {
        if ((monk.Equipment?.MainHandWeapon ?? monk.Equipment?.UnarmedAttack) is not { } fist || fist.WeaponDef.Category != WeaponCategory.Unarmed) return _attack;
        (_attack.PotencyBonus, _attack.Striking) = (fist.PotencyBonus, fist.Striking);
        if (_attack.PropertyRunes.SequenceEqual(fist.PropertyRunes)) return _attack;
        _attack.PropertyRunes.Clear(); _attack.PropertyRunes.AddRange(fist.PropertyRunes);
        return _attack;
    }

    /// <summary>Agile, finesse and unarmed, as every monk stance attack is. A monk's unarmed attacks can be lethal at no penalty.</summary>
    protected static WeaponDefinition Attack(string itemId, string name, int die, DamageType type) => new()
    {
        ItemId = itemId, ItemName = name, DamageDice = new DiceFormula(1, die, 0), DamageType = type, Category = WeaponCategory.Unarmed, Group = WeaponGroup.Brawling,
        Traits = new TraitCollection(new[] { "agile", "finesse", "unarmed" }.Select(trait => new TraitDefinition
            { TraitId = trait, DisplayName = char.ToUpperInvariant(trait[0]) + trait[1..] }).ToArray()),
    };
}

public sealed class TigerStanceFeat() : MonkStanceFeat(MonkStances.Tiger, Attack("tiger-claw", "Tiger Claw", 8, DamageType.Slashing)), IRuleEventHandler<OnHitContext>
{
    private static readonly DiceFormula Bleed = new(1, 4, 0);
    private ICharacter? _owner;
    public override bool Exclusive => false;

    public override void OnGranted(ICharacter monk, RuleEventBus bus) { _owner = monk; bus.Subscribe<OnHitContext>(this, RuleEventPriority.Normal); }
    public override void OnRevoked(ICharacter monk, RuleEventBus bus) { bus.Unsubscribe<OnHitContext>(this); _owner = null; }

    public void HandleEvent(OnHitContext hit)
    {
        if (_owner == null || hit.Attacker != _owner || !hit.IsCritical || hit.Weapon == null || hit.Weapon != StanceWeaponRules.GetWeapon(_owner)
            || !StanceState.IsIn(_owner, StanceId) || hit.DamageResult?.TotalDamage <= 0) return;
        hit.Target.Conditions?.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.PersistentDamage), source: _owner,
            persistentDamage: new PersistentDamageData { DamageDice = Bleed, DamageType = DamageType.Bleed });
    }
}

public sealed class CraneStanceFeat() : MonkStanceFeat(MonkStances.Crane, Attack("crane-wing", "Crane Wing", 6, DamageType.Bludgeoning)), IRuleEventHandler<LeapDistanceContext>
{
    private const int EasierJump = 5, FartherLeap = 5, HigherLeap = 2;
    private readonly Guid _guard = Guid.NewGuid();
    private ICharacter? _owner;
    public override bool Exclusive => true;

    public override void OnGranted(ICharacter monk, RuleEventBus bus)
    {
        _owner = monk;
        bus.Subscribe<LeapDistanceContext>(this, RuleEventPriority.Normal);
        monk.Modifiers?.AddModifier(new ConditionModifier { Source = "Crane Stance", SourceInstanceId = _guard, TargetStat = StatType.AC, Type = ModifierType.Circumstance, Value = 1,
            AppliesInContext = _ => StanceState.IsIn(monk, StanceId) });
    }

    public override void OnRevoked(ICharacter monk, RuleEventBus bus)
    {
        bus.Unsubscribe<LeapDistanceContext>(this); monk.Modifiers?.RemoveModifier(_guard); _owner = null;
    }

    public void HandleEvent(LeapDistanceContext jump)
    {
        if (jump.Actor != _owner || !StanceState.IsIn(_owner, StanceId)) return;
        jump.LongJumpDC -= EasierJump; jump.HighJumpDC -= EasierJump;
        jump.HorizontalLeapFeet += FartherLeap; jump.VerticalLeapFeet += HigherLeap;
    }
}

/// <summary>Crushing Grab: a successful Grapple deals bludgeoning damage equal to the Strength modifier.</summary>
public sealed class CrushingGrabFeat : EncounterBoundFeature, IGrappleFollowUp
{
    public void Grappled(ICharacter actor, ICharacter target, DegreeOfSuccess degree)
    {
        int damage = (actor.Stats.Strength - 10) / 2;
        if (degree < DegreeOfSuccess.Success || damage <= 0 || target.Health?.IsAlive != true) return;
        var runtime = Owner(actor);
        runtime.Start(() => runtime.Reactions.DeliverDamage(actor, target, new DamageResult { TotalDamage = damage, DamageType = DamageType.Bludgeoning,
            DamageLabel = "Crushing Grab", Source = actor, Cause = DamageCause.Feature }));
    }
}
