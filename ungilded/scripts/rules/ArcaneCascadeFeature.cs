using System;
using System.Linq;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>What the Arcane Cascade stance does with Laughing Shadow (Impossible Magic): extra damage and the arcane trait
/// on melee Strikes, resistance to damage from spells and a Speed bonus.</summary>
public sealed class ArcaneCascadeFeature : CharacterFeature,
    IRuleEventHandler<DamageRollContext>, IRuleEventHandler<DamageMitigationContext>, IRuleEventHandler<StrikeTraitsContext>
{
    public const string StanceId = "arcane-cascade";
    private const int SpecializationLevel = 7;
    private const int Speed = 5, UnarmoredSpeed = 10;

    private readonly Guid _speed = Guid.NewGuid();
    private ICharacter? _owner;

    public ArcaneCascadeFeature()
    {
        FeatureId = "laughing-shadow"; DisplayName = "Laughing Shadow"; Category = FeatureCategory.ClassFeature; LevelRequirement = 1;
        Description = "While in Arcane Cascade, gain +5 feet status to Speed, or +10 feet if unarmored. With a free hand, the stance adds "
            + "3 damage against an off-guard creature, or 5 with weapon specialization.";
    }

    public static bool IsActive(ICharacter magus) => Ungilded.Combat.StanceState.IsIn(magus, StanceId);

    /// <summary>The stance's extra damage and its resistance to spells.</summary>
    public static int Amount(ICharacter magus) => magus.StatProvider.Level >= SpecializationLevel ? 2 : 1;

    public override void OnGranted(ICharacter character, RuleEventBus bus)
    {
        _owner = character;
        bus.Subscribe<DamageRollContext>(this, RuleEventPriority.Bonus);
        bus.Subscribe<DamageMitigationContext>(this, RuleEventPriority.Bonus);
        bus.Subscribe<StrikeTraitsContext>(this, RuleEventPriority.Bonus);
        if (character.Conditions is not ConditionTracker tracker) return;
        tracker.OnConditionApplied += Refresh;
        tracker.OnConditionRemoved += Refresh;
    }

    public override void OnRevoked(ICharacter character, RuleEventBus bus)
    {
        bus.Unsubscribe<DamageRollContext>(this);
        bus.Unsubscribe<DamageMitigationContext>(this);
        bus.Unsubscribe<StrikeTraitsContext>(this);
        if (character.Conditions is ConditionTracker tracker)
        {
            tracker.OnConditionApplied -= Refresh;
            tracker.OnConditionRemoved -= Refresh;
        }
        character.Modifiers?.RemoveModifier(_speed);
        _owner = null;
    }

    private void Refresh(ConditionInstance changed)
    {
        if (_owner?.Modifiers == null || changed.Definition?.Condition != Condition.Stance) return;
        _owner.Modifiers.RemoveModifier(_speed);
        if (!IsActive(_owner)) return;
        bool unarmored = _owner.Equipment?.WornArmorDef is not { } armor || armor.Category == ArmorCategory.Unarmored;
        _owner.Modifiers.AddModifier(new ConditionModifier { Source = DisplayName, SourceInstanceId = _speed,
            TargetStat = StatType.Speed, Type = ModifierType.Status, Value = unarmored ? UnarmoredSpeed : Speed });
    }

    public void HandleEvent(DamageRollContext ctx)
    {
        if (_owner == null || ctx.Attacker != _owner || ctx.Target == null || !IsActive(_owner) || ctx.GetAttackType() != AttackType.Melee) return;
        int amount = Amount(_owner);
        bool shadow = _owner.Appendages?.HasFreeHand == true && ctx.TargetIsOffGuard;
        ctx.BonusDamage.Add(new BonusDamage { Source = shadow ? DisplayName : "Arcane Cascade", FlatBonus = shadow ? amount * 2 + 1 : amount,
            Type = WayfarerFeature.State(_owner).CascadeDamage, DoublesOnCrit = true });
    }

    public void HandleEvent(DamageMitigationContext ctx)
    {
        if (_owner == null || ctx.Target != _owner || ctx.DamageResult?.Cause != DamageCause.Spell || !IsActive(_owner)) return;
        ctx.DamageReduction = Math.Max(ctx.DamageReduction, Amount(_owner));
    }

    public void HandleEvent(StrikeTraitsContext ctx)
    {
        if (_owner == null || ctx.Attacker != _owner) return;
        bool melee = (ctx.Weapon ?? WeaponAttackCalculator.ResolveWeapon(_owner)).IsMelee;
        if (melee && IsActive(_owner) || ctx.SourceAction is ClassAction { Spec.Id: "spellstrike" }) ctx.AdditionalTraits.Add("arcane");
    }
}
