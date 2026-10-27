using Godot;

namespace Ungilded.Freeplay;

/// <summary>One stat on the expedition strip: a small label over a large value, with an optional
/// progress bar under it.</summary>
public partial class RunStatTile : PanelContainer
{
    [Export] public string Key { get; set; } = "";

    private Label _value = null!;
    private ProgressBar _bar = null!;

    public override void _Ready()
    {
        GetNode<Label>("%Key").Text = Key;
        _value = GetNode<Label>("%Value");
        _bar = GetNode<ProgressBar>("%Bar");
    }

    /// <summary>Show <paramref name="value"/>. A <paramref name="progress"/> from 0 to 1 shows the
    /// bar; null hides it.</summary>
    public void Present(string value, float? progress = null, string tooltip = "")
    {
        _value.Text = value;
        _bar.Visible = progress != null;
        _bar.Value = (progress ?? 0) * _bar.MaxValue;
        TooltipText = tooltip;
    }
}
