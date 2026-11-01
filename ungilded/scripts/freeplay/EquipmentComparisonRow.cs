using Godot;

namespace Ungilded.Freeplay;

public partial class EquipmentComparisonRow : HBoxContainer
{
    public void Present(string field, string current, string preview, bool heading = false, int change = 0)
    {
        GetNode<Label>("%Field").Text = field;
        GetNode<Label>("%Current").Text = current;
        var value = GetNode<Label>("%Preview");
        value.Text = preview;
        value.AddThemeColorOverride("font_color", !heading && change != 0
            ? GetThemeColor(change > 0 ? "comparison_improved" : "comparison_worsened", "Palette")
            : !heading && current != preview ? GetThemeColor("accent", "Palette")
            : GetThemeColor("font_color", "DetailContext"));
    }
}
