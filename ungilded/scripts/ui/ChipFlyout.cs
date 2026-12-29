using System;
using System.Collections.Generic;
using System.Linq;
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
    /// <summary>The most actions the entry can cost, when the player picks the count after pressing it.</summary>
    public int MaxActionCost { get; init; }
    /// <summary>Cost in words, already formatted by the caller. Used in the tooltip always, and on
    /// the chip itself when <see cref="ActionCost"/> resolved to no pip count.</summary>
    public string CostText { get; init; } = "";
    /// <summary>The entry is a reaction: an arrow stands in place of the cost pips.</summary>
    public bool Reaction { get; init; }
    /// <summary>Short badge drawn before the cost (empty/null = no badge).</summary>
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

    /// <summary>Raised with 1 or -1 when the wheel turns over a chip that carries a detail card.</summary>
    public event Action<int>? ChipScrolled;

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

    /// <summary>Styles of a cell in a table or a column sheet.</summary>
    [Export] public StyleBox? CellStyle { get; set; }
    [Export] public StyleBox? CellHoverStyle { get; set; }
    [Export] public float CellHeight { get; set; } = 31f;
    [Export] public Vector2 CellIconSize { get; set; } = new(24, 24);
    [Export] public Vector2 CellPipSize { get; set; } = new(11, 11);
    [Export] public float CellInset { get; set; } = 4f;
    [Export] public Vector2I CellGap { get; set; } = new(5, 3);

    /// <summary>Widest cell of a spell table, and narrowest cell of the other sheets.</summary>
    [Export] public float TableCellWidth { get; set; } = 248f;
    [Export] public float SheetCellWidth { get; set; } = 268f;

    /// <summary>Space between a sheet and the panel's border.</summary>
    [Export] public int SheetMargin { get; set; } = 8;

    /// <summary>Width of a table's row labels.</summary>
    [Export] public float RowLabelWidth { get; set; } = 96f;

    /// <summary>The most rows one column of a sheet holds before it continues in a new column.</summary>
    [Export] public int SheetRows { get; set; } = 9;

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
        if (Rows && MaxRows > 0) height = Mathf.Min(height, Mathf.Max(HeightOfFirstRows(MaxRows), _sheetHeight));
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

    /// <summary>The chips shown now, in menu order.</summary>
    public IReadOnlyList<(Button Chip, ChipSpec Spec)> Chips => _chips;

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
        _sheetHeight = 0;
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

    /// <summary>The tallest an open sheet may draw before it scrolls; 0 while none is open.</summary>
    private float _sheetHeight;

    /// <summary>Lay entries out in labelled rows of <paramref name="columns"/> equal cells inside
    /// <paramref name="maxWidth"/>. An entry whose name needs more takes two cells. A row with more
    /// entries wraps under itself, with the label on its first line.</summary>
    public void AddTable(IReadOnlyList<(string Label, IReadOnlyList<ChipSpec> Specs)> rows, int columns, float maxWidth)
    {
        var table = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
        table.AddThemeConstantOverride("separation", CellGap.Y);
        AddSheetRoot(table);
        float room = maxWidth - FrameWidth - RowLabelWidth - columns * CellGap.X;
        float width = Mathf.Min(TableCellWidth, Mathf.Floor(room / columns));
        // Pixels lost to rounding go to the labels, so a full table ends exactly on the margin.
        float labelWidth = RowLabelWidth + (width < TableCellWidth ? Mathf.Floor(room - columns * width) : 0);
        foreach (var (label, specs) in rows)
        {
            HBoxContainer? line = null;
            int used = 0;
            foreach (var spec in specs)
            {
                line ??= TableLine(table, label, labelWidth);
                var chip = AddChip(line, spec, width)!;
                int span = columns > 1 && NaturalWidth(chip) > width ? 2 : 1;
                if (used + span > columns)
                {
                    line.RemoveChild(chip);
                    line = TableLine(table, "", labelWidth);
                    line.AddChild(chip);
                    used = 0;
                }
                SetCellWidth(chip, span * width + (span - 1) * CellGap.X);
                used += span;
            }
        }
        // The panel keeps every column's width when no row fills them all.
        table.CustomMinimumSize = new Vector2(labelWidth + columns * (width + CellGap.X), 0);
    }

    private HBoxContainer TableLine(Container table, string label, float labelWidth)
    {
        var line = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
        line.AddThemeConstantOverride("separation", CellGap.X);
        line.AddChild(HeaderLabel(label, labelWidth, HorizontalAlignment.Right));
        table.AddChild(line);
        return line;
    }

    private static void SetCellWidth(Button chip, float width)
    {
        if (chip is CaptionButton cell) cell.FixedWidth = width;
        chip.CustomMinimumSize = chip.CustomMinimumSize with { X = width };
    }

    /// <summary>Lay entries out in columns, each under its header, starting a new column after
    /// <see cref="SheetRows"/> entries.</summary>
    public void AddSheet(IReadOnlyList<(string Header, IReadOnlyList<ChipSpec> Specs)> groups, float maxWidth, int rowsPerColumn = 0)
    {
        var cells = new List<List<Button>>();
        int rows = rowsPerColumn > 0 ? rowsPerColumn : SheetRows;
        bool headed = false;
        foreach (var (header, _) in groups) headed |= header.Length > 0;
        var sheet = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
        sheet.AddThemeConstantOverride("separation", CellGap.X);
        foreach (var (header, specs) in groups)
            for (int start = 0; start < specs.Count; start += rows)
            {
                var column = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
                column.AddThemeConstantOverride("separation", CellGap.Y);
                if (headed) column.AddChild(HeaderLabel(start == 0 ? header : "", 0, HorizontalAlignment.Left));
                sheet.AddChild(column);
                cells.Add(new());
                for (int i = start; i < Math.Min(start + rows, specs.Count); i++) cells[^1].Add(AddChip(column, specs[i], SheetCellWidth)!);
            }
        AddSheetRoot(sheet);
        FitCells(cells, SheetCellWidth, maxWidth - (cells.Count - 1) * CellGap.X - FrameWidth);
    }

    /// <summary>What the sheet's margin and the panel's border take from its width.</summary>
    private float FrameWidth => 2 * SheetMargin + GetThemeStylebox("panel").GetMinimumSize().X;

    /// <summary>Widen each column to its longest entry. Past <paramref name="budget"/> the widest
    /// columns give way first. Runs once the sheet is in the tree, where labels know their font.</summary>
    private void FitCells(List<List<Button>> columns, float least, float budget)
    {
        var natural = new float[columns.Count];
        for (int c = 0; c < natural.Length; c++)
            foreach (var chip in columns[c]) natural[c] = Mathf.Max(natural[c], NaturalWidth(chip));
        var widths = natural.Select(w => Mathf.Max(w, least)).ToArray();
        if (widths.Sum() > budget)
        {
            float cap = natural.Max();
            while (cap > 1 && natural.Sum(w => Mathf.Min(w, cap)) > budget) cap--;
            float spare = Mathf.Max(0, budget - natural.Sum(w => Mathf.Min(w, cap))) / natural.Length;
            widths = natural.Select(w => Mathf.Floor(Mathf.Min(w, cap) + spare)).ToArray();
        }
        for (int c = 0; c < widths.Length; c++)
            foreach (var chip in columns[c])
                SetCellWidth(chip, widths[c]);
    }

    private float NaturalWidth(Button chip)
    {
        var name = chip.GetNode<Label>("%NameLabel");
        float text = name.GetThemeFont("font").GetStringSize(name.Text, HorizontalAlignment.Left, -1, name.GetThemeFontSize("font_size")).X;
        float rest = chip.GetNode<Control>("Content").GetCombinedMinimumSize().X - name.GetCombinedMinimumSize().X;
        return Mathf.Ceil(rest + text) + 2 * CellInset + 1;
    }

    private void AddSheetRoot(Control root)
    {
        var frame = new MarginContainer { MouseFilter = MouseFilterEnum.Ignore };
        foreach (string side in new[] { "margin_left", "margin_top", "margin_right", "margin_bottom" })
            frame.AddThemeConstantOverride(side, SheetMargin);
        frame.AddChild(root);
        _sheetHeight = MaxRows * (CellHeight + CellGap.Y) + 2 * SheetMargin;
        _column.AddChild(frame);
    }

    private Label HeaderLabel(string text, float width, HorizontalAlignment alignment) => new()
    {
        Text = text, ThemeTypeVariation = TextVariation, HorizontalAlignment = alignment,
        VerticalAlignment = VerticalAlignment.Center, CustomMinimumSize = new Vector2(width, 0),
    };

    /// <summary>Instance one chip into a flow returned by <see cref="AddFlow"/>.</summary>
    public void AddChip(Container parent, ChipSpec spec) => AddChip(parent, spec, 0);

    private Button? AddChip(Container parent, ChipSpec spec, float cellWidth)
    {
        if (ChipScene == null)
        {
            GD.PushError("[ChipFlyout] ChipScene is not assigned.");
            return null;
        }

        var chip = ChipScene.Instantiate<Button>();
        if (cellWidth > 0) StyleCell(chip, cellWidth);
        else if (Rows)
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
        if (cellWidth > 0)
        {
            nameLabel.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            nameLabel.TextOverrunBehavior = TextServer.OverrunBehavior.TrimEllipsis;
        }
        if (!spec.Enabled) nameLabel.ThemeTypeVariation = DisabledVariation;

        // Cost pips: one diamond per action. A cost the caller could not resolve to an action count
        // falls back to the raw text, dim.
        var pipRow = chip.GetNode<PipRow>("%PipRow");
        var reaction = chip.GetNode<Control>("%ReactionMark");
        reaction.Visible = spec.Reaction;
        reaction.Modulate = reaction.Modulate with { A = spec.Enabled ? 1f : DisabledIconAlpha };
        pipRow.Visible = !spec.Reaction;
        if (spec.MaxActionCost > spec.ActionCost)
        {
            pipRow.SetCostRange(spec.ActionCost, spec.MaxActionCost, spec.Enabled);
        }
        else if (spec.ActionCost > 0)
        {
            pipRow.SetCost(spec.ActionCost, spec.Enabled);
        }
        else if (!spec.Reaction && !string.IsNullOrEmpty(spec.CostText))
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

        // The controller lights a chip by focus. The mouse never leaves one focused.
        Settings.KeyBindings.Watch(chip, () =>
        {
            bool pad = Devices.InputDevice.PadActive;
            chip.FocusMode = pad ? FocusModeEnum.All : FocusModeEnum.None;
            chip.GetNode<Control>("%ChipKeycap").Visible = spec.KeyText.Length > 0 && !pad;
        });
        chip.GetNode<Label>("%ChipKeyLabel").Text = spec.KeyText;

        chip.Pressed += () => ChipPressed?.Invoke(spec);
        chip.MouseEntered += () => ChipHovered?.Invoke(spec);
        chip.MouseExited += () => ChipHovered?.Invoke(null);
        chip.FocusEntered += () => ChipHovered?.Invoke(spec);
        chip.FocusExited += () => ChipHovered?.Invoke(null);
        if (spec.Card != null) chip.GuiInput += @event => OnChipWheel(chip, @event);
        parent.AddChild(chip);
        chip.AddThemeStyleboxOverride("focus", chip.GetThemeStylebox("hover"));
        _chips.Add((chip, spec));
        return chip;
    }

    private void OnChipWheel(Control chip, InputEvent @event)
    {
        if (@event is not InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.WheelUp or MouseButton.WheelDown } wheel) return;
        ChipScrolled?.Invoke(wheel.ButtonIndex == MouseButton.WheelDown ? 1 : -1);
        chip.AcceptEvent();
    }

    private void StyleCell(Button chip, float width)
    {
        chip.ThemeTypeVariation = RowVariation;
        if (CellStyle != null)
            foreach (string state in new[] { "normal", "disabled", "focus" }) chip.AddThemeStyleboxOverride(state, CellStyle);
        if (CellHoverStyle != null)
            foreach (string state in new[] { "hover", "pressed", "hover_pressed" }) chip.AddThemeStyleboxOverride(state, CellHoverStyle);
        chip.CustomMinimumSize = new Vector2(width, CellHeight);
        if (chip is CaptionButton cell)
        {
            cell.FillRow = true;
            cell.FixedWidth = width;
            cell.RowInset = CellInset;
        }
        chip.GetNode<TextureRect>("%ChipIcon").CustomMinimumSize = CellIconSize;
        chip.GetNode<Control>("Content/Spacer").Visible = false;
        chip.GetNode<HBoxContainer>("Content").AddThemeConstantOverride("separation", 5);
        chip.GetNode<PipRow>("%PipRow").PipSize = CellPipSize;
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
