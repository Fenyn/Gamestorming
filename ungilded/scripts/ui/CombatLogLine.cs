using System.Collections.Generic;
using System.Linq;

namespace Ungilded.UI;

/// <summary>What a stretch of log text stands for; the panel's <see cref="LogInks"/> colours it.</summary>
public enum LogInk { Text, Ally, Enemy, Crit, Hit, Miss, Heal, Action }

/// <summary>One stretch of log text. <see cref="Tip"/> is the figure's breakdown, shown on hover.</summary>
public sealed record LogSpan(string Text, LogInk Ink = LogInk.Text, bool Bold = false, LogTip? Tip = null);

/// <summary>A figure's parts, one value and one label for each row; the last row is the sum. A single row is a plain fact, and its value can be blank.</summary>
public sealed record LogTip(IReadOnlyList<(string Value, string Label)> Rows, LogInk Ink);

/// <summary>Spans that stay on one line: a name, or a whole roll.</summary>
public sealed record LogUnit(params LogSpan[] Spans)
{
    public string Text => string.Concat(Spans.Select(s => s.Text));

    /// <summary>The unit with a comma after its last span.</summary>
    public LogUnit WithComma() => new(Spans.Append(new LogSpan(",")).ToArray());
}

/// <summary>One line of an action: the sentence itself, or an effect set in under it.</summary>
public sealed record LogLine(IReadOnlyList<LogUnit> Units, bool Effect)
{
    /// <summary>The engine lines this one prints.</summary>
    public IReadOnlyCollection<LogDetail> Sources { get; init; } = System.Array.Empty<LogDetail>();

    public string Text => string.Join(" ", Units.Select(u => u.Text));
}

/// <summary>An engine line under an action, with the roll or the damage dice behind it.</summary>
public sealed record LogDetail(string Message, int Severity, CombatRoll? Roll = null, DamageRoll? Damage = null)
{
    /// <summary>What a save was made against, when the action's title does not name it: "Goblin Pox".</summary>
    public string Against { get; init; } = "";
}

/// <summary>One line of the log and the action it stands in.</summary>
public sealed record LogSpot(CombatLogEntryView Row, LogDetail Line);
