using Godot;

namespace Ungilded.UI;

/// <summary>A fighter's framed face on the roll panel, in the colour of its side. A fighter with no
/// portrait shows its initial.</summary>
public partial class RollFaceView : PanelContainer
{
    [Export] public StyleBox AllyFrame { get; set; } = null!;
    [Export] public StyleBox EnemyFrame { get; set; } = null!;

    public RollFighter? Side { get; private set; }

    public void Render(RollFighter? side)
    {
        Side = side;
        Visible = side != null;
        if (side == null) return;
        AddThemeStyleboxOverride("panel", side.Enemy ? EnemyFrame : AllyFrame);
        var face = GetNode<TextureRect>("%Texture");
        var initial = GetNode<Label>("%Initial");
        face.Texture = side.Face;
        initial.Visible = side.Face == null;
        initial.Text = side.Name.Length > 0 ? side.Name[..1] : "";
        RollTone.Paint(initial, side.Enemy ? UiColors.LogEnemy : UiColors.LogAlly);
    }
}
