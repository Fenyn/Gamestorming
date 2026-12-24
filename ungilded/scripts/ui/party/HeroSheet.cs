using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>One item on the status page.</summary>
/// <param name="Detail">Damage, or a shield's HP.</param>
/// <param name="Attack">The attack bonus, or null for a shield.</param>
/// <param name="Count">How many the hero carries. Zero for gear that is held, not counted.</param>
/// <param name="Wear">A shield's HP out of its most, or null.</param>
public sealed record GearLine(string ItemId, string Name, string Detail, int? Attack = null, int Count = 0, (int Now, int Max)? Wear = null, string Hover = "");

/// <summary>What the status page shows, read from the live hero.</summary>
public sealed record HeroSheet(string ClassName, int Level, int Hp, int MaxHp, string Conditions,
    int Ac, int Fortitude, int Reflex, int Will, int Perception, IReadOnlyList<GearLine> Gear)
{
    public static HeroSheet Of(ICharacter hero) => new(
        hero.Stats?.CharacterClass?.ClassName ?? "", hero.Stats?.Level ?? 0,
        System.Math.Max(0, hero.Health.CurrentHP), hero.Health.MaxHP,
        string.Join(", ", ConditionMarks.Labels(hero)),
        StatsCalculator.CalculateAC(hero),
        StatsCalculator.CalculateSave(hero, SavingThrow.Fortitude),
        StatsCalculator.CalculateSave(hero, SavingThrow.Reflex),
        StatsCalculator.CalculateSave(hero, SavingThrow.Will),
        StatsCalculator.CalculatePerception(hero),
        GearOf(hero).ToList());

    public static string Signed(int value) => value.ToString("+0;-0;+0");

    private static IEnumerable<GearLine> GearOf(ICharacter hero)
    {
        foreach (var weapon in new[] { hero.Equipment?.MainHandWeapon, hero.Equipment?.OffHandWeapon })
            if (weapon != null)
                yield return new(weapon.WeaponDef.ItemId, weapon.ItemName, Damage(hero, weapon), WeaponAttackCalculator.CalculateAttackBonus(hero, weapon));
        if (hero.Equipment?.Shield is { HasShieldEquipped: true } shield)
            yield return new(shield.EquippedShield.ItemId, shield.EquippedShield.ItemName,
                $"{shield.CurrentShieldHP}/{shield.MaxShieldHP}", Wear: (shield.CurrentShieldHP, shield.MaxShieldHP));
        foreach (var throwing in ThrowBombAction.CreateForCarriedBombs(hero))
        {
            int count = throwing.GetBombsRemaining(hero);
            if (count > 0) yield return Bomb(hero, throwing.Bomb, count);
        }
    }

    /// <summary>The bomb rolls to hit as the weapon the engine throws. The name drops its grade, which the hover keeps.</summary>
    private static GearLine Bomb(ICharacter hero, BombDefinition bomb, int count)
    {
        string damage = bomb.HasPersistentDamage ? $"{bomb.Damage} + {bomb.PersistentDamage} persistent" : bomb.Damage.ToString();
        int attack = WeaponAttackCalculator.CalculateAttackBonus(hero, new WeaponInstance(bomb.ToWeaponDefinition()), isThrowing: true);
        return new(bomb.Id, bomb.Name.Split(" (")[0], damage, attack, count, Hover: $"{bomb.Name}: {BombActions.Describe(bomb)}");
    }

    private static string Damage(ICharacter hero, WeaponInstance weapon)
    {
        int bonus = hero.Stats == null ? 0 : WeaponAttackCalculator.GetEffectiveDamageAbilityModifier(
            hero.Stats, weapon, hero.Stats.CharacterClass, hero.Stats.Level, hero.Features);
        return weapon.GetEffectiveDamageDice() + (bonus == 0 ? "" : Signed(bonus));
    }
}
