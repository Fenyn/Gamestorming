using Godot;
using Ungilded.Look;

namespace Ungilded.Combat;

/// <summary>
/// Makes the fighters stand out from the ground in every fight: it writes <c>fight_ground</c>, which look_halo.gdshaderinc
/// reads for all scenery and creature_silhouette.gdshader for the dark edge, and <c>fight_sprite</c>, which lit_sprite.gdshader reads. Both are 0 outside a fight, so nothing
/// else changes. The ground's part and the lift follow the strength of the sun: in dark or pale places the sprites already
/// stand apart, and dimmer ground would bring the two together.
/// How strong and how dark the edge is stands in dark_edge.gdshaderinc, which the people on the walking maps share.
/// </summary>
public partial class FighterPop : Node
{
    /// <summary>Seconds the look takes to come in and to go.</summary>
    [Export] public float FadeSeconds { get; set; } = 0.8f;

    /// <summary>White light of the look's key light at which the sun's part begins, and at which it is full.</summary>
    [Export] public Vector2 SunRange { get; set; } = new(0.9f, 1.45f);

    [ExportGroup("Ground, by the sun")]
    /// <summary>Share of its light that vivid scenery loses.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float GroundDarken { get; set; } = 0.42f;
    /// <summary>Share of its colour that vivid scenery loses.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float GroundGrey { get; set; } = 0.1f;
    /// <summary>How far the pale spots of vivid scenery come down toward the dark ones.</summary>
    [Export(PropertyHint.Range, "0,2,0.05")] public float GroundFlatten { get; set; } = 0.8f;
    /// <summary>Share of its light on the ground that a <see cref="BoardLamp"/> keeps in full sun, so a glowing creature does not stand on a pale pool.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float LampGround { get; set; } = 0.3f;

    [ExportGroup("Sprites")]
    /// <summary>Share of their light the darkest colours lose, in every fight.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float SpriteDeepen { get; set; } = 0.35f;
    /// <summary>Light the darker middle colours gain, by the sun. Pale ones gain none, so nothing bleaches.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float SpriteLift { get; set; } = 0.45f;
    /// <summary>Colour the sprites gain, by the sun. The tone curve takes colour from brighter light, and this gives it back.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float SpriteColour { get; set; } = 0.2f;
    /// <summary>Least strength of the edge the key light draws on a body it stands behind (<see cref="LookScene.KeyRim"/>).</summary>
    [Export] public float KeyRim { get; set; } = 1.8f;

    private static readonly StringName Ground = "fight_ground", Sprite = "fight_sprite";
    private static float _share;

    /// <summary>What a board lamp keeps of its light on the ground now.</summary>
    public static float LampShare { get; private set; } = 1f;

    private static Tween? _fade;

    /// <summary>Fade the look in for a fight, or out after one. The tree runs the fade: a host stops the fight's own nodes at its end.</summary>
    public void Show(bool on)
    {
        _fade?.Kill();
        float sun = Mathf.SmoothStep(SunRange.X, SunRange.Y, LookScene.ActiveSun);
        var ground = new Vector4(GroundDarken * sun, GroundGrey * sun, GroundFlatten * sun, 0f);
        var sprite = new Vector4(SpriteDeepen, SpriteLift * sun, KeyRim, SpriteColour * sun);
        float lamp = Mathf.Lerp(1f, LampGround, sun);
        _fade = GetTree().CreateTween();
        _fade.TweenMethod(Callable.From<float>(share => Write(share, ground, sprite, lamp, on ? 1f : share)), _share, on ? 1f : 0f, FadeSeconds);
    }

    /// <summary>A fight that leaves the tree takes its look with it.</summary>
    public override void _ExitTree()
    {
        _fade?.Kill();
        _fade = null;
        Write(0f, Vector4.Zero, Vector4.Zero, 1f, 0f);
    }

    /// <param name="edge">The dark edge. It is there from the first frame of a fight, because the party walks up with one.</param>
    private static void Write(float share, Vector4 ground, Vector4 sprite, float lamp, float edge)
    {
        _share = share;
        LampShare = Mathf.Lerp(1f, lamp, share);
        RenderingServer.GlobalShaderParameterSet(Ground, (ground * share) with { W = edge });
        RenderingServer.GlobalShaderParameterSet(Sprite, sprite * share);
    }
}
