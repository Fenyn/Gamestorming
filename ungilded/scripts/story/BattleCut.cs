using Godot;

namespace Ungilded.Story;

/// <summary>
/// The screen pass at the contact that starts a fight (battle_cut.gdshader): an exposure flash that
/// pops in and fades (black stays black), and over the cut a radial zoom blur that grows from 0 to
/// <see cref="BlurStrength"/> while the vignette closes from <see cref="VignetteFrom"/> to
/// <see cref="VignetteTo"/>, both centred on a world point as the camera sees it. It holds at its
/// end until <see cref="Clear"/>. It never blocks input and is hidden while clear.
/// </summary>
public partial class BattleCut : CanvasLayer
{
    private static readonly StringName CenterParameter = "center";
    private static readonly StringName BlurParameter = "blur_strength";
    private static readonly StringName RadiusParameter = "vignette_radius";
    private static readonly StringName FeatherParameter = "vignette_feather";
    private static readonly StringName FlashParameter = "flash";

    [Export] public float BlurStrength { get; set; } = 0.08f;
    [Export] public float VignetteFrom { get; set; } = 1f;
    [Export] public float VignetteTo { get; set; } = 0.35f;
    [Export] public float VignetteFeather { get; set; } = 0.5f;
    [Export] public Tween.TransitionType CutTransition { get; set; } = Tween.TransitionType.Sine;
    [Export] public Tween.EaseType CutEase { get; set; } = Tween.EaseType.In;

    private ColorRect _rect = null!;
    private ShaderMaterial _material = null!;
    private Tween? _flashTween, _cutTween;
    private Camera3D? _camera;
    private Vector3 _point;

    /// <summary>The flash's strength now, 0 when gone.</summary>
    public float Flash { get; private set; }

    /// <summary>How far the cut has run, 0 to 1.</summary>
    public float Cut { get; private set; }

    /// <summary>The blur strength and vignette radius the cut draws now.</summary>
    public float Blur => BlurStrength * Cut;
    public float VignetteRadius => Mathf.Lerp(VignetteFrom, VignetteTo, Cut);

    /// <summary>The centre on screen, 0..1 from the top left.</summary>
    public Vector2 Centre { get; private set; } = new(0.5f, 0.5f);

    public override void _Ready()
    {
        _rect = GetNode<ColorRect>("%Rect");
        _material = (ShaderMaterial)_rect.Material;
        _material.SetShaderParameter(FeatherParameter, VignetteFeather);
        Clear();
    }

    public override void _Process(double delta)
    {
        if (_rect.Visible) TrackCentre();
    }

    /// <summary>Flash at <paramref name="flash"/> fading over <paramref name="flashSeconds"/>, and run
    /// the cut over <paramref name="cutSeconds"/> on <paramref name="point"/> as
    /// <paramref name="camera"/> sees it.</summary>
    public void Play(Camera3D camera, Vector3 point, float flash, float flashSeconds, float cutSeconds)
    {
        Audio.SoundBoard.Instance?.Play("encounter");
        _camera = camera;
        _point = point;
        _rect.Visible = true;
        TrackCentre();
        _flashTween?.Kill();
        _cutTween?.Kill();
        SetFlash(flash);
        SetCut(0f);
        if (flashSeconds > 0f)
        {
            _flashTween = CreateTween().SetIgnoreTimeScale();
            _flashTween.TweenMethod(Callable.From<float>(SetFlash), flash, 0f, flashSeconds);
        }
        else SetFlash(0f);
        if (cutSeconds <= 0f)
        {
            SetCut(1f);
            return;
        }
        _cutTween = CreateTween().SetIgnoreTimeScale();
        _cutTween.TweenMethod(Callable.From<float>(SetCut), 0f, 1f, cutSeconds).SetTrans(CutTransition).SetEase(CutEase);
    }

    /// <summary>Drop the flash and the cut and hide the pass.</summary>
    public void Clear()
    {
        _flashTween?.Kill();
        _cutTween?.Kill();
        _flashTween = _cutTween = null;
        _camera = null;
        SetFlash(0f);
        SetCut(0f);
        _rect.Visible = false;
    }

    private void TrackCentre()
    {
        if (_camera == null || !IsInstanceValid(_camera) || _camera.IsPositionBehind(_point)) return;
        var size = _rect.GetViewportRect().Size;
        if (size.X <= 0f || size.Y <= 0f) return;
        Centre = _camera.UnprojectPosition(_point) / size;
        _material.SetShaderParameter(CenterParameter, Centre);
    }

    private void SetFlash(float flash)
    {
        Flash = flash;
        _material.SetShaderParameter(FlashParameter, flash);
    }

    private void SetCut(float cut)
    {
        Cut = cut;
        _material.SetShaderParameter(BlurParameter, Blur);
        _material.SetShaderParameter(RadiusParameter, VignetteRadius);
    }
}
