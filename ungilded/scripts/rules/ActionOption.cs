using System;
using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;

namespace Ungilded.Rules;

/// <summary>One way to use an action that asks for a choice first: a spell for Spellstrike, a damage type for a stance.</summary>
/// <param name="Key">Names the option among the action's own; the part of an entry id after <see cref="ActionOptionIds.Separator"/>.</param>
/// <param name="Spell">The spell the option stands for; its card and icon show on the option's row.</param>
public sealed record ActionOption(string Key, string Name, string Description = "", SpellCastAction? Spell = null);

/// <summary>An action whose player picks one of several options before its target. The best default comes first.</summary>
public interface IOptionedAction
{
    /// <summary>Every option open to <paramref name="actor"/> now. Fewer than two ask for no choice.</summary>
    IReadOnlyList<ActionOption> Options(ICharacter actor);
    /// <summary>The same action with one option chosen.</summary>
    BaseAction With(string key);
}

/// <summary>Command ids that carry an option: "spellstrike@fireball-rank-3".</summary>
public static class ActionOptionIds
{
    public const char Separator = '@';

    public static string Join(string actionId, string key) => $"{actionId}{Separator}{key}";

    public static string ActionId(string? id)
    {
        if (string.IsNullOrEmpty(id)) return "";
        int at = id.IndexOf(Separator, StringComparison.Ordinal);
        return at < 0 ? id : id[..at];
    }

    public static string? Key(string id)
    {
        int at = id.IndexOf(Separator, StringComparison.Ordinal);
        return at < 0 ? null : id[(at + 1)..];
    }
}
