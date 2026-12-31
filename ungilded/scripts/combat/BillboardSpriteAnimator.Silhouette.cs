using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    private ShaderMaterial? _silhouette;

    /// <summary>The overlay and the passes after it. All of them draw the frame this node shows.</summary>
    private readonly List<ShaderMaterial> _overlays = new();
    private Texture2D? _silhouetteTexture;
    private float _silhouetteAlpha = -1;
    private bool _silhouetteConnected;
    public bool HoverHighlighted { get; private set; }

    /// <summary>Colour of the see-through outline drawn where something hides the body.</summary>
    public void SetSilhouetteColor(Color color) => SetOutline("silhouette_color", color);

    public void SetHoverHighlight(bool highlighted, Color color)
    {
        HoverHighlighted = highlighted;
        SetOutline("hovered", highlighted);
        SetOutline("hover_color", color);
    }

    /// <summary>Metres in front of a body in a swarm that still count as the swarm and the others in it, so no outline
    /// of this body is drawn over them.</summary>
    private const float SwarmDepth = 2.5f;

    private bool _inSwarm;

    /// <summary>The body stands in a swarm's space.</summary>
    public void SetInSwarm(bool inside)
    {
        if (_inSwarm == inside || _rows.Count > 0) return;
        _inSwarm = inside;
        SetOutline("hover_behind_hidden", inside);
        SetOutline("depth_bias", inside ? SwarmDepth : OpenDepth);
    }

    /// <summary>The shader's own water_line: no water.</summary>
    private const float NoWater = -100000f;

    /// <summary>Hide the outline below <paramref name="height"/>, the world height of the water the body stands in. Null is no water.</summary>
    public void SetWaterLine(float? height) => SetOutline("water_line", height ?? NoWater);

    /// <summary>The shader's own depth_bias.</summary>
    private const float OpenDepth = 0.025f;

    private void ConfigureSilhouette()
    {
        if (MaterialOverlay is not ShaderMaterial authored) return;
        _silhouette = (ShaderMaterial)authored.Duplicate();
        MaterialOverlay = _silhouette;
        _overlays.Add(_silhouette);
        while (_overlays[^1].NextPass is ShaderMaterial next)
        {
            var own = (ShaderMaterial)next.Duplicate();
            _overlays[^1].NextPass = own;
            _overlays.Add(own);
        }
        // Pre-draw catches attack starts, facing flips, frozen poses and death tweens in the same
        // rendered frame. Geometry and sheet UVs come from Sprite3D itself, not a second animator.
        RenderingServer.FramePreDraw += RefreshSilhouette;
        _silhouetteConnected = true;
        RefreshSilhouette();
    }

    private Vector2 _grow;

    /// <summary>The shader's grow: a sprite pixel in metres for a frame that is a whole picture, else nothing.</summary>
    internal static Vector2 EdgePixel(Sprite3D sprite) => sprite.RegionEnabled || sprite.Hframes * sprite.Vframes > 1 ? Vector2.Zero
        : new Vector2(sprite.FlipH ? -sprite.PixelSize : sprite.PixelSize, sprite.PixelSize);

    internal void RefreshSilhouette()
    {
        if (_silhouette == null) return;
        if (EdgePixel(this) is var grow && grow != _grow)
        {
            _grow = grow;
            foreach (var pass in _overlays) pass.SetShaderParameter("grow", grow);
        }
        if (_silhouetteTexture != Texture)
        {
            _silhouetteTexture = Texture;
            foreach (var pass in _overlays) pass.SetShaderParameter("sprite_tex", Texture);
        }
        // An eroding body has no see-through outline: the outline is drawn from the whole frame.
        float alpha = Texture == null || Erosion != null ? 0 : Modulate.A;
        if (Mathf.IsEqualApprox(alpha, _silhouetteAlpha)) return;
        _silhouetteAlpha = alpha;
        SetOutline("body_alpha", alpha);
    }

    public override void _ExitTree()
    {
        ClearRows();
        if (!_silhouetteConnected) return;
        RenderingServer.FramePreDraw -= RefreshSilhouette;
        _silhouetteConnected = false;
    }
}
