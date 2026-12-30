using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <param name="Dim">Not done yet.</param>
public sealed record LibraryLine(string Id, string Name, string Count, bool Dim = false);

public sealed record LibraryFact(string Word, string Value, string Hover = "");

/// <param name="Note">Stands at the end of the line of the name.</param>
public sealed record LibraryDetails(string Name, string Note, IReadOnlyList<LibraryFact> First, IReadOnlyList<LibraryFact> Second);

/// <summary>A list with the details of the lit line beside it: the bestiary, the achievements, the places of a trip. The focus stays in the list.</summary>
public partial class LibraryPage : Control
{
    [Export] public PackedScene LineScene { get; set; } = null!;
    [Export] public float LineHeight { get; set; }
    /// <summary>The width of the word before a value.</summary>
    [Export] public float WordWidth { get; set; }
    [Export] public string BackCaption { get; set; } = "";

    public event Action? BackRequested;

    private readonly List<ListLine> _lines = new();
    private IReadOnlyList<LibraryLine> _entries = [];
    private Func<string, LibraryDetails> _read = null!;
    private Action<string>? _act;
    private Button _button = null!;
    private KeyHintBar _hints = null!;
    private int _lit = -1;

    /// <summary>The words of the details now on the page.</summary>
    public IEnumerable<string> Words => GetNode("%Details").FindChildren("*", nameof(Label), true, false).Cast<Label>().Select(label => label.Text);
    public int Count => _lines.Count;

    public override void _Ready()
    {
        (_button, _hints) = (GetNode<Button>("%Act"), GetNode<KeyHintBar>("%Hints"));
        _button.Pressed += Take;
        _hints.Clicked += key => { if (key == InputNames.UiCancel) BackRequested?.Invoke(); else Take(); };
    }

    /// <param name="counts">Stands at the end of the line of the title.</param>
    /// <param name="read">The details of a line.</param>
    /// <param name="word">What can be done with a line, or none.</param>
    public void Open(string title, string counts, IReadOnlyList<LibraryLine> entries, string? picked, Func<string, LibraryDetails> read, string word = "", Action<string>? act = null)
    {
        (_entries, _read, _act, _lit) = (entries, read, act, -1);
        GetNode<Label>("%Title").Text = title;
        GetNode<Label>("%Counts").Text = counts;
        (_button.Text, _button.Visible) = (word, act != null);
        Clear(GetNode("%Lines"));
        _lines.Clear();
        for (int n = 0; n < entries.Count; n++)
        {
            int at = n;
            var line = LineScene.Instantiate<ListLine>();
            line.CustomMinimumSize = new(0f, LineHeight);
            GetNode("%Lines").AddChild(line);
            line.Present(entries[n].Name, entries[n].Dim ? ThemeNames.ListNameDim : ThemeNames.PartyName, count: entries[n].Count);
            line.FocusEntered += () => Light(at);
            UiFocus.FollowMouse(line);
            _lines.Add(line);
        }
        var hints = new List<(StringName, string)>();
        if (act != null) hints.Add((InputNames.UiAccept, word));
        hints.Add((InputNames.UiCancel, BackCaption));
        _hints.Show(hints);
        GetNode<Control>("%Details").Visible = entries.Count > 0;
        Show();
        if (entries.Count == 0) { GetViewport().GuiReleaseFocus(); return; }
        int first = Math.Max(0, entries.ToList().FindIndex(entry => entry.Id == picked));
        Light(first);
        UiFocus.Grab(_lines[first]);
    }

    public void ShowFault(string text) => GetNode<Label>("%Counts").Text = text;

    private void Light(int at)
    {
        if (at == _lit) return;
        _lit = at;
        var details = _read(_entries[at].Id);
        GetNode<Label>("%Name").Text = details.Name;
        GetNode<Label>("%Note").Text = details.Note;
        Fill(GetNode("%First"), details.First);
        Fill(GetNode("%Second"), details.Second);
    }

    private void Fill(Node column, IReadOnlyList<LibraryFact> facts)
    {
        Clear(column);
        foreach (var fact in facts)
        {
            var line = new HBoxContainer { TooltipText = fact.Hover };
            line.AddChild(new Label
            {
                Text = fact.Word, ThemeTypeVariation = ThemeNames.PartyMuted, CustomMinimumSize = new(WordWidth, 0f), SizeFlagsVertical = SizeFlags.ShrinkBegin, MouseFilter = MouseFilterEnum.Ignore,
            });
            line.AddChild(new Label
            {
                Text = fact.Value, ThemeTypeVariation = ThemeNames.SetupText, SizeFlagsHorizontal = SizeFlags.ExpandFill, AutowrapMode = TextServer.AutowrapMode.WordSmart, MouseFilter = MouseFilterEnum.Ignore,
            });
            column.AddChild(line);
        }
    }

    private void Take() { if (Visible && _lit >= 0) _act?.Invoke(_entries[_lit].Id); }

    public override void _Input(InputEvent e)
    {
        if (!IsVisibleInTree() || _act == null || !e.IsActionPressed(InputNames.UiAccept) || GetViewport().GuiGetFocusOwner() is not ListLine) return;
        GetViewport().SetInputAsHandled();
        Take();
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (!IsVisibleInTree() || !e.IsActionPressed(InputNames.UiCancel)) return;
        GetViewport().SetInputAsHandled();
        BackRequested?.Invoke();
    }

    private static void Clear(Node box)
    {
        foreach (var child in box.GetChildren()) { box.RemoveChild(child); child.QueueFree(); }
    }
}
