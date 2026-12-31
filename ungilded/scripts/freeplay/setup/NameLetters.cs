using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Freeplay.Setup;

/// <summary>Writes a name of at most <see cref="OwnHero.NameLength"/> letters, on a grid or with the keyboard.</summary>
public static class NameLetters
{
    public const string Delete = "delete", First = "a";
    private const string Space = " ", Marks = "-'";
    private const int Columns = 6;

    /// <summary>The letters of the names end here: Latin with its accents.</summary>
    private const char LastLetter = '\u0180';

    public static IReadOnlyList<SetupSection> Grid(string text)
    {
        var keys = Enumerable.Range('a', 26).Select(c => (char)c).Concat(Marks).Select(c => new SetupItem($"{c}", $"{char.ToUpperInvariant(c)}"));
        return [new("", keys.ToArray()) { Columns = Columns, Note = $"{text.Length} / {OwnHero.NameLength}", NoteTone = SetupTone.Muted },
            new("", [new(Space, "Space"), new(Delete, "Delete")]) { Columns = 2 }];
    }

    /// <summary><paramref name="text"/> after a key of the grid. Each word starts with a capital.</summary>
    public static string Press(string text, string key)
    {
        if (key == Delete) return text.Length > 0 ? text[..^1] : "";
        if (text.Length >= OwnHero.NameLength || text.Length == 0 && !char.IsLetter(key[0])) return text;
        return text + (text.Length == 0 || !char.IsLetter(text[^1]) ? char.ToUpperInvariant(key[0]) : char.ToLowerInvariant(key[0]));
    }

    /// <summary>The key of the grid that a key of the keyboard stands for, or null.</summary>
    public static string? KeyOf(InputEventKey key)
    {
        if (key.CtrlPressed || key.AltPressed) return null;
        if (key.Keycode == Key.Backspace) return Delete;
        return (char)key.Unicode is var c && (c < LastLetter && char.IsLetter(c) || c is ' ' or '-' or '\'') ? $"{char.ToLowerInvariant(c)}" : null;
    }
}
