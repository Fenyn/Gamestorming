using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>The middle panel: the options of a slot, the lit option's details under a gold rule, and the button that takes it.</summary>
public partial class SetupChoicePanel : PanelContainer
{
    [Export] public PackedScene ListScene { get; set; } = null!;
    /// <summary>The most room the options take, before they scroll.</summary>
    [Export] public float OptionsHeight { get; set; }
    [Export] public float TextScrollStep { get; set; }

    /// <summary>The slot did what its button says.</summary>
    public event Action<SetupSlot>? Done;

    private SetupList _options = null!;
    private ScrollContainer _optionScroll = null!, _detailScroll = null!;
    private VBoxContainer _groups = null!, _facts = null!;
    private Button _act = null!;
    private Label _title = null!, _note = null!, _name = null!, _tags = null!, _text = null!;
    private ActionPips _cost = null!;
    private SetupSlot? _slot;
    private SetupDraft _draft = new();
    private Control? _back;
    private SetupDetail? _detail;
    private readonly Dictionary<string, SetupList> _groupLists = new();

    public string? Choice { get; private set; }
    public Button ActButton => _act;
    public SetupRow? LitRow => _options.Row(Choice);
    public bool HoldsFocus => GetViewport().GuiGetFocusOwner() is { } owner && IsAncestorOf(owner);

    public override void _Ready()
    {
        (_options, _optionScroll, _detailScroll) = (GetNode<SetupList>("%Options"), GetNode<ScrollContainer>("%OptionScroll"), GetNode<ScrollContainer>("%DetailScroll"));
        (_groups, _facts, _act) = (GetNode<VBoxContainer>("%Groups"), GetNode<VBoxContainer>("%Facts"), GetNode<Button>("%Act"));
        (_title, _note, _name) = (GetNode<Label>("%Title"), GetNode<Label>("%Note"), GetNode<Label>("%Name"));
        (_tags, _text, _cost) = (GetNode<Label>("%Tags"), GetNode<Label>("%Text"), GetNode<ActionPips>("%Cost"));
        _options.Lit += Light;
        _options.Pressed += Take;
        _act.Pressed += Act;
        _cost.Tint = SetupTones.Of(this, SetupTone.Open);
    }

    /// <param name="back">Where the left arrow goes.</param>
    /// <param name="keep">Keep the lit option, after a change to the same slot.</param>
    public void Open(SetupSlot slot, Control? back, bool keep = false)
    {
        string? lit = keep ? Choice : null;
        if (!keep || !slot.Ticks) _draft = new();
        (_slot, _back) = (slot, back);
        _title.Text = slot.Title;
        List(lit);
    }

    /// <summary>Move the focus to the lit option.</summary>
    public void Enter() => (_options.Row(Choice) ?? _options.First)?.GrabFocus();

    private void List(string? lit)
    {
        var sections = _slot!.Choices(_draft);
        _options.Present(sections);
        // A list with no heading shows its note itself.
        bool counts = _slot.Ticks && sections[0].Heading.Length > 0;
        _note.Text = counts ? sections[0].Note : _slot.Note;
        SetupTones.Paint(this, _note, counts ? sections[0].NoteTone : SetupTone.Muted);
        Light(_options.Row(lit) != null ? lit! : _options.Row(_slot.Current) != null ? _slot.Current! : _options.First?.Item.Key ?? "");
        CallDeferred(MethodName.Fit);
    }

    private void Fit()
    {
        float needed = _options.GetCombinedMinimumSize().Y;
        _optionScroll.CustomMinimumSize = new(0, Mathf.Min(needed, OptionsHeight));
        if (_options.Row(Choice) is { } row) CallDeferred(MethodName.Reveal, row);
    }

    private void Reveal(SetupRow row) { if (IsInstanceValid(row) && row.IsInsideTree()) _optionScroll.EnsureControlVisible(row); }

    private void Light(string key)
    {
        if (key == "" && _options.Row(key) == null) { Choice = null; Blank(); return; }
        if (Choice != key && _slot?.Ticks == false) _draft = new();
        Choice = key;
        _options.Mark(key);
        _detailScroll.ScrollVertical = 0;
        Describe();
    }

    private void Blank()
    {
        _detail = null;
        (_name.Text, _text.Text, _tags.Visible) = ("", "", false);
        _cost.Show(null);
        Clear(_groups); Clear(_facts);
        _groupLists.Clear();
        (_act.Text, _act.Disabled) = ("Choose", true);
        _options.Border(_back, null);
    }

    private static void Clear(Node box) { foreach (var child in box.GetChildren()) { box.RemoveChild(child); child.QueueFree(); } }

    private void Describe()
    {
        var detail = _detail = _slot!.Detail(Choice!, _draft);
        _name.Text = detail.Name;
        _cost.Show(detail.Cost);
        (_tags.Text, _tags.Visible) = (detail.Tags, detail.Tags.Length > 0);
        (_text.Text, _text.Visible) = (detail.Text, detail.Text.Length > 0);
        Clear(_facts);
        foreach (var need in detail.Requirements)
            _facts.AddChild(Line(need.Met ? "✓" : "✕", need.Label, need.Met ? SetupTone.Up : SetupTone.Down));
        foreach (var fact in detail.Facts) _facts.AddChild(Compare(fact));
        foreach (string lead in detail.Leads) _facts.AddChild(Line("Opens", lead, SetupTone.Muted));
        ShowGroups(detail.Groups);
        (_act.Text, _act.Disabled) = (detail.Action, !detail.Enabled);
        // A disabled button keeps no focus, so the arrows skip it.
        _act.FocusMode = detail.Enabled ? FocusModeEnum.All : FocusModeEnum.None;
        _act.FocusNeighborLeft = _act.GetPathTo(_back ?? _act);
        _options.Border(_back, null);
        foreach (var list in _groupLists.Values) list.Border(_options.Row(Choice), null);
    }

