using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;

namespace Ungilded.Content;

/// <summary>One number that a change of gear moves.</summary>
/// <param name="Better">Null when neither side is better, as between two names.</param>
public sealed record GearChange(string Label, string Was, string Now, bool? Better);

/// <summary>What a hero's worn gear comes to, from the engine.</summary>
public sealed record GearReading(string Weapon, string Shield, int Ac, int Attack, string Damage, double Average, int Speed, int Penalty, int Raised, int ShieldHp)
{
    private const string None = "None";

    /// <summary>The numbers that are always on the page. Their labels match <see cref="Changes"/>.</summary>
    public IReadOnlyList<(string Label, string Value)> Main => new[]
        { ("AC", $"{Ac}"), ("Attack", Signed(Attack)), ("Damage", Damage), ("Speed", Feet(Speed)) };

    public static GearReading Of(ICharacter hero)
    {
        var weapon = FieldGear.Striking(hero);
        var shield = hero.Equipment.EquippedShield;
        string damage = FieldGear.Damage(hero, weapon);
        return new(weapon.ItemName, shield?.ItemName ?? None, StatsCalculator.CalculateAC(hero),
            WeaponAttackCalculator.CalculateAttackBonus(hero, weapon), damage,
            DiceFormula.TryParse(damage, out var dice) ? (dice.GetMinimum() + dice.GetMaximum()) / 2.0 : 0,
            StatsCalculator.GetEffectiveSpeed(hero), StatsCalculator.GetArmorCheckPenalty(hero), shield?.ACBonus ?? 0, shield?.MaxHP ?? 0);
    }

    public static IEnumerable<GearChange> Changes(GearReading a, GearReading b, GearSlot slot)
    {
        if (a.Ac != b.Ac) yield return new("AC", $"{a.Ac}", $"{b.Ac}", b.Ac > a.Ac);
        if (a.Attack != b.Attack) yield return new("Attack", Signed(a.Attack), Signed(b.Attack), b.Attack > a.Attack);
        if (a.Damage != b.Damage) yield return new("Damage", a.Damage, b.Damage, a.Average == b.Average ? null : b.Average > a.Average);
        if (a.Speed != b.Speed) yield return new("Speed", Feet(a.Speed), Feet(b.Speed), b.Speed > a.Speed);
        if (slot == GearSlot.Shield && a.Raised != b.Raised) yield return new("Raised", Signed(a.Raised), Signed(b.Raised), b.Raised > a.Raised);
        if (slot == GearSlot.Shield && a.ShieldHp != b.ShieldHp) yield return new("Shield HP", $"{a.ShieldHp}", $"{b.ShieldHp}", b.ShieldHp > a.ShieldHp);
        if (a.Penalty != b.Penalty) yield return new("Skill penalty", $"{a.Penalty}", $"{b.Penalty}", b.Penalty > a.Penalty);
        if (slot != GearSlot.Weapon && a.Weapon != b.Weapon) yield return new("Weapon", a.Weapon, b.Weapon, null);
        if (slot != GearSlot.Shield && a.Shield != b.Shield) yield return new("Shield", a.Shield, b.Shield, null);
    }

    public static string Signed(int value) => value.ToString("+0;-0;+0");
    private static string Feet(int speed) => $"{speed} ft";
}
