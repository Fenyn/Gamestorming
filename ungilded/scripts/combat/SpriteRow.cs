using Godot;
using Ungilded.Data;
using Ungilded.Terrain;

namespace Ungilded.Combat;

/// <summary>
/// Draws one <see cref="EnemySpriteRow"/> of a body at its own depth, so a creature that shares the body's
/// squares stands between the rows. It shows the frame its <see cref="BillboardSpriteAnimator"/> is on and
/// has no state of its own. As a child sprite it takes the body's tint, place and scale from the engine.
/// </summary>
public partial class SpriteRow : Sprite3D
{
    private readonly EnemySpriteRow _art;
    private readonly EnemySpriteDefinition _body;

    /// <summary>Metres from the feet to the middle of a hero's canvas. A billboard has one depth, that of its middle,
    /// so a row takes a hero's: then only the place on the ground decides who is in front.</summary>
    private const float HeroMiddle = 0.6f;

    /// <summary>How far in front a thing must be, in metres, for the see-through outline to show behind it. A creature
    /// among the rows is nearer than this, and a wall is not.</summary>
    private const float SharedDepth = 0.9f;

    private readonly SeeThroughSprite _seeThrough;

    public ShaderMaterial? Lit { get; }
    public ShaderMaterial? Outline { get; }

    public SpriteRow(EnemySpriteRow art, EnemySpriteDefinition body, Sprite3D leader, ShaderMaterial? lit, ShaderMaterial? outline)
    {
        _art = art;
        _body = body;
        PixelSprite.Configure(this);
        Billboard = leader.Billboard;
        MaterialOverride = Lit = (ShaderMaterial?)lit?.Duplicate();
        _seeThrough = new SeeThroughSprite(this);
        MaterialOverlay = Outline = (ShaderMaterial?)outline?.Duplicate();
        Outline?.SetShaderParameter("depth_bias", SharedDepth);
        Outline?.SetShaderParameter("hover_behind_hidden", true);
    }

    public SpriteRow() : this(new(), new(), new(), null, null) { }

    /// <summary>Take over the body's frame, flip and layers, and stand at this row's depth as the camera sees it.</summary>
    public void Follow(BillboardSpriteAnimator leader, StringName clip, int frame, Camera3D? camera)
    {
        Layers = leader.Layers;
        VisibilityRangeBegin = leader.VisibilityRangeBegin;
        _seeThrough.Set(leader.Transparency);
        PixelSize = leader.PixelSize;
        FlipH = leader.FlipH;
        Offset = leader.Offset;
        Outline?.SetShaderParameter("grow", BillboardSpriteAnimator.EdgePixel(this));
        if (_art.Frames?.GetFrameTexture(clip, frame) is not { } page) return;
        var view = camera?.GlobalBasis ?? Basis.Identity;
        float middle = page.GetHeight() * 0.5f, own = (middle - _art.FootMarginPixels) * _body.PixelSize;
        float whole = (middle - _body.FootMarginPixels) * _body.PixelSize;
        var place = new Vector3(view.Z.X, 0f, view.Z.Z).Normalized() * _art.Forward
            + Vector3.Up * (HeroMiddle - whole) + view.Y * (own - HeroMiddle);
        Position = leader.GlobalBasis.Orthonormalized().Inverse() * place;
        float feet = -leader.Position.Y - place.Y;
        Lit?.SetShaderParameter("feet_y", feet);
        // Turned about the hero height the row is placed by, so its depth is that of its place on the ground.
        SpriteStand.Set(this, leader.StandLean, HeroMiddle - own, feet, leader.Nearer);
        if (page == Texture) return;
        Texture = page;
        var normal = SpriteNormalPages.For(page);
        Lit?.SetShaderParameter("sprite_tex", page);
        Lit?.SetShaderParameter("normal_tex", normal != null ? normal : default(Variant));
        Lit?.SetShaderParameter("has_normal_tex", normal != null);
        Outline?.SetShaderParameter("sprite_tex", page);
    }
}
