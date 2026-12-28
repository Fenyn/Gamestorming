using Godot;

namespace Ungilded.UI;

/// <summary>The breakdown of a figure in the log: a value and a label on each row, the sum under a rule.</summary>
public partial class CombatLogTip : PanelContainer
{
    [Export] public GridContainer Parts { get; set; } = null!;
    [Export] public Control Rule { get; set; } = null!;
    [Export] public Label SumValue { get; set; } = null!;
    [Export] public Label SumLabel { get; set; } = null!;
    [Export] public LabelSettings ValueStyle { get; set; } = null!;
    [Export] public LabelSettings PartStyle { get; set; } = null!;

    /// <summary>Show <paramref name="tip"/> with its bottom right corner at <paramref name="corner"/>.</summary>
    public void Open(LogTip tip, Color sumColor, Vector2 corner)
    {
        foreach (var child in Parts.GetChildren()) { Parts.RemoveChild(child); child.QueueFree(); }
        for (int i = 0; i < tip.Rows.Count - 1; i++)
        {
            Parts.AddChild(new Label
            {
                Text = tip.Rows[i].Value, LabelSettings = ValueStyle, HorizontalAlignment = HorizontalAlignment.Right,
                CustomMinimumSize = new Vector2(SumValue.CustomMinimumSize.X, 0),
            });
            Parts.AddChild(new Label { Text = tip.Rows[i].Label, LabelSettings = PartStyle });
        }
        (SumValue.Text, SumLabel.Text) = tip.Rows[^1];
        SumValue.Modulate = sumColor;
        SumValue.Visible = SumValue.Text.Length > 0;
        Parts.Visible = Rule.Visible = tip.Rows.Count > 1;
        Visible = true;
        ResetSize();
        GlobalPosition = new Vector2(corner.X - Size.X, Mathf.Max(0, corner.Y - Size.Y)).Round();
    }
}
