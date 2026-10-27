using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>A reusable set of aligned detail rows without an additional panel.</summary>
public partial class DetailFieldGroup : VBoxContainer
{
    [Export] public PackedScene RowScene { get; set; } = null!;
    [Export] public float FieldLabelWidth { get; set; }

    private DetailFieldValue[] _fields = [];
    private readonly List<DetailFieldRow> _rows = new();

    public override void _Ready() => Render();

    public void Present(IEnumerable<DetailFieldValue> fields)
    {
        _fields = fields.Where(field => !string.IsNullOrWhiteSpace(field.Value)).ToArray();
        Visible = _fields.Length > 0;
        if (IsNodeReady()) Render();
    }

    private void Render()
    {
        while (_rows.Count < _fields.Length)
        {
            var row = RowScene.Instantiate<DetailFieldRow>();
            AddChild(row);
            _rows.Add(row);
        }
        for (int i = 0; i < _rows.Count; i++)
        {
            _rows[i].Visible = i < _fields.Length;
            if (_rows[i].Visible) _rows[i].Present(_fields[i], FieldLabelWidth);
        }
    }
}
