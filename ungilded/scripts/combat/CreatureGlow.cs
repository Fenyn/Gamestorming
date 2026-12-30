using Godot;
using Ungilded.Props;

namespace Ungilded.Combat;

/// <summary>An emissive patch and world light on an authored creature sprite. The light follows
/// one point on the source frame as the sprite moves and flips. The owner controls its on/off state.</summary>
public partial class CreatureGlow : Node3D
{
    /// <summary>Source-frame pixel at the centre of the luminous organs, measured from the top left.</summary>
    [Export] public Vector2 OrganPixel { get; set; }

    /// <summary>How far the emissive patch sits toward the camera from the body, in metres.</summary>
    [Export] public float EmissionLead { get; set; }

    /// <summary>How far the point light sits toward the camera from the organs, in metres.</summary>
    [Export] public float LightLead { get; set; }

    /// <summary>Peak multiplier for the brief visual flash.</summary>
    [Export] public float FlashMultiplier { get; set; }
    [Export] public float FlashRiseSeconds { get; set; }
    [Export] public float FlashFallSeconds { get; set; }

    [Export] public Sprite3D Emission { get; set; } = null!;
    [Export] public FlickerLight Light { get; set; } = null!;

    private BillboardSpriteAnimator? _body;
    private Tween? _flash;

    public bool Enabled { get; private set; }

    public void Bind(BillboardSpriteAnimator body)
    {
        _body = body;
        SetEnabled(true);
        Place();
    }

    public override void _Process(double delta) => Place();

    /// <summary>Switch body art, emissive pixels and world light together.</summary>
    public void SetEnabled(bool enabled)
    {
        _flash?.Kill();
        _flash = null;
        Enabled = enabled;
        _body?.SetGlowEnabled(enabled);
        Emission.Visible = enabled;
        Light.Level = enabled ? 1f : 0f;
        Light.Visible = enabled;
        if (!enabled) Light.LightEnergy = 0f;
    }

    /// <summary>Visual-only flash ending in the dark state. Combat rules can call this after a
    /// supported Light Flash action resolves.</summary>
    public void PlayFlash()
    {
        if (!Enabled) return;
        _flash?.Kill();
        Light.Level = 1f;
        _flash = CreateTween();
        _flash.TweenMethod(Callable.From<float>(level => Light.Level = level), 1f, FlashMultiplier, FlashRiseSeconds);
        _flash.TweenMethod(Callable.From<float>(level => Light.Level = level), FlashMultiplier, 0f, FlashFallSeconds);
        _flash.TweenCallback(Callable.From(() => SetEnabled(false)));
    }

    private void Place()
    {
        // The emissive patch has the shape of the resting picture only.
        Emission.Visible = Enabled && _body is { Acting: false, GlowEnabled: true };
        if (_body?.Texture is not { } texture || GetViewport().GetCamera3D() is not { } camera) return;
        var basis = camera.GlobalBasis;
        int width = texture.GetWidth() / _body.Hframes;
        int height = texture.GetHeight() / _body.Vframes;
        float x = _body.FlipH ? width - 1f - OrganPixel.X : OrganPixel.X;
        var pixel = new Vector2(x + 0.5f - width * 0.5f + _body.Offset.X,
            height * 0.5f - OrganPixel.Y - 0.5f + _body.Offset.Y);
        var organ = _body.GlobalPosition + (basis.X * pixel.X + basis.Y * pixel.Y) * _body.PixelSize;

        Emission.PixelSize = _body.PixelSize;
        Emission.FlipH = _body.FlipH;
        Emission.Offset = _body.Offset;
        SpriteStand.Set(Emission, _body.StandLean, nearer: _body.Nearer);
        Emission.GlobalPosition = _body.GlobalPosition + basis.Z * EmissionLead;
        Light.GlobalPosition = organ + basis.Z * LightLead;
    }
}
