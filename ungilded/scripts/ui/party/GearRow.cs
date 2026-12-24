using Godot;

namespace Ungilded.UI;

/// <summary>One item on the status page: its picture, name, damage or wear, and attack bonus. Bombs show
/// one small picture each, or the count where those don't fit or have no picture.</summary>
public partial class GearRow : HBoxContainer
{
    /// <summary>Width the name and the small pictures share.</summary>
    [Export] public float NameLineWidth { get; set; }

    public void Show(GearLine line, Texture2D? picture)
    {
        var name = GetNode<Label>("%Name");
        var pips = GetNode<ItemPips>("%Pips");
        var count = GetNode<Label>("%Count");
        var bar = GetNode<ProgressBar>("%Wear");
        var attack = GetNode<Label>("%Attack");
        name.Text = line.Name;
        TooltipText = line.Hover;
        GetNode<TextureRect>("%Picture").Texture = picture;
        GetNode<Label>("%Detail").Text = line.Detail;
        attack.Text = line.Attack is { } bonus ? HeroSheet.Signed(bonus) : "";
        bar.Visible = line.Wear != null;
        if (line.Wear is { } wear) (bar.MaxValue, bar.Value) = (wear.Max, wear.Now);
        bool drawn = picture != null && line.Count > 0 && name.GetMinimumSize().X + pips.WidthOf(line.Count) <= NameLineWidth;
        pips.Visible = drawn;
        if (drawn) pips.Show(picture!, line.Count);
        count.Visible = line.Count > 0 && !drawn;
        count.Text = $"x{line.Count}";
    }
}
