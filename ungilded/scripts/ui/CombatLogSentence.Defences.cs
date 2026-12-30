using System;
using System.Text.RegularExpressions;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>Takes the AC and the DC out of engine lines that have no shape of their own, so a new
/// ability's line is covered without a rule for it.</summary>
public sealed partial class CombatLogSentence
{
    private const string Degrees = "CriticalSuccess|CriticalFailure|Success|Failure";

    /// <summary>"(+2 AC)", "(Deception 19 vs DC 17)".</summary>
    private static readonly Regex DefenceNote = new(@"\s*\([^()]*\b(?:AC|DC)\b[^()]*\)");

    /// <summary>"vs DC 17", "vs Will DC 17", "DC 17".</summary>
    private static readonly Regex DefenceValue = new(@"\s*\b(?:(?:vs\.?|against|beats|versus)\s+(?:[A-Z]\w+\s+)?)?(?:AC|DC)\s+[\d?]+");

    /// <summary>The clause that still names one: ": +2 circumstance to Fortitude DC against Grapple".</summary>
    private static readonly Regex DefenceClause = new(@"(?:[:;,]| --)[^:;,]*\b(?:AC|DC)\b[^:;,]*");
    private static readonly Regex DefenceWord = new(@"\s*(?:[+-]\d+ )?\b(?:AC|DC)\b");

    private static readonly Regex DegreeEnd = new($@"(?::| --| →) (?<degree>{Degrees})\.?$");
    private static readonly Regex SaveRoll = new(
        $@"^(?<who>.+?): (?<save>\w+) save (?<die>\d+) \+ (?<bonus>-?\d+) vs DC [\d?]+: (?<degree>{Degrees})$");

    private static string WithoutDefences(string text)
    {
        if (text.StartsWith(CombatJournalRows.LearnedPrefix, StringComparison.Ordinal)) return text;
        text = DefenceValue.Replace(DefenceNote.Replace(text, ""), "");
        text = DefenceWord.Replace(DefenceClause.Replace(text, ""), "");
        return DegreeWords.InText(DegreeEnd.Replace(text, end => " " + DegreeWords.Short(end.Groups["degree"].Value, attack: false)));
    }

    private static CombatRoll CheckRoll(string prefix, int die, int bonus, string degree)
        => new(prefix, die, $"{bonus:+0;-0;+0}", die + bonus, "DC", 0, degree);

    /// <summary>The roll in a creature's save line ("Aldric: Reflex save 8 + 9 vs DC 19: Failure"), or null.</summary>
    internal static CombatRoll? ReadSave(string text) => SaveRoll.Match(text) is not { Success: true } save ? null
        : CheckRoll($"{save.Groups["who"].Value}: {save.Groups["save"].Value} save", int.Parse(save.Groups["die"].Value),
            int.Parse(save.Groups["bonus"].Value), save.Groups["degree"].Value) with { IsSave = true, DcMasked = true };

    /// <summary>A creature's save against an ability: its result, then the damage that follows on the same line.</summary>
    private bool RolledSave(string text, CombatRoll? named)
    {
        if (SaveRoll.Match(text) is not { Success: true } save || _format.Name(save.Groups["who"].Value) == null) return false;
        string who = save.Groups["who"].Value;
        var line = Line(who);
        line.Saved = true;
        Say(line.Units, who);
        var roll = CheckRoll($"{save.Groups["save"].Value} save", int.Parse(save.Groups["die"].Value),
            int.Parse(save.Groups["bonus"].Value), save.Groups["degree"].Value);
        line.Units.Add(ResultUnit((named == null ? roll : roll with { Modifiers = named.Modifiers, Breakdown = named.Breakdown }) with { IsSave = true }));
        if (_detail is { Against.Length: > 0 }) Say(line.Units, "against", _detail.Against);
        return true;
    }
}
