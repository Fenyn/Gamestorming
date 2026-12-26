using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>The actor as a creature on the walkable field draws it: a rim the scene's lights give
/// it, a ground shadow, a pull toward the camera past low wall stubs, an emote bubble over the head,
/// and a stop of its clip while a fight starts. Cutscene sets use none of these.</summary>
public partial class CutsceneActor
{
    private const string RimLightParameter = "rim_light";
    private const string RimFloorParameter = "rim_floor";
    private const string TowardCameraParameter = "toward_camera";

    private Vector3? _shadowSize;
    private Color? _shadowModulate;
    private float _emoteLead;

    private Decal ShadowDecal => GetNode<Decal>("%Shadow");

    /// <summary>Let the scene's point and spot lights behind or beside the sprite light the edge that
    /// faces them, at <paramref name="strength"/> times their own light (lit_sprite.gdshader's rim),
    /// none lower than <paramref name="floor"/> metres above the feet. Zero turns it off.</summary>
    public void SetRim(float strength, float floor = 0f)
    {
        if (_sprite.MaterialOverride is not ShaderMaterial lit) return;
        lit.SetShaderParameter(RimLightParameter, strength);
        lit.SetShaderParameter(RimFloorParameter, floor);
    }

    /// <summary>Draw the sprite <paramref name="metres"/> nearer the camera along its view line
    /// (lit_sprite.gdshader's toward_camera): it shows in the same place on screen, but a low wall
    /// stub just in front of the feet no longer covers a short body.</summary>
    public void SetDepthPull(float metres)
    {
        DepthPull = Lantern.DepthPull = metres;
        if (_sprite.MaterialOverride is ShaderMaterial lit) lit.SetShaderParameter(TowardCameraParameter, metres);
    }

    /// <summary>The metres of <see cref="SetDepthPull"/>.</summary>
    public float DepthPull { get; private set; }

    /// <summary>Put the sprite on render <paramref name="layer"/> as well as its own, or take it off.</summary>
    public void SetExtraLayer(int layer, bool on) => _sprite.SetLayerMaskValue(layer, on);

    /// <summary>The sprite's rim strength, 0 when off.</summary>
    public float RimLight => _sprite.MaterialOverride is ShaderMaterial lit ? lit.GetShaderParameter(RimLightParameter).AsSingle() : 0f;

    /// <summary>True while the sprite is on render <paramref name="layer"/>.</summary>
    public bool OnLayer(int layer) => _sprite.GetLayerMaskValue(layer);

    /// <summary>Draw the ground shadow <paramref name="scale"/> times its authored width and depth
    /// at <paramref name="alpha"/> opacity.</summary>
    public void SetShadow(float scale, float alpha)
    {
        var shadow = ShadowDecal;
        _shadowSize ??= shadow.Size;
        _shadowModulate ??= shadow.Modulate;
        var size = _shadowSize.Value;
        shadow.Size = new Vector3(size.X * scale, size.Y, size.Z * scale);
        shadow.Modulate = _shadowModulate.Value with { A = alpha };
    }

    /// <summary>The ground shadow's opacity and its width in metres.</summary>
    public (float Alpha, float Width) ShadowLook => (ShadowDecal.Modulate.A, ShadowDecal.Size.X);

    /// <summary>Shift each emote bubble <paramref name="share"/> of the sprite's width toward the
    /// side the creature faces on screen, so it sits over the head and not the middle of the body.</summary>
    public void SetEmoteLead(float share) => _emoteLead = share;

    /// <summary>True while the head is on the screen's right: the art's facing, flipped or not.</summary>
    public bool HeadOnScreenRight => _sprite.FlipH != (_definition?.FacesRight ?? true);

    /// <summary>Sprite pixels a new bubble moves along the screen's right: toward the head.</summary>
    private float EmoteLeadPixels()
    {
        if (_emoteLead == 0f || _sprite.Texture is not { } page) return 0f;
        return (HeadOnScreenRight ? 1f : -1f) * _emoteLead * page.GetWidth();
    }

    /// <summary>Draw the body <paramref name="offset"/> metres from where the actor stands. Its shadow stays on the ground.</summary>
    public void Raise(Vector3 offset) => _body.Position = offset;

    /// <summary>Stop the walk and hold the sprite on the frame it shows, or let it play again.</summary>
    public void Freeze(bool frozen)
    {
        if (frozen) StopWalk();
        _sprite.Frozen = frozen;
    }
}
