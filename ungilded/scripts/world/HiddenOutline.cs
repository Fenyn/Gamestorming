using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>
/// Feeds a field hero's see-through outline. The outline is the sprite's material overlay, whose frame
/// and opacity <see cref="BillboardSpriteAnimator"/> keeps. This node keeps the body's size there, and
/// the frame of the mask pass that marks where the hero shows.
/// </summary>
public partial class HiddenOutline : Node
{
    [Export] public BillboardSpriteAnimator? Sprite { get; set; }

    private ShaderMaterial? _outline;
    private ShaderMaterial? _mask;
    private Texture2D? _frame;

    public override void _Ready()
    {
        _outline = Sprite?.MaterialOverlay as ShaderMaterial;
        if (_outline?.NextPass is not ShaderMaterial authored) return;
        _mask = (ShaderMaterial)authored.Duplicate();
        _outline.NextPass = _mask;
        RenderingServer.FramePreDraw += Refresh;
    }

    public override void _ExitTree()
    {
        if (_mask != null) RenderingServer.FramePreDraw -= Refresh;
    }

    private void Refresh()
    {
        if (Sprite == null || _frame == Sprite.Texture) return;
        _frame = Sprite.Texture;
        _mask!.SetShaderParameter("sprite_tex", _frame);
        _outline!.SetShaderParameter("feet_y", -Sprite.Position.Y);
        _outline.SetShaderParameter("body_height", Sprite.BodyHeight);
    }
}
