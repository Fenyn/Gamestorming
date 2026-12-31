using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>
/// Feeds a field hero's see-through outline. The outline is the sprite's material overlay, whose frame
/// and opacity <see cref="BillboardSpriteAnimator"/> keeps, as it does for the mask and the dark edge after
/// it. This node keeps the body's size there.
/// </summary>
public partial class HiddenOutline : Node
{
    [Export] public BillboardSpriteAnimator? Sprite { get; set; }

    private ShaderMaterial? _outline;
    private Texture2D? _frame;

    public override void _Ready()
    {
        _outline = Sprite?.MaterialOverlay as ShaderMaterial;
        if (_outline == null) return;
        RenderingServer.FramePreDraw += Refresh;
    }

    public override void _ExitTree()
    {
        if (_outline != null) RenderingServer.FramePreDraw -= Refresh;
    }

    private void Refresh()
    {
        if (Sprite == null || _frame == Sprite.Texture) return;
        _frame = Sprite.Texture;
        _outline!.SetShaderParameter("feet_y", -Sprite.Position.Y);
        _outline.SetShaderParameter("body_height", Sprite.BodyHeight);
    }
}
