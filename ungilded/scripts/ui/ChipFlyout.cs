using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// One entry a <see cref="ChipFlyout"/> draws as a chip. Pure data: the flyout knows nothing about
/// what an entry means, only how to draw it and what to hand back when it is pressed.
/// <see cref="Id"/> plus <see cref="Variant"/> are the caller's payload, echoed on
/// <see cref="ChipFlyout.ChipPressed"/>.
/// </summary>
public sealed record ChipSpec
{
    public required string Id { get; init; }
    /// <summary>Second payload field for callers whose entries come in variants (-1 = none).</summary>
    public int Variant { get; init; } = -1;
    public required string Name { get; init; }
    public Texture2D? Icon { get; init; }
    /// <summary>Actions the entry costs, drawn as that many cost pips. 0 or less falls back to
    /// <see cref="CostText"/> drawn as dim text.</summary>
    public int ActionCost { get; init; }
    /// <summary>Cost in words, already formatted by the caller. Used in the tooltip always, and on
    /// the chip itself when <see cref="ActionCost"/> resolved to no pip count.</summary>
    public string CostText { get; init; } = "";
    /// <summary>Short badge drawn after the cost (empty/null = no badge).</summary>
    public string? BadgeText { get; init; }
    /// <summary>False greys the chip out and blocks the press.</summary>
    public bool Enabled { get; init; }
    /// <summary>Optional third tooltip part after name and cost.</summary>
    public string Detail { get; init; } = "";
    /// <summary>Optional one-line description, its own tooltip line.</summary>
    public string Description { get; init; } = "";
    /// <summary>Why a disabled chip is greyed out; appends as an "Unavailable: reason" line.</summary>
    public string UnavailableReason { get; init; } = "";
    /// <summary>The hotkey bound to the entry, drawn as a keycap at the row's end. Empty draws none.</summary>
    public string KeyText { get; init; } = "";
    /// <summary>The detail card the owner shows on hover. A chip with a card keeps only the
    /// "Unavailable" line in its tooltip.</summary>
    public Ungilded.Data.ActionDetail? Card { get; init; }
}

/// <summary>
/// Reusable chip panel: a column of optional section headers over centered chip flows. Hosts any
/// list of <see cref="ChipSpec"/> — it holds no combat, spell or skill knowledge, and it neither
/// shows nor hides itself. The owner clears it, adds sections and flows, fills them with chips,
/// and listens on <see cref="ChipPressed"/> for the pressed spec.
/// </summary>
public partial class ChipFlyout : PanelContainer
{
    /// <summary>Raised with the spec of the pressed chip. The owner decides what that means and
    /// whether the panel closes.</summary>
    public event Action<ChipSpec>? ChipPressed;

    /// <summary>Raised with the spec under the pointer, and with null when the pointer leaves it.</summary>
    public event Action<ChipSpec?>? ChipHovered;

    /// <summary>Chip scene instanced per entry. Assigned in the scene that hosts the flyout.</summary>
    [Export] public PackedScene? ChipScene { get; set; }

    /// <summary>Pixels between chips in a flow, across and down.</summary>
    [Export] public int ChipGap { get; set; } = 5;

    /// <summary>Icon opacity on a chip that cannot be used now.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float DisabledIconAlpha { get; set; } = 0.45f;

    /// <summary>Style of section headers and cost text.</summary>
    [Export] public StringName TextVariation { get; set; } = ThemeNames.HintLabel;

    /// <summary>Style of a disabled chip's labels.</summary>
    [Export] public StringName DisabledVariation { get; set; } = ThemeNames.CaptionDisabled;

    /// <summary>Draw each entry as a full-width menu row (FFT's sub-menu): icon, name and hotkey at
    /// the left, cost pips at the right, stacked with no gap. Off, entries flow as centred chips.</summary>
    [Export] public bool Rows { get; set; }

    /// <summary>Row style and height in rows mode; the command menu's own row style.</summary>
    [Export] public StringName RowVariation { get; set; } = ThemeNames.CommandButton;
    [Export] public float RowHeight { get; set; } = 44f;

    /// <summary>Icon size in rows mode, where the icon leads the row.</summary>
    [Export] public Vector2 RowIconSize { get; set; } = new(28, 28);

    /// <summary>In rows mode, the most rows shown before the list scrolls. 0 shows every row.</summary>
    [Export] public int MaxRows { get; set; }

    private VBoxContainer _column = null!;
    private ScrollContainer _scroll = null!;
    private readonly List<(Button Chip, ChipSpec Spec)> _chips = new();

    public override void _Ready()
    {
        _column = GetNode<VBoxContainer>("%Column");
        _scroll = GetNode<ScrollContainer>("%Scroll");
        // A scrolling container reports no height of its own, so the list's height is set here:
        // all of it, or MaxRows rows.
        _column.MinimumSizeChanged += FitScroll;
    }

    private void FitScroll()
    {
        float height = _column.GetCombinedMinimumSize().Y;
        if (Rows && MaxRows > 0) height = Mathf.Min(height, HeightOfFirstRows(MaxRows));
        _scroll.CustomMinimumSize = _scroll.CustomMinimumSize with { Y = height };
    }

    /// <summary>The column's height down to the end of its <paramref name="rows"/>th row, section
    /// headers and separation included, so the cut falls between rows.</summary>
    private float HeightOfFirstRows(int rows)
    {
        float separation = _column.GetThemeConstant("separation");
        float height = 0;
        foreach (var child in _column.GetChildren())
        {
            if (child is not Control part || !part.Visible) continue;
            if (height > 0) height += separation;
            if (part is not VBoxContainer list)
            {
                height += part.GetCombinedMinimumSize().Y;
                continue;
            }
            int count = list.GetChildCount();
            if (count >= rows) return height + rows * RowHeight;
            height += count * RowHeight;
            rows -= count;
        }
        return height;
    }

