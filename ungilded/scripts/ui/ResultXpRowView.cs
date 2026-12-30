using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>One hero's level and XP on the results screen, with a bar that fills toward the next level.</summary>
public partial class ResultXpRowView : HBoxContainer
{
    public void Render(ResultXpRow row)
    {
        GetNode<TextureRect>("%Face").Texture = HeroPortraits.Face(row.HeroId);
        GetNode<Label>("%Name").Text = row.Name;
        GetNode<FigureLabel>("%Level").Render(new FigureView("Level", $"{row.Level}") { Before = row.Level != row.Was ? $"{row.Was}" : "" });
        GetNode<Label>("%Xp").Text = row.AtMost ? "max" : $"{row.Experience} / {row.Needed} XP";
        GetNode<ProgressBar>("%Bar").Value = row.AtMost ? 1 : (double)row.Experience / row.Needed;
    }
}
