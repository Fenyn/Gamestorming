using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Ungilded.UI;

/// <summary>The action's name in front of its sentence: "Strike: Aldric misses Rat A". A cast with its results under it
/// keeps "Aldric casts Fireball", which already names the spell.</summary>
public sealed partial class CombatLogSentence
{
    private static readonly Regex Casts = new(@"^(?<who>.+?) casts (?<action>.+?)\.?$");
    private static readonly Regex Moves = new(@"^(?<verb>strides|crawls|steps) (?:(?<feet>\d+) ft|to \(\d+, \d+\))$", RegexOptions.IgnoreCase);
    private static readonly Regex Named = new(@"^(?:uses|attempts to) (?<action>.+?)(?: (?<link>on|against))?$");
    private static readonly Regex SeekResult = new($@"^Seeks: (?<degree>{Degrees})$");

    /// <summary>The engine's titles that word an action their own way.</summary>
    private static readonly Dictionary<string, string> TitleVerbs = new(StringComparer.Ordinal)
    {
        ["Demoralizes"] = "Demoralize", ["Feints"] = "Feint", ["Repositions"] = "Reposition", ["studies"] = "Recall Knowledge",
        ["administers first aid to"] = "Administer First Aid", ["aims a Bon Mot at"] = "Bon Mot", ["Hides"] = "Hide", ["Seeks"] = "Seek",
        ["makes a recovery check"] = "Recovery check",
    };

    /// <summary>The action to name once its roll arrives, for a title that stays as it is without one: "Aldric Hides".</summary>
    private string? _pending;

    /// <summary>The spell of a cast title.</summary>
    private string? _spell;

    /// <summary>True for a check against a creature, whose result takes "against" or "on" before the target.</summary>
    private bool _check;

    private void Label(List<LogUnit> units, string action)
        => units.AddRange($"{action}:".Split(' ', StringSplitOptions.RemoveEmptyEntries).Select(word => new LogUnit(new LogSpan(word, LogInk.Action))));

    /// <summary>"Vicious Swing: Aldric attacks Rat B", with the verb in the place the result takes.</summary>
    private void Attempt(string action, string who, string verb, string? target)
    {
        Label(_main, action);
        Say(_main, who);
        _verb = _main.Count;
        Say(_main, verb);
        if (target != null) Say(_main, target);
    }

    /// <summary>The title of a move, a skill or an ability with its name in front, or false for any other title.</summary>
    private bool NamedTitle(string text)
    {
        if (Casts.Match(text) is { Success: true } cast) { _spell = cast.Groups["action"].Value; return false; }
        if (_actor == null) return false;
        string rest = text[_actor.Length..].Trim().TrimEnd('.', '!');
        if (Moves.Match(rest) is { Success: true } move)
        {
            string verb = move.Groups["verb"].Value;
            Label(_main, char.ToUpperInvariant(verb[0]) + verb[1..^1].ToLowerInvariant());
            // A Step is 5 feet, and the engine's line for it names only the tile.
            string? feet = move.Groups["feet"] is { Success: true } known ? known.Value : verb.StartsWith("step", StringComparison.OrdinalIgnoreCase) ? "5" : null;
            Say(_main, _actor);
            if (feet != null) _main.Add(new LogUnit(new LogSpan($"{feet}\u00a0ft")));
            return true;
        }
        if (SeekResult.Match(rest) is { Success: true } seek)
        {
            Attempt("Seek", _actor, "searches", null);
            // The engine names the degree without its roll, so there is nothing to hover.
            Result(new LogUnit(ResultUnit(CheckRoll("Seek", 0, 0, seek.Groups["degree"].Value)).Spans[0] with { Tip = null }));
            _rolled = true;
            return true;
        }
        if (_target != null) rest = rest[..^_target.Length].TrimEnd();
        var named = Named.Match(rest);
        string? action = named.Success ? named.Groups["action"].Value : TitleVerbs.GetValueOrDefault(rest);
        if (action == null) return false;
        if (_target == null)
        {
            _pending = action;
            if (!rest.StartsWith("attempts to ", StringComparison.Ordinal)) return false;
            Attempt(action, _actor, "tries", null);
            return true;
        }
        _check = named.Groups["link"].Value != "against";
        Attempt(action, _actor, _check ? "targets" : "attacks", _target);
        return true;
    }

    /// <summary>The result of the action's own roll, in the place of the sentence's verb.</summary>
    private void Result(LogUnit result)
    {
        if (_detail != null) _mainSources.Add(_detail);
        if (_verb < 0 && _pending != null)
        {
            _main.Clear();
            Attempt(_pending, _actor!, "tries", null);
        }
        if (_verb < 0) { Join(_main, result); return; }
        _main[_verb] = result;
        if (_check && _target != null) _main.Insert(_verb + 1, Word(_format.IsEnemy(_actor) != _format.IsEnemy(_target) ? "against" : "on"));
    }

    /// <summary>True when a cast lists more than one spell attack's result under it.</summary>
    public static bool ListsAttacks(LogDetail title, IEnumerable<LogDetail> details)
        => Casts.IsMatch(title.Message) && details.Count(IsSpellAttack) > 1;

    private static bool IsSpellAttack(LogDetail detail)
        => Saved.Match(detail.Message) is { Success: true } saved && saved.Groups["result"].Value.StartsWith("is ", StringComparison.Ordinal);

    /// <summary>A spell's only attack goes on the action's own line: "Ignition: Aldric hits Rat A, 8 fire".</summary>
    private void JoinSpellAttack()
    {
        if (_spell == null || _effects.Count(e => e.Attack) != 1) return;
        var attack = _effects.Single(e => e.Attack);
        var result = attack.Units[0].Spans[0];
        _main.Clear();
        Label(_main, _spell);
        Say(_main, _actor ?? "");
        _main.Add(new LogUnit(result with { Text = char.ToLowerInvariant(result.Text[0]) + result.Text[1..] }));
        _main.AddRange(attack.Units.Skip(1));
        _mainSources.AddRange(attack.Sources);
        _effects.Remove(attack);
    }
}
