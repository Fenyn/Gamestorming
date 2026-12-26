using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Ungilded.UI;

/// <summary>
/// Writes one action as a sentence: "Aldric strikes Rat B, rolls 19 + 9 = 28 Crit, 22 slashing".
/// The first roll and the target's damage join the sentence; every other result is a line under it.
/// It never prints the AC or DC a roll met, known or not.
/// </summary>
public sealed partial class CombatLogSentence
{
    private const string NoEffect = "No effect.";

    private static readonly Regex Strike = new(@"^(?<who>.+?) Strikes (?<target>.+?) with (?<weapon>.+)$");
    private static readonly Regex Uses = new(@"^(?<who>.+?) uses (?<action>.+?) against (?<target>.+?) with (?<weapon>.+)$");
    private static readonly Regex Takes = new(@"^(?<who>.+?) takes (?<amount>\d+)(?: (?<type>[a-z]+))? damage(?::.*)?\.?$");
    private static readonly Regex Regains = new(@"^(?<who>.+?) regains (?<amount>\d+) HP\.?$");
    private static readonly Regex Saved = new(
        @"^(?<who>.+?) (?<result>critically saves|saves|fails the save|critically fails the save|is critically missed|is missed|is hit|is critically hit|is missed due to concealment)(?: \(\w+\))?\.$");
    private static readonly Regex Condition = new(@"^(?<who>.+?) (?<verb>is|becomes) (?<condition>.+?)\.?$");
    private static readonly Regex Tick = new(@"^(?<who>.+?)  (?<parts>(?:[A-Z][a-z]+ \d+  )+)HP (?<before>\d+) → (?<after>\d+)$");
    private static readonly Regex TickPart = new(@"([A-Z][a-z]+) (\d+)");
    private static readonly Regex Persistent = new(@"^(?<who>.+?)  Persistent (?<effect>.+)$");
    private static readonly Regex Recovery = new(@"^(?<who>.+?)  Recovery (?<roll>\d+) vs \d+  (?<type>\w+) ends$");
    private static readonly Regex Tile = new(@" to \(\d+, \d+\)$");
    private static readonly Regex DefenceFacts = new(@"^(Weakness increases|Resistance reduces) damage");
    private static readonly Regex FlatCheckMiss = new(@"^Flat check DC \d+ \((?<reason>.+)\): miss$");

    private readonly CombatLogFormat _format;
    private readonly List<LogUnit> _main = new();
    private readonly List<Effect> _effects = new();
    private string? _actor;
    private string? _target;
    private string _weapon = "";
    private bool _rolled, _hit, _damaged, _healed;

    /// <summary>A line under the sentence. A save result and the damage after it share one.</summary>
    private sealed class Effect
    {
        public string? Who;
        public bool Saved, Damaged;
        public readonly List<LogUnit> Units = new();
    }

    private CombatLogSentence(CombatLogFormat format) => _format = format;

    public static IReadOnlyList<LogLine> Write(CombatLogFormat format, LogDetail title, IReadOnlyList<LogDetail> details)
    {
        var sentence = new CombatLogSentence(format);
        sentence.Title(title);
        bool dice = details.Any(d => d.Damage != null);
        foreach (var detail in details)
            if (!(dice && DefenceFacts.IsMatch(detail.Message))) sentence.Detail(detail);
        return sentence._effects.Select(e => new LogLine(e.Units, true)).Prepend(new LogLine(sentence._main, false)).ToList();
    }

    private void Title(LogDetail title)
    {
        string text = title.Message;
        _actor = _format.LeadingActor(text);
        if (Strike.Match(text) is { Success: true } strike)
        {
            _target = strike.Groups["target"].Value;
            _weapon = strike.Groups["weapon"].Value;
            Say(_main, strike.Groups["who"].Value, "strikes", _target);
        }
        else if (Uses.Match(text) is { Success: true } uses)
        {
            _target = uses.Groups["target"].Value;
            _weapon = uses.Groups["weapon"].Value;
            string action = uses.Groups["action"].Value;
            bool thrown = action == $"Throw {_weapon}";
            Say(_main, uses.Groups["who"].Value, thrown ? $"throws {_weapon} at" : $"uses {action} on", _target);
        }
        else
        {
            _target = _format.TrailingActor(text.TrimEnd('.'));
            _main.AddRange(Sentence(title));
        }
    }

    private void Detail(LogDetail detail)
    {
        string text = detail.Message;
        if (text == NoEffect) return;
        if (Saved.Match(text) is { Success: true } saved)
        {
            Save(saved.Groups["who"].Value, saved.Groups["result"].Value, detail.Roll);
            return;
        }
        if (RolledSave(text, detail.Roll)) return;
        if (detail.Roll is { } roll) { Roll(roll); return; }
        if (Takes.Match(text) is { Success: true } takes)
        {
            Damage(takes.Groups["who"].Value, int.Parse(takes.Groups["amount"].Value), takes.Groups["type"].Value, detail.Damage);
            return;
        }
        if (Regains.Match(text) is { Success: true } regains && !_healed
            && regains.Groups["who"].Value is var healed && (healed == _target || (_target == null && healed == _actor)))
        {
            _healed = true;
            Join(_main, Word("heals"), new LogUnit(new LogSpan(regains.Groups["amount"].Value, LogInk.Heal, true)));
            return;
        }
        if (!_rolled && _target != null && FlatCheckMiss.Match(text) is { Success: true } flat)
        {
            _rolled = true;
            Join(_main, new LogUnit(new LogSpan("misses", LogInk.Miss, true)));
            _main.AddRange(_format.Words($"({flat.Groups["reason"].Value})"));
            return;
        }
        var units = Sentence(detail);
        if (units.Count > 0) Line(_format.LeadingActor(text)).Units.AddRange(units);
    }

