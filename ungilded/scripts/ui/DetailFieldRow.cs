using Godot;

namespace Ungilded.UI;

public readonly record struct DetailFieldValue(string Label, string Value);

/// <summary>A muted field name beside a separately wrapping value.</summary>
public partial class DetailFieldRow : HBoxContainer
{
    private DetailFieldValue _field;
    private float _labelWidth;

    public override void _Ready() => Render();

    public void Present(DetailFieldValue field, float labelWidth = 0)
    {
        _field = field;
        _labelWidth = labelWidth;
        if (IsNodeReady()) Render();
    }

    private void Render()
    {
        var label = GetNode<Label>("%FieldLabel");
        label.Text = _field.Label;
        if (_labelWidth > 0) label.CustomMinimumSize = new Vector2(_labelWidth, label.CustomMinimumSize.Y);
        GetNode<Label>("%FieldValue").Text = _field.Value;
    }
}
