using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;

namespace Ungilded.UI;

/// <summary>The rolls and the damage in a sentence, each with the breakdown its hover shows.</summary>
public sealed partial class CombatLogSentence
{
    private static readonly Regex Bonus = new(@"([A-Za-z][A-Za-z ]*?)?\s*([+-]\d+)");

    private LogUnit RollUnit(CombatRoll roll)
    {
        int bonus = roll.Total - roll.Die;
        var ink = roll.DegreeIndex switch { 3 => LogInk.Crit, 2 => LogInk.Hit, _ => LogInk.Miss };
        string sum = $"{roll.Die} {(bonus < 0 ? '-' : '+')} {Math.Abs(bonus)} = ";
        return new LogUnit(new LogSpan("", Die: true), new LogSpan(Tied(sum)),
            new LogSpan(Tied($"{roll.Total} {roll.OutcomeWord}"), ink, true, RollTip(roll, ink)));
    }

    /// <summary>The die, then each bonus and penalty by name, then the total.</summary>
    private LogTip RollTip(CombatRoll roll, LogInk ink)
    {
        var rows = new List<(string, string)> { (roll.Die.ToString(), "d20") };
        int sum = roll.Die;
        foreach (Match part in Bonus.Matches(roll.Modifiers))
        {
            string label = part.Groups[1].Value.Trim();
            Add(int.Parse(part.Groups[2].Value), label.Length > 0 ? label : Label(roll));
        }
        foreach (var modifier in roll.Breakdown.Roll) Add(modifier.Value, modifier.Label);
        if (sum != roll.Total) Add(roll.Total - sum, "Other");
        rows.Add((roll.Total.ToString(), roll.OutcomeWord));
        return new LogTip(rows, ink);

        void Add(int value, string label)
        {
            if (value == 0) return;
            sum += value;
            rows.Add(($"{value:+0;-0}", label == "MAP" ? "Multiple attack penalty" : label));
        }
    }

    private string Label(CombatRoll roll)
    {
        string check = roll.Prefix.Trim().TrimEnd(':');
        return check.Length > 0 && _format.LeadingActor(check) == null ? check : _weapon.Length > 0 ? _weapon : "Bonus";
    }

    private LogUnit DamageUnit(int amount, string type, DamageRoll? dice)
    {
        var ink = dice?.Doubled == true ? LogInk.Crit : LogInk.Text;
        var figure = new LogSpan(amount.ToString(), ink, true, dice == null ? null : DamageTip(amount, type, dice, ink));
        return new LogUnit(figure, new LogSpan("\u00a0" + (type.Length > 0 ? type : "damage")));
    }

    private LogTip DamageTip(int amount, string type, DamageRoll dice, LogInk ink)
    {
        string weapon = _weapon.Length > 0 ? " " + _weapon : "";
        var rows = new List<(string, string)> { (dice.DiceSum.ToString(), $"{dice.Faces.Count}d{dice.Sides}{weapon}") };
        if (dice.Flat != 0) rows.Add(($"{dice.Flat:+0;-0}", "Bonus"));
        if (dice.Doubled) rows.Add(("x2", "Critical hit"));
        foreach (var (label, value) in dice.Extras) rows.Add(($"{value:+0;-0}", label.Length > 0 ? label : "Extra damage"));
        if (dice.Weakness > 0) rows.Add(($"+{dice.Weakness}", "Weakness"));
        if (dice.Resistance > 0) rows.Add(($"-{dice.Resistance}", "Resistance"));
        if (dice.Total > amount) rows.Add(($"-{dice.Total - amount}", "Temporary HP"));
        rows.Add((amount.ToString(), type.Length > 0 ? type : "damage"));
        return new LogTip(rows, ink);
    }
}