    /// <summary>The spec of the shown chip under a global point, or null.</summary>
    public ChipSpec? SpecAt(Vector2 globalPoint)
    {
        if (!IsVisibleInTree()) return null;
        foreach (var (chip, spec) in _chips)
            if (chip.GetGlobalRect().HasPoint(globalPoint)) return spec;
        return null;
    }

    /// <summary>Drop every section and chip. The owner rebuilds from scratch on each state change.</summary>
    public void Clear()
    {
        _chips.Clear();
        foreach (var child in _column.GetChildren())
        {
            _column.RemoveChild(child);
            child.QueueFree();
        }
    }

    /// <summary>Add a centered HintLabel header. The owner omits it for an unlabelled flow.</summary>
    public void AddSection(string header)
        => _column.AddChild(new Label
        {
            Text = header,
            ThemeTypeVariation = TextVariation,
            HorizontalAlignment = HorizontalAlignment.Center,
        });

    /// <summary>Add a centered wrapping row and return it, to be filled with
    /// <see cref="AddChip"/>.</summary>
    public Container AddFlow()
    {
        if (Rows)
        {
            var list = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
            list.AddThemeConstantOverride("separation", 0);
            _column.AddChild(list);
            return list;
        }
        var flow = new HFlowContainer { Alignment = FlowContainer.AlignmentMode.Center };
        flow.AddThemeConstantOverride("h_separation", ChipGap);
        flow.AddThemeConstantOverride("v_separation", ChipGap);
        _column.AddChild(flow);
        return flow;
    }

    /// <summary>Instance one chip into a flow returned by <see cref="AddFlow"/>.</summary>
    public void AddChip(Container parent, ChipSpec spec)
    {
        if (ChipScene == null)
        {
            GD.PushError("[ChipFlyout] ChipScene is not assigned.");
            return;
        }

        var chip = ChipScene.Instantiate<Button>();
        if (Rows)
        {
            chip.ThemeTypeVariation = RowVariation;
            chip.CustomMinimumSize = chip.CustomMinimumSize with { Y = RowHeight };
            chip.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            if (chip is CaptionButton row) row.FillRow = true;
            chip.GetNode<TextureRect>("%ChipIcon").CustomMinimumSize = RowIconSize;
        }
        chip.Disabled = !spec.Enabled;
        chip.TooltipText = BuildChipTooltip(spec);
        var icon = chip.GetNode<TextureRect>("%ChipIcon");
        icon.Texture = spec.Icon;
        icon.Visible = spec.Icon != null;
        icon.Modulate = icon.Modulate with { A = spec.Enabled ? 1f : DisabledIconAlpha };

        // Internal labels don't track the button's disabled font color (same as the bar captions)
        // — chips are rebuilt on every state change, so the variation is set once at build time.
        var nameLabel = chip.GetNode<Label>("%NameLabel");
        nameLabel.Text = spec.Name;
        if (!spec.Enabled) nameLabel.ThemeTypeVariation = DisabledVariation;

        // Cost pips: one square per action. A cost the caller could not resolve to an action count
        // falls back to the raw text, dim.
        var pipRow = chip.GetNode<PipRow>("%PipRow");
        if (spec.ActionCost > 0)
        {
            pipRow.SetCost(spec.ActionCost, spec.Enabled);
        }
        else if (!string.IsNullOrEmpty(spec.CostText))
        {
            var costLabel = new Label
            {
                Text = spec.CostText,
                ThemeTypeVariation = TextVariation,
                MouseFilter = MouseFilterEnum.Ignore,
            };
            if (!spec.Enabled) costLabel.ThemeTypeVariation = DisabledVariation;
            pipRow.AddChild(costLabel);
        }

        var badgeLabel = chip.GetNode<Label>("%SlotLabel");
        badgeLabel.Visible = !string.IsNullOrEmpty(spec.BadgeText);
        badgeLabel.Text = spec.BadgeText ?? "";
        if (!spec.Enabled) badgeLabel.ThemeTypeVariation = DisabledVariation;

        chip.GetNode<Control>("%ChipKeycap").Visible = spec.KeyText.Length > 0;
        chip.GetNode<Label>("%ChipKeyLabel").Text = spec.KeyText;

        chip.Pressed += () => ChipPressed?.Invoke(spec);
        chip.MouseEntered += () => ChipHovered?.Invoke(spec);
        chip.MouseExited += () => ChipHovered?.Invoke(null);
        parent.AddChild(chip);
        _chips.Add((chip, spec));
    }

    /// <summary>Name, cost in words, and the caller's detail part on one line; the description on
    /// its own line when there is one. A disabled chip's <see cref="ChipSpec.UnavailableReason"/>
    /// (empty otherwise) appends as a final "Unavailable: reason" line so the grey-out always
    /// explains itself.</summary>
    private static string BuildChipTooltip(ChipSpec spec)
    {
        if (spec.Card != null)
            return string.IsNullOrEmpty(spec.UnavailableReason) ? "" : $"Unavailable: {spec.UnavailableReason}";
        var parts = new List<string> { spec.Name, spec.CostText };
        if (!string.IsNullOrEmpty(spec.Detail))
            parts.Add(spec.Detail);

        string tooltip = string.Join(" · ", parts);
        if (!string.IsNullOrEmpty(spec.Description))
            tooltip += $"\n{spec.Description}";
        if (!string.IsNullOrEmpty(spec.UnavailableReason))
            tooltip += $"\nUnavailable: {spec.UnavailableReason}";
        return tooltip;
    }
}
