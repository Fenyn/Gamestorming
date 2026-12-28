using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Ungilded.UI;

/// <summary>
/// Writes one action as a short sentence: "Strike: Aldric crits Rat B for 22".
/// The first roll and the target's damage join the sentence; every other result is a line under it.
/// The dice are in the hover of the result word. It never prints the AC or DC a roll met, known or not.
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

    private static readonly Regex Immune = new(@"^(?<who>.+?) is immune to (?<what>.+?)\.?$");

    /// <summary>"fire damage" and "fire effects" both read "fire". Other wordings keep every word: "mental effects",
    /// "area damage" and "death effects" mean something else, or nothing, without the last one.</summary>
    private static readonly Regex PlainImmunity = new(
        @"^(?<type>acid|bleed|bludgeoning|cold|electricity|fire|force|piercing|poison|slashing|sonic|spirit|vitality|void) (?:damage|effects)$");

    private readonly CombatLogFormat _format;
    private readonly List<LogUnit> _main = new();
    private readonly List<Effect> _effects = new();
    private string? _actor;
    private string? _target;
    private string _weapon = "";
    private bool _rolled, _hit, _damaged, _healed;

    /// <summary>The verb after the action's name, which its result replaces; -1 for a title without one.</summary>
    private int _verb = -1;

    /// <summary>A line under the sentence. A save result and the damage after it share one.</summary>
    private sealed class Effect
    {
        public string? Who;
        public bool Saved, Damaged, Immune, Attack;
        public readonly List<LogUnit> Units = new();
        public readonly List<LogDetail> Sources = new();
    }

    /// <summary>The engine line being written, and those the sentence itself prints.</summary>
    private LogDetail? _detail;
    private readonly List<LogDetail> _mainSources = new();

    private CombatLogSentence(CombatLogFormat format) => _format = format;

    /// <param name="listed">The cast has more spell attacks than these details show, so each keeps its own line.</param>
    public static IReadOnlyList<LogLine> Write(CombatLogFormat format, LogDetail title, IReadOnlyList<LogDetail> details, bool listed = false)
    {
        var sentence = new CombatLogSentence(format);
        sentence.Title(title);
        bool dice = details.Any(d => d.Damage != null);
        foreach (var detail in details)
            if (!(dice && DefenceFacts.IsMatch(detail.Message))) sentence.Detail(sentence._detail = detail);
        sentence.JoinImmunities();
        if (!listed) sentence.JoinSpellAttack();
        return sentence._effects.Select(e => new LogLine(e.Units, true) { Sources = e.Sources })
            .Prepend(new LogLine(sentence._main, false) { Sources = sentence._mainSources.Prepend(title).ToList() }).ToList();
    }

    private void Title(LogDetail title)
    {
        string text = title.Message;
        _actor = _format.LeadingActor(text);
        if (Strike.Match(text) is { Success: true } strike)
        {
            _target = strike.Groups["target"].Value;
            _weapon = strike.Groups["weapon"].Value;
            Attempt("Strike", strike.Groups["who"].Value, "attacks", _target);
        }
        else if (Uses.Match(text) is { Success: true } uses)
        {
            _target = uses.Groups["target"].Value;
            _weapon = uses.Groups["weapon"].Value;
            Attempt(uses.Groups["action"].Value, uses.Groups["who"].Value, "attacks", _target);
        }
        else
        {
            _target = _format.TrailingActor(text.TrimEnd('.', '!'));
            if (!NamedTitle(text)) _main.AddRange(Sentence(title));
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
            Result(new LogUnit(new LogSpan("misses", Tip: ReasonTip(flat.Groups["reason"].Value))));
            return;
        }
        if (Immune.Match(text) is { Success: true } immune && _format.Name(immune.Groups["who"].Value) != null)
        {
            string who = immune.Groups["who"].Value;
            var line = Line(who);
            line.Immune = true;
            Say(line.Units, who, "is", "immune", "to");
            line.Units.AddRange(_format.Words(PlainImmunity.Replace(immune.Groups["what"].Value, "${type}")));
            return;
        }
        var units = Sentence(detail);
        if (units.Count > 0) Line(_format.LeadingActor(text)).Units.AddRange(units);
    }

    /// <summary>A creature that took nothing but its immunity gets one line, with its roll in the hover of "immune".
    /// Any other result for it, such as damage or a condition, keeps the save line.</summary>
    private void JoinImmunities()
    {
        foreach (var lines in _effects.Where(e => e.Who != null).GroupBy(e => e.Who).Select(g => g.ToList()).ToList())
        {
            if (lines[0].Who == _target && _damaged) continue;
            // The engine can name one immunity twice, for the damage and for the effect.
            foreach (var again in lines.Where(e => e.Immune).GroupBy(e => string.Join(" ", e.Units.Select(u => u.Text))).SelectMany(g => g.Skip(1)).ToList())
            {
                _effects.Remove(again);
                lines.Remove(again);
            }
            var saves = lines.Where(e => e.Saved && !e.Damaged).ToList();
            var immunities = lines.Where(e => e.Immune).ToList();
            if (saves.Count != 1 || immunities.Count == 0 || saves.Count + immunities.Count != lines.Count) continue;
            var tip = saves[0].Units.SelectMany(u => u.Spans).Select(s => s.Tip).FirstOrDefault(t => t != null);
            var units = immunities[0].Units;
            units[units.FindIndex(u => u.Text == "immune")] = new LogUnit(new LogSpan("immune", Tip: tip));
            immunities[0].Sources.AddRange(saves[0].Sources);
            _effects.Remove(saves[0]);
        }
    }

    private void Roll(CombatRoll roll)
    {
        string? roller = _format.LeadingActor(roll.Prefix);
        var result = ResultUnit(roll);
        if (!_rolled && (roller == null || roller == _actor))
        {
            _rolled = true;
            _hit = roll.IsAttack && roll.DegreeIndex >= DegreeZones.Success;
            Result(result);
            return;
        }
        var line = Line(null).Units;
        Say(line, roller ?? Label(roll));
        line.Add(result);
    }

    private void Save(string who, string result, CombatRoll? roll)
    {
        string words = result switch
        {
            "critically saves" => "crit saves",
            "fails the save" => "fails",
            "critically fails the save" => "crit fails",
            "is critically missed" => "Crit misses",
            "is missed" or "is missed due to concealment" => "Misses",
            "is hit" => "Hits",
            "is critically hit" => "Crits",
            _ => result,
        };
        bool attack = result.StartsWith("is ", StringComparison.Ordinal), crit = result == "is critically hit";
        var tip = roll != null ? RollTip(roll, DegreeInk(roll)) : result == "is missed due to concealment" ? ReasonTip("concealment") : null;
        var word = new LogUnit(new LogSpan(Tied(words), crit ? LogInk.Crit : LogInk.Text, crit, tip));
        // The damage can play before the save result arrives.
        var line = _effects.LastOrDefault(e => e.Who == who && e.Damaged) ?? Line(who);
        if (!line.Sources.Contains(_detail!)) line.Sources.Add(_detail!);
        var damage = line.Damaged ? line.Units[^1] : null;
        line.Saved = true;
        line.Attack = attack;
        line.Units.Clear();
        if (attack) line.Units.Add(word);
        Say(line.Units, who);
        if (!attack) line.Units.Add(word);
        if (damage != null) Join(line.Units, damage);
    }

    private void Damage(string who, int amount, string type, DamageRoll? dice)
    {
        if (who == _target && _hit && !_damaged)
        {
            _damaged = true;
            _main.Add(Word("for"));
            _main.Add(DamageUnit(amount, type, dice, named: false));
            return;
        }
        var figure = DamageUnit(amount, type, dice);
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
            units.AddRange(_format.Words($"persistent {persistent.Groups["effect"].Value}"));
        }
        else if (Recovery.Match(text) is { Success: true } recovery)
        {
            string type = recovery.Groups["type"].Value.ToLowerInvariant();
            Say(units, recovery.Groups["who"].Value);
            units.Add(new LogUnit(new LogSpan("recovers", Tip: new LogTip(new[] { (recovery.Groups["roll"].Value, "Flat check") }, LogInk.Text)), new LogSpan(",")));
            units.AddRange(_format.Words($"{type} ends"));
        }
        else if (FlatCheckMiss.Match(text) is { Success: true } flat)
        {
            units.Add(new LogUnit(new LogSpan("Miss", Tip: ReasonTip(flat.Groups["reason"].Value))));
        }
        else if (Condition.Match(text) is { Success: true } condition && _format.Name(condition.Groups["who"].Value) != null
            && detail.Severity == ConditionApplied)
        {
            Say(units, condition.Groups["who"].Value, condition.Groups["verb"].Value);
            units.AddRange(_format.Words(WithoutDefences(condition.Groups["condition"].Value)));
        }
        else units.AddRange(_format.Words(Tile.Replace(WithoutDefences(text), "").TrimEnd('.')));
        return units;
    }

    /// <summary>The engine's severity for a condition gained (CombatLogSeverity.ConditionApplied).</summary>
    private const int ConditionApplied = 6;

    private Effect Line(string? who)
    {
        var line = new Effect { Who = who };
        line.Sources.Add(_detail!);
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
