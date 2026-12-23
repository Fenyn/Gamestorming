using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Ungilded.UI;

/// <summary>Reads engine log lines: who acts, who is the target, and the short name of a creature.</summary>
public sealed class CombatLogFormat
{
    private readonly Dictionary<string, bool> _enemies = new(StringComparer.Ordinal);
    private Regex? _names;

    /// <summary>Trailing words that name a role, so "Goblin Warrior E" shortens to "Goblin E".</summary>
    private static readonly HashSet<string> RoleWords = new(StringComparer.Ordinal)
    {
        "Warrior", "Scout", "Commando", "Chanter", "Archer", "Shaman", "Mage", "Brute", "Captain", "Chief", "Guard",
    };

    private static readonly Regex StrikeTitle = new(@"^(.+?) Strikes (.+?) with .+$");
    private static readonly Regex UsesTitle = new(@"^.+? uses .+? against (.+?) with .+$");

    /// <summary>The fighters of the encounter, each with true for the enemy side.</summary>
    public void SetActors(IEnumerable<(string Name, bool Enemy)> actors)
    {
        _enemies.Clear();
        foreach (var (name, enemy) in actors)
            if (!string.IsNullOrWhiteSpace(name)) _enemies[name] = enemy;
        _names = _enemies.Count == 0 ? null : new Regex(
            $@"(?<!\w)(?:{string.Join("|", _enemies.Keys.OrderByDescending(n => n.Length).Select(Regex.Escape))})(?!\w)");
    }

    public bool IsEnemy(string? name) => name != null && _enemies.TryGetValue(name, out bool enemy) && enemy;

    /// <summary>A fighter's name as the log prints it, kept on one line and in the colour of its side.
    /// Null when <paramref name="name"/> is not a fighter.</summary>
    public LogUnit? Name(string name) => !_enemies.TryGetValue(name, out bool enemy) ? null
        : new LogUnit(new LogSpan(ShortName(name), enemy ? LogInk.Enemy : LogInk.Ally, true));

    /// <summary>The words of <paramref name="text"/>, with each fighter's name as one unit.</summary>
    public List<LogUnit> Words(string text, bool bold = false)
    {
        var units = new List<LogUnit>();
        int cursor = 0;
        foreach (Match match in _names?.Matches(text) ?? Enumerable.Empty<Match>())
        {
            Split(text[cursor..match.Index]);
            // Punctuation that touches the name stays with it.
            int end = match.Index + match.Length;
            int stop = end;
            while (stop < text.Length && !char.IsWhiteSpace(text[stop])) stop++;
            var name = Name(match.Value)!;
            units.Add(stop == end ? name : new LogUnit(name.Spans[0], new LogSpan(text[end..stop])));
            cursor = stop;
        }
        Split(text[cursor..]);
        return units;

        void Split(string part)
        {
            foreach (string word in part.Split(' ', StringSplitOptions.RemoveEmptyEntries))
                units.Add(new LogUnit(new LogSpan(word, Bold: bold)));
        }
    }

    /// <summary>"Goblin Warrior E" → "Goblin E", "Hunting Spider A" → "Spider A". A name without a
    /// letter stays whole.</summary>
    public static string ShortName(string lettered)
    {
        int space = lettered.LastIndexOf(' ');
        if (space <= 0) return lettered;
        string letter = lettered[(space + 1)..];
        if (letter.Length is < 1 or > 2 || !letter.All(char.IsUpper)) return lettered;
        string[] words = lettered[..space].Split(' ');
        if (words.Length < 2) return lettered;
        string head = RoleWords.Contains(words[^1]) ? words[0] : words[^1];
        return $"{head} {letter}";
    }

    /// <summary>Text for a BBCode label, with no tag the engine's words could open.</summary>
    public static string Escape(string text) => text.Replace("[", "[lb]");

    /// <summary>The longest fighter name that <paramref name="text"/> starts with.</summary>
    public string? LeadingActor(string text)
        => _enemies.Keys.Where(name => text.StartsWith(name, StringComparison.Ordinal))
            .OrderByDescending(name => name.Length).FirstOrDefault();

    /// <summary>The longest fighter name that <paramref name="text"/> ends with.</summary>
    public string? TrailingActor(string text)
        => _enemies.Keys.Where(name => text.EndsWith(" " + name, StringComparison.Ordinal))
            .OrderByDescending(name => name.Length).FirstOrDefault();

    /// <summary>The creature a Strike title names as its target, or "".</summary>
    public static string StrikeTarget(string message)
    {
        var strike = StrikeTitle.Match(message);
        return strike.Success ? strike.Groups[2].Value : "";
    }

    /// <summary>The creature an attack title names as its target ("Strikes Y with", "uses X against Y with"), or "".</summary>
    public static string AttackTarget(string message)
    {
        string strike = StrikeTarget(message);
        if (strike.Length > 0) return strike;
        var uses = UsesTitle.Match(message);
        return uses.Success ? uses.Groups[1].Value : "";
    }
}
