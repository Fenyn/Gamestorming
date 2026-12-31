using System.Collections.Generic;

namespace Ungilded.Freeplay.Setup;

/// <summary>The name of the player's own hero, on a grid of letters. A keyboard can type it too.</summary>
public sealed class NameSlot(SetupState state) : SetupSlot(state, SlotKey)
{
    public const string SlotKey = "name";
    private const string Typed = "typed";

    private string Saved => State.Progress.Own!.Name;
    private string Text(SetupDraft draft) => draft.One(Typed) ?? Saved;

    public override SetupItem Row => new(Key, Open ? "Choose" : Saved) { Lead = Title, Tone = Open ? SetupTone.Open : SetupTone.Plain };
    public override string Title => "Name";
    public override bool Open => Saved.Length == 0;
    public override bool Ticks => true;
    public override string? Current => NameLetters.First;

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft) => NameLetters.Grid(Text(draft));

    public override void Tick(string choice, SetupDraft draft) => draft.Set(Typed, [NameLetters.Press(Text(draft), choice)]);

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
