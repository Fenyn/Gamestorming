using Godot;

namespace Ungilded.UI;

/// <summary>A heading in the opened log: a round, or a turn with the fighter's face.</summary>
public partial class CombatLogHeading : PanelContainer
{
    [Export] public TextureRect? Face { get; set; }
    [Export] public Label Title { get; set; } = null!;

    public void Render(string title, Color? color = null, Texture2D? face = null)
    {
        Title.Text = title;
        if (color is { } ink) Title.AddThemeColorOverride("font_color", ink);
        if (Face != null) Face.Texture = face;
    }
}
