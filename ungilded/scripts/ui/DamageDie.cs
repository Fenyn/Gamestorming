using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using PF2e.Data;

namespace Ungilded.UI;

/// <summary>One damage or healing die as the engine rolled it.</summary>
public readonly record struct DamageDie(int Sides, int Value)
{
    private static readonly Regex Bonus = new(@"^\d+d(?<sides>\d+)[^\[]*\[(?<rolls>[\d, ]+)\]");

    private bool Drawable => Sides is 4 or 6 or 8 or 10 or 12 && Value >= 1 && Value <= Sides;

    /// <summary>The dice behind one damage instance: the weapon's or spell's, a critical's extra dice, then bonus dice.
    /// The engine keeps a bonus roll only as text ("1d6 [4]").</summary>
    public static IReadOnlyList<DamageDie> Of(DamageResult result)
    {
        var dice = Of(result.Formula, result.DiceRolls).Concat(Of(result.CritBonusFormula, result.CritBonusRolls));
        foreach (var bonus in result.BonusDamageEntries ?? new())
            if (bonus.DiceText is { } text && Bonus.Match(text) is { Success: true } match)
                dice = dice.Concat(match.Groups["rolls"].Value.Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries)
                    .Select(roll => new DamageDie(int.Parse(match.Groups["sides"].Value), int.Parse(roll))));
        return dice.Where(die => die.Drawable).ToArray();
    }

    public static IReadOnlyList<DamageDie> Of(DiceFormula? formula, IReadOnlyList<int>? rolls)
        => formula == null || rolls == null ? Array.Empty<DamageDie>()
            : rolls.Select(roll => new DamageDie(formula.DieSize, roll)).Where(die => die.Drawable).ToArray();
}