    private void Roll(CombatRoll roll)
    {
        string? roller = _format.LeadingActor(roll.Prefix);
        var figure = RollUnit(roll);
        if (!_rolled && (roller == null || roller == _actor))
        {
            _rolled = true;
            _hit = roll.IsAttack && roll.DegreeIndex >= DegreeZones.Success;
            Join(_main, Word("rolls"), figure);
            return;
        }
        var line = Line(null).Units;
        if (roller != null) Say(line, roller, "rolls");
        else line.AddRange(_format.Words($"{Label(roll)} roll"));
        line.Add(figure);
    }

    private void Save(string who, string result, CombatRoll? roll)
    {
        string words = result switch
        {
            "critically saves" => "crit saves",
            "fails the save" => "fails",
            "critically fails the save" => "crit fails",
            "is critically missed" => "is crit missed",
            "is critically hit" => "is crit hit",
            "is missed due to concealment" => "is concealed, missed",
            _ => result,
        };
        // The damage can play before the save result arrives.
        var line = _effects.LastOrDefault(e => e.Who == who && e.Damaged) ?? Line(who);
        var damage = line.Damaged ? line.Units[^1] : null;
        line.Saved = true;
        line.Units.Clear();
        if (roll == null) Say(line.Units, who, words);
        else
        {
            if (roll.IsSave) Say(line.Units, who, "rolls");
            else Say(line.Units, "vs", who);
            line.Units.Add(RollUnit(roll));
        }
        if (damage != null) Join(line.Units, damage);
    }

    private void Damage(string who, int amount, string type, DamageRoll? dice)
    {
        var figure = DamageUnit(amount, type, dice);
        if (who == _target && _hit && !_damaged)
        {
            _damaged = true;
            Join(_main, figure);
            return;
        }
        if (_effects.LastOrDefault(e => e.Who == who && e.Saved && !e.Damaged) is { } line)
        {
            Join(line.Units, figure);
            line.Damaged = true;
            return;
        }
        line = Line(who);
        line.Damaged = true;
        Say(line.Units, who, "takes");
        line.Units.Add(figure);
    }

    /// <summary>An engine line with its own words: a condition, a death, a move, a persistent damage tick.</summary>
    private List<LogUnit> Sentence(LogDetail detail)
    {
        string text = detail.Message;
        var units = new List<LogUnit>();
        if (Takes.Match(text) is { Success: true } takes)
        {
            Say(units, takes.Groups["who"].Value, "takes");
            units.Add(DamageUnit(int.Parse(takes.Groups["amount"].Value), takes.Groups["type"].Value, detail.Damage));
        }
        else if (Regains.Match(text) is { Success: true } regains)
        {
            Say(units, regains.Groups["who"].Value, "regains");
            units.Add(new LogUnit(new LogSpan(regains.Groups["amount"].Value, LogInk.Heal, true), new LogSpan("\u00a0HP")));
        }
        else if (Tick.Match(text) is { Success: true } tick)
        {
            Say(units, tick.Groups["who"].Value, "takes");
            var amounts = TickPart.Matches(tick.Groups["parts"].Value).Where(p => p.Groups[1].Value != "Temp")
                .Select(p => new LogUnit(new LogSpan(p.Groups[2].Value, Bold: true), new LogSpan("\u00a0" + p.Groups[1].Value.ToLowerInvariant()))).ToList();
            for (int i = 0; i < amounts.Count; i++) units.Add(i < amounts.Count - 1 ? amounts[i].WithComma() : amounts[i]);
        }
        else if (Persistent.Match(text) is { Success: true } persistent)
        {
            Say(units, persistent.Groups["who"].Value, "has");
            units.AddRange(_format.Words($"persistent {persistent.Groups["effect"].Value}", bold: true));
        }
        else if (Recovery.Match(text) is { Success: true } recovery)
        {
            Say(units, recovery.Groups["who"].Value, "rolls");
            units.Add(new LogUnit(new LogSpan("", Die: true), new LogSpan(recovery.Groups["roll"].Value, Bold: true), new LogSpan(",")));
            units.AddRange(_format.Words($"{recovery.Groups["type"].Value.ToLowerInvariant()} ends"));
        }
        else if (FlatCheckMiss.Match(text) is { Success: true } flat)
        {
            units.Add(new LogUnit(new LogSpan("Miss", LogInk.Miss, true)));
            units.AddRange(_format.Words($"({flat.Groups["reason"].Value})"));
        }
        else if (Condition.Match(text) is { Success: true } condition && _format.Name(condition.Groups["who"].Value) != null
            && detail.Severity == ConditionApplied)
        {
            Say(units, condition.Groups["who"].Value, condition.Groups["verb"].Value);
            units.AddRange(_format.Words(WithoutDefences(condition.Groups["condition"].Value), bold: true));
        }
        else units.AddRange(_format.Words(Tile.Replace(WithoutDefences(text), "").TrimEnd('.')));
        return units;
    }

    /// <summary>The engine's severity for a condition gained (CombatLogSeverity.ConditionApplied).</summary>
    private const int ConditionApplied = 6;

    private Effect Line(string? who)
    {
        var line = new Effect { Who = who };
        _effects.Add(line);
        return line;
    }

    private void Say(List<LogUnit> units, params string[] parts)
    {
        foreach (string part in parts) units.AddRange(_format.Words(part));
    }

    /// <summary>Add a clause after a comma.</summary>
    private static void Join(List<LogUnit> units, params LogUnit[] clause)
    {
        if (units.Count > 0) units[^1] = units[^1].WithComma();
        units.AddRange(clause);
    }

    private static LogUnit Word(string word) => new(new LogSpan(word));

    private static string Tied(string text) => text.Replace(' ', '\u00a0');
}
