using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;

namespace Ungilded.Content;

public enum GearSlot { Weapon, Armor, Shield }

/// <summary>Something a hero can wear in a slot, and whose bag it is in. A null <paramref name="Item"/>
/// takes off what the slot holds.</summary>
public sealed record GearChoice(ItemInstance? Item, ICharacter? Holder);

/// <summary>
/// Weapons, armor and shields outside a fight: what a hero wears, what the party's bags offer for a
/// slot, and the change. The hands and every number are the engine's. A two-handed weapon and a shield
/// put each other in the bag.
/// </summary>
public static class FieldGear
{
    private const string Unarmed = "unarmed";

    /// <summary>The order of the rows on the Equipment page: what the hands hold, then armor.</summary>
    public static readonly IReadOnlyList<GearSlot> Slots = [GearSlot.Weapon, GearSlot.Shield, GearSlot.Armor];

    public static ItemInstance? Worn(ICharacter hero, GearSlot slot) => slot switch
    {
        GearSlot.Weapon => hero.Equipment.MainHandWeapon,
        GearSlot.Armor => hero.Equipment.WornArmor,
        _ => hero.Equipment.EquippedShield,
    };

    /// <summary>What the hero Strikes with, by the rule a fight uses: the weapon in hand, or the unarmed attack.</summary>
    public static WeaponInstance Striking(ICharacter hero) => WeaponAttackCalculator.ResolveWeapon(hero);

    /// <summary>The name an item's picture goes by. The engine's plain unarmed attack has no ID.</summary>
    public static string PictureOf(ItemInstance item) =>
        string.IsNullOrEmpty(item.ItemId) && item is WeaponInstance { Category: WeaponCategory.Unarmed } ? Unarmed : item.ItemId ?? "";

    /// <summary>The hero's own spare gear for the slot, then the others', then taking off what is worn.</summary>
    public static IReadOnlyList<GearChoice> Choices(ICharacter hero, GearSlot slot, IReadOnlyList<ICharacter> party)
    {
        var choices = party.OrderByDescending(h => ReferenceEquals(h, hero))
            .SelectMany(h => h.Equipment.CarriedItems.Where(i => Fits(i, slot)).Select(i => new GearChoice(i, h))).ToList();
        if (Worn(hero, slot) != null) choices.Add(new GearChoice(null, null));
        return choices;
    }

    /// <summary>Put on <paramref name="choice"/>. What it replaces goes into the hero's own bag.</summary>
    public static void Equip(ICharacter hero, GearSlot slot, GearChoice choice)
    {
        choice.Holder?.Equipment.TakeCarriedItem(choice.Item!);
        var gear = hero.Equipment;
        switch (slot)
        {
            case GearSlot.Weapon:
                gear.StowMainHand();
                if (choice.Item is not WeaponInstance weapon) break;
                if (weapon.Hands == HandRequirement.TwoHands)
                {
                    gear.StowOffHand();
                    BagShield(hero);
                }
                Require(gear.DrawMainHand(weapon), hero, weapon);
                break;
            case GearSlot.Armor:
                if (gear.WornArmor is { } old)
                {
                    gear.RemoveArmor();
                    gear.CarryItem(old);
                }
                if (choice.Item is ArmorInstance armor) gear.EquipArmor(armor);
                break;
            default:
                BagShield(hero);
                if (choice.Item is not ShieldInstance shield) break;
                if (gear.MainHandWeapon?.Hands == HandRequirement.TwoHands) gear.StowMainHand();
                gear.StowOffHand();
                if (gear.Shield == null) gear.SetShieldManager(new ShieldManager(hero, hero.Appendages));
                Require(gear.Shield!.EquipCarriedShield(shield) && gear.DrawShield(), hero, shield);
                break;
        }
    }

    /// <summary>The numbers <paramref name="choice"/> would move. It is worn for the reading, then everything
    /// goes back where it was.</summary>
    public static IReadOnlyList<GearChange> Preview(ICharacter hero, GearSlot slot, GearChoice choice)
    {
        var was = GearReading.Of(hero);
        var kits = new[] { hero, choice.Holder }.OfType<ICharacter>().Distinct().Select(Kit.Of).ToList();
        Equip(hero, slot, choice);
        var now = GearReading.Of(hero);
        foreach (var kit in kits) kit.PutBack();
        return GearReading.Changes(was, now, slot).ToList();
    }

    public static string Damage(ICharacter hero, WeaponInstance weapon)
    {
        int bonus = hero.Stats == null ? 0 : WeaponAttackCalculator.GetEffectiveDamageAbilityModifier(
            hero.Stats, weapon, hero.Stats.CharacterClass, hero.Stats.Level, hero.Features);
        return weapon.GetEffectiveDamageDice() + (bonus == 0 ? "" : GearReading.Signed(bonus));
    }

    /// <summary>A light source is held for its light, so no slot offers it.</summary>
    private static bool Fits(ItemInstance item, GearSlot slot) => item.Light == null && slot switch
    {
        GearSlot.Weapon => item is WeaponInstance,
        GearSlot.Armor => item is ArmorInstance,
        _ => item is ShieldInstance,
    };

    private static void BagShield(ICharacter hero)
    {
        if (hero.Equipment.EquippedShield is not { } shield) return;
        hero.Equipment.StowShield(hero);
        hero.Equipment.Shield.SetEquippedShield(null);
        hero.Equipment.CarryItem(shield);
    }

    private static void Require(bool done, ICharacter hero, ItemInstance item)
    {
        if (!done) throw new InvalidOperationException($"{hero.Name} cannot hold {item.ItemName}.");
    }

    /// <summary>Everything one hero wears and carries, in order.</summary>
    private sealed record Kit(ICharacter Hero, WeaponInstance? Main, WeaponInstance? Off, ArmorInstance? Armor, ShieldInstance? Shield,
        bool ShieldInHand, IReadOnlyList<ItemInstance> Carried)
    {
        public static Kit Of(ICharacter hero)
        {
            var gear = hero.Equipment;
            return new(hero, gear.MainHandWeapon, gear.OffHandWeapon, gear.WornArmor, gear.EquippedShield, gear.IsShieldInHand, gear.CarriedItems.ToList());
        }

        public void PutBack()
        {
            var gear = Hero.Equipment;
            gear.StowMainHand();
            gear.StowOffHand();
            BagShield(Hero);
            if (!ReferenceEquals(gear.WornArmor, Armor)) gear.EquipArmor(Armor);
            if (Shield != null) Require(gear.Shield!.EquipCarriedShield(Shield) && (!ShieldInHand || gear.DrawShield()), Hero, Shield);
            if (Off != null) Require(gear.DrawOffHand(Off), Hero, Off);
            if (Main != null) Require(gear.DrawMainHand(Main), Hero, Main);
            gear.ClearCarriedItems();
            foreach (var item in Carried) gear.CarryItem(item);
        }
    }
}
