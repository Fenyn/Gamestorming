using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>Rows under headings, in one or two columns.</summary>
public partial class SetupList : VBoxContainer
{
    [Export] public PackedScene RowScene { get; set; } = null!;
    [Export] public float CellWidth { get; set; }

    public event Action<string>? Lit;
    public event Action<string>? Pressed;

    private readonly Dictionary<string, SetupRow> _rows = new();
    private readonly Dictionary<string, (bool First, bool Last)> _edges = new();

    public IEnumerable<SetupRow> Rows => _rows.Values;
    public SetupRow? Row(string? key) => key != null && _rows.TryGetValue(key, out var row) ? row : null;
    public SetupRow? First => _rows.Values.FirstOrDefault(row => !row.Item.Idle);

    public void Present(IReadOnlyList<SetupSection> sections)
    {
        foreach (var child in GetChildren()) { RemoveChild(child); child.QueueFree(); }
        _rows.Clear();
        _edges.Clear();
        foreach (var section in sections)
        {
            if (section.Heading.Length > 0 || section.Note.Length > 0 || section.Cells.Count > 0) AddChild(Heading(section));
            Container box = section.Columns > 1 ? new GridContainer { Columns = section.Columns } : new VBoxContainer();
            box.ThemeTypeVariation = section.Columns > 1 ? ThemeNames.SetupGrid : ThemeNames.SetupRows;
            AddChild(box);
            bool leads = section.Items.Any(item => item.Lead.Length > 0);
            for (int n = 0; n < section.Items.Count; n++)
            {
                var item = section.Items[n];
                var row = RowScene.Instantiate<SetupRow>();
                row.SizeFlagsHorizontal = SizeFlags.ExpandFill;
                row.Present(item, leads, section.Columns > 1);
                box.AddChild(row);
                row.FocusEntered += () => Lit?.Invoke(item.Key);
                row.Pressed += () => Pressed?.Invoke(item.Key);
                _rows[item.Key] = row;
                _edges[item.Key] = (n % section.Columns == 0, n % section.Columns == section.Columns - 1 || n == section.Items.Count - 1);
            }
        }
    }

    public void Mark(string? key) { foreach (var (id, row) in _rows) row.Marked = id == key; }

    /// <summary>Where the left and right arrows go from the edges of the list. Null stays put.</summary>
    public void Border(Control? left, Control? right)
    {
        foreach (var (key, row) in _rows)
        {
            if (_edges[key].First) row.FocusNeighborLeft = row.GetPathTo(left ?? row);
            if (_edges[key].Last) row.FocusNeighborRight = row.GetPathTo(right ?? row);
        }
    }

    private HBoxContainer Heading(SetupSection section)
    {
        var line = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore, ThemeTypeVariation = ThemeNames.SetupHeading };
        line.AddChild(Word(section.Heading, SetupTone.Muted, expand: true));
        if (section.Note.Length > 0 && section.Cells.Count == 0) line.AddChild(Word(section.Note, section.NoteTone));
        foreach (string cell in section.Cells)
        {
            var title = Word(cell, SetupTone.Muted);
            (title.CustomMinimumSize, title.HorizontalAlignment) = (new(CellWidth, 0), HorizontalAlignment.Center);
            line.AddChild(title);
        }
        return line;
    }

    private Label Word(string text, SetupTone tone, bool expand = false)
    {
        var label = new Label { Text = text, ThemeTypeVariation = ThemeNames.SetupSmall, MouseFilter = MouseFilterEnum.Ignore };
        if (expand) label.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        SetupTones.Paint(this, label, tone);
        return label;
    }
}
