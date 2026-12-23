using Godot;

namespace Ungilded.Fx;

/// <summary>The board darkens around a cast and returns after its impact. It ends on its own clock, so a cancelled fight cannot stay dark.</summary>
public partial class SpellVeil : OneShotFx
{
    /// <summary>Drawn over the world and under the spell effects, whose materials sit at <see cref="EffectPriority"/>.</summary>
    public const int Priority = 5;
    public const int EffectPriority = 10;
    private const string ShaderPath = "res://scenes/fx/spells/hd/veil.gdshader";

    public float Strength { get; set; } = 0.5f;
    public float RiseSeconds { get; set; } = 0.2f;
    public float FallSeconds { get; set; } = 0.4f;
    private ShaderMaterial _material = null!;

    protected override void Build(Tween tween)
    {
        _material = new ShaderMaterial { Shader = GD.Load<Shader>(ShaderPath), RenderPriority = Priority };
        AddChild(new MeshInstance3D
        {
            Mesh = new QuadMesh { Size = Vector2.One * 2 }, MaterialOverride = _material,
            ExtraCullMargin = 16384, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        });
        Aim();
        var shade = Callable.From((float amount) => _material.SetShaderParameter("amount", amount));
        tween.TweenMethod(shade, 0f, Strength, RiseSeconds);
        tween.TweenMethod(shade, Strength, 0f, FallSeconds).SetDelay(Mathf.Max(RiseSeconds, Lifetime - FallSeconds));
        tween.TweenInterval(Lifetime);
    }

    public override void _Process(double delta) => Aim();

    private void Aim()
    {
        if (_material == null || GetViewport()?.GetCamera3D() is not { } camera) return;
        var size = GetViewport().GetVisibleRect().Size;
        _material.SetShaderParameter("focus", camera.UnprojectPosition(GlobalPosition) / size);
    }
}
