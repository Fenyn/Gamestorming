using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>A column of <see cref="PartyRow"/>s with one lit. The mouse lights the row under it while
/// <see cref="Active"/>, and a click chooses at any time.</summary>
public partial class PartyRowList : VBoxContainer
{
    [Export] public PackedScene RowScene { get; set; } = null!;

    public event Action<int>? Lit;
    public event Action<int>? Chosen;

    private readonly List<PartyRow> _rows = new();

    public int Index { get; private set; }
    public bool Active { get; set; } = true;
    public IReadOnlyList<PartyRow> Rows => _rows;

    /// <summary>Rebuild the rows and light <paramref name="index"/>, or the nearest row to it.</summary>
    public void SetRows(int count, Action<PartyRow, int> fill, int index = 0)
    {
        foreach (var row in _rows)
        {
            RemoveChild(row);
            row.QueueFree();
        }
        _rows.Clear();
        for (int i = 0; i < count; i++)
        {
            int at = i;
            var row = RowScene.Instantiate<PartyRow>();
            AddChild(row);
            fill(row, i);
            row.MouseEntered += () => { if (Active) Light(at); };
            row.Pressed += () => { Light(at); Chosen?.Invoke(at); };
            _rows.Add(row);
        }
        Light(Math.Clamp(index, 0, Math.Max(0, count - 1)));
    }

    public void Light(int index)
    {
        Index = index;
        for (int i = 0; i < _rows.Count; i++) _rows[i].Lit = i == index;
        if (index < _rows.Count) Lit?.Invoke(index);
    }

    /// <summary>Light the next row that way, from the last round to the first.</summary>
    public void Step(int by)
    {
        if (_rows.Count > 0) Light(Mathf.PosMod(Index + by, _rows.Count));
    }

    public void Choose()
    {
        if (Index < _rows.Count) Chosen?.Invoke(Index);
    }
}