    private void ShowGroups(IReadOnlyList<SetupGroup> groups)
    {
        if (!_groupLists.Keys.SequenceEqual(groups.Select(g => g.Key))) { Clear(_groups); _groupLists.Clear(); }
        foreach (var group in groups)
        {
            string? focused = null;
            if (_groupLists.TryGetValue(group.Key, out var list)) focused = list.Rows.FirstOrDefault(row => row.HasFocus())?.Item.Key;
            else
            {
                list = ListScene.Instantiate<SetupList>();
                _groups.AddChild(list);
                _groupLists[group.Key] = list;
                list.Pressed += key => Tick(group.Key, key, group.Need);
            }
            int ticked = group.Items.Count(item => item.Ticked == true);
            list.Present([new(group.Heading, group.Items) { Columns = group.Columns, Note = group.Need > 1 ? SetupText.Left(group.Need - ticked) : "",
                NoteTone = ticked < group.Need ? SetupTone.Open : SetupTone.Muted }]);
            list.Row(focused)?.GrabFocus();
        }
        _groups.Visible = groups.Count > 0;
    }

    private void Tick(string group, string key, int need)
    {
        if (need > 1 && !_draft.Has(group))
            _draft.Set(group, _detail!.Groups.First(g => g.Key == group).Items.Where(item => item.Ticked == true).Select(item => item.Key));
        _draft.Toggle(group, key, need);
        Describe();
        if (need == 1 && !_act.Disabled && !InputIsMouse) _act.GrabFocus();
    }

    /// <summary>The player uses the mouse, so a press only lights a row.</summary>
    public bool InputIsMouse { get; set; }

    private void Take(string key)
    {
        if (_slot!.Ticks)
        {
            _slot.Tick(key, _draft);
            List(key);
            Enter();
            return;
        }
        if (_slot.AtOnce) { Act(); return; }
        if (InputIsMouse || _detail == null) return;
        if (_groupLists.Values.FirstOrDefault()?.First is { } first)
            (_groupLists.Values.First().Rows.FirstOrDefault(row => row.Item.Ticked == true) ?? first).GrabFocus();
        else if (!_act.Disabled && _options.Row(key)!.Item.Tone == SetupTone.Dim) _act.GrabFocus();
        else Act();
    }

    /// <summary>Tick an option of the open slot, as a press on its row does.</summary>
    public void Press(string key) { if (_slot is { Ticks: true }) Take(key); }

    /// <summary>Do what the button of the lit option does.</summary>
    public void Act()
    {
        if (_act.Disabled || Choice == null || _slot is not { } slot) return;
        if (slot.Act(Choice, _draft)) Done?.Invoke(slot);
    }

    /// <summary>Move the focus back to the options, from inside the details. False when it was already there.</summary>
    public bool StepBack()
    {
        if (GetViewport().GuiGetFocusOwner() is not { } owner || _options.IsAncestorOf(owner) || !IsAncestorOf(owner)) return false;
        Enter();
        return true;
    }

    public void ScrollText(int direction) => _detailScroll.ScrollVertical += (int)(direction * TextScrollStep);

    private Label Word(string text, SetupTone tone, string look = ThemeNames.SetupBody)
    {
        var label = new Label { Text = text, ThemeTypeVariation = look, MouseFilter = MouseFilterEnum.Ignore };
        label.AddThemeColorOverride("font_color", SetupTones.Of(this, tone));
        return label;
    }

    private HBoxContainer Line(string mark, string text, SetupTone tone)
    {
        var line = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore, ThemeTypeVariation = ThemeNames.SetupHeading };
        line.AddChild(Word(mark, tone));
        var words = Word(text, SetupTone.Plain);
        (words.SizeFlagsHorizontal, words.AutowrapMode) = (SizeFlags.ExpandFill, TextServer.AutowrapMode.WordSmart);
        line.AddChild(words);
        return line;
    }

    /// <summary>A label, and the number now with the one after it in green or red.</summary>
    private HBoxContainer Compare(SetupFact fact)
    {
        var line = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore, ThemeTypeVariation = ThemeNames.SetupHeading };
        var label = Word(fact.Label, SetupTone.Muted);
        (label.CustomMinimumSize, label.SizeFlagsVertical) = (new(GetThemeConstant("fact_width", SetupTones.Type), 0), SizeFlags.ShrinkBegin);
        line.AddChild(label);
        bool changed = fact.After.Length > 0 && fact.After != fact.Before;
        var before = Word(fact.Before, fact.After.Length == 0 && fact.Change < 0 ? SetupTone.Down : changed ? SetupTone.Muted : SetupTone.Plain);
        if (!changed) (before.SizeFlagsHorizontal, before.AutowrapMode) = (SizeFlags.ExpandFill, TextServer.AutowrapMode.WordSmart);
        line.AddChild(before);
        if (!changed) return line;
        line.AddChild(Word("→", SetupTone.Muted));
        line.AddChild(Word(fact.After, fact.Change > 0 ? SetupTone.Up : fact.Change < 0 ? SetupTone.Down : SetupTone.Plain));
        return line;
    }
}
