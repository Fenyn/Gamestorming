using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>
/// The hero's actions this turn as large diamonds, with the reaction at the end of the row and a
/// second row naming the condition that changed the count. It heads the command menu, and stands on
/// its own above the hero card while the menu is closed for aiming.
/// </summary>
public partial class ActionTrack : VBoxContainer
{
    /// <summary>Diamond side with up to three actions, and with more, so four keep the menu's width.</summary>
    [Export] public float WideSlot { get; set; } = 38f;
    [Export] public float NarrowSlot { get; set; } = 30f;
    [Export] public int GlyphCell { get; set; } = 2;

    private HBoxContainer _slots = null!;
    private ActionGlyph _reaction = null!;
    private Control _noteRow = null!;
    private Label _note = null!;

    private readonly List<ActionGlyphState> _drawn = new();
    private TurnActionsView _view = new();
    private int _spend;
    private bool _extraPays;

    public Control SlotsPart => _slots;
    public Control ReactionPart => _reaction;

    /// <summary>The diamonds as drawn, left to right. Dev spikes read them.</summary>
    public IReadOnlyList<ActionGlyphState> Drawn => _drawn;
    public string NoteText => _noteRow.Visible ? _note.Text : "";

    public override void _Ready()
    {
        _slots = GetNode<HBoxContainer>("%Slots");
        _reaction = GetNode<ActionGlyph>("%TrackReaction");
        _noteRow = GetNode<Control>("%NoteRow");
        _note = GetNode<Label>("%Note");
        _reaction.TooltipText = UnitInspectPanel.ReactionTooltip;
    }

    public void Render(TurnActionsView view)
    {
        _view = view;
        _reaction.Visible = view.Reaction != ReactionMark.None;
        _reaction.State = view.Reaction == ReactionMark.Ready ? ActionGlyphState.Ready : ActionGlyphState.Spent;
        _noteRow.Visible = view.Note.Length > 0;
        _note.Text = view.Note;
        _noteRow.TooltipText = view.NoteHover;
        Redraw();
    }

    /// <summary>Hollow the actions a hovered order would spend (0 clears).</summary>
    public void Preview(int actions, bool extraPays)
    {
        if (_spend == actions && _extraPays == extraPays) return;
        _spend = actions;
        _extraPays = extraPays;
        Redraw();
    }

    private void Redraw()
    {
        int fromExtra = _extraPays ? Math.Min(_spend, _view.ExtraReady) : 0;
        int fromBase = Math.Min(_spend - fromExtra, _view.Ready);
        _drawn.Clear();
        // The row empties from the right, so the extra action, spent first, stands last.
        Add(ActionGlyphState.Ready, _view.Ready - fromBase);
        Add(ActionGlyphState.Preview, fromBase);
        Add(ActionGlyphState.Spent, _view.Spent);
        Add(ActionGlyphState.Lost, _view.Lost);
        Add(ActionGlyphState.Extra, _view.ExtraReady - fromExtra);
        Add(ActionGlyphState.ExtraPreview, fromExtra);
        Add(ActionGlyphState.Spent, _view.ExtraSpent);
        Add(ActionGlyphState.Lost, _view.ExtraLost);

        while (_slots.GetChildCount() > _drawn.Count)
        {
            var extra = _slots.GetChild(_slots.GetChildCount() - 1);
            _slots.RemoveChild(extra);
            extra.QueueFree();
        }
        while (_slots.GetChildCount() < _drawn.Count)
            _slots.AddChild(new ActionGlyph { Cell = GlyphCell, MouseFilter = MouseFilterEnum.Ignore, SizeFlagsVertical = SizeFlags.ShrinkCenter });
        float side = _drawn.Count > 3 ? NarrowSlot : WideSlot;
        for (int i = 0; i < _drawn.Count; i++)
        {
            var glyph = _slots.GetChild<ActionGlyph>(i);
            glyph.CustomMinimumSize = new Vector2(side, side);
            glyph.State = _drawn[i];
        }
    }

    private void Add(ActionGlyphState state, int count)
    {
        for (int i = 0; i < count; i++) _drawn.Add(state);
    }
}
