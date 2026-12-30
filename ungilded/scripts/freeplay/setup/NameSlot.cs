using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay.Setup;

/// <summary>The name of the player's own hero, on a grid of letters. A keyboard can type it too.</summary>
public sealed class NameSlot(SetupState state) : SetupSlot(state, SlotKey)
{
    public const string SlotKey = "name", Delete = "delete";
    private const string Typed = "typed", Space = " ", Marks = "-'";
    private const int Columns = 6;

    private string Saved => State.Progress.Own!.Name;
    private string Text(SetupDraft draft) => draft.One(Typed) ?? Saved;

    public override SetupItem Row => new(Key, Open ? "Choose" : Saved) { Lead = Title, Tone = Open ? SetupTone.Open : SetupTone.Plain };
    public override string Title => "Name";
    public override bool Open => Saved.Length == 0;
    public override bool Ticks => true;
    public override string? Current => "a";

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
    {
        var keys = Enumerable.Range('a', 26).Select(c => (char)c).Concat(Marks).Select(c => new SetupItem($"{c}", $"{char.ToUpperInvariant(c)}"));
        return [new("", keys.ToArray()) { Columns = Columns, Note = $"{Text(draft).Length} / {OwnHero.NameLength}", NoteTone = SetupTone.Muted },
            new("", [new(Space, "Space"), new(Delete, "Delete")]) { Columns = 2 }];
    }

    public override void Tick(string choice, SetupDraft draft)
    {
        string text = Text(draft);
        if (choice == Delete) text = text.Length > 0 ? text[..^1] : "";
        else if (text.Length < OwnHero.NameLength && (text.Length > 0 || char.IsLetter(choice[0])))
            text += text.Length == 0 || !char.IsLetter(text[^1]) ? char.ToUpperInvariant(choice[0]) : char.ToLowerInvariant(choice[0]);
        draft.Set(Typed, [text]);
    }

    public override SetupDetail Detail(string choice, SetupDraft draft)
    {
        string? name = OwnHeroes.CleanName(Text(draft));
        bool same = name != null && name == Saved;
        return new(Text(draft), "") { Action = same ? "Chosen" : "Use this name", Enabled = name != null && !same };
    }

    public override bool Act(string choice, SetupDraft draft)
    {
        if (!OwnHeroes.SetName(State.Progress, Text(draft))) return false;
        State.Refresh();
        return true;
    }
}
