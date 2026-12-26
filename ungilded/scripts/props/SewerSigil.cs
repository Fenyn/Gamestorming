using Godot;

namespace Ungilded.Props;

/// <summary>
/// The symbol on the hall's wall: grooves cut in a round stone, dark until <see cref="Fill"/> runs white
/// light along them (sigil_stone.gdshader) and lights the room with it.
/// </summary>
[Tool]
public partial class SewerSigil : Node3D
{
    /// <summary>The light's energy and range once the grooves are full.</summary>
    [Export] public float FullLightEnergy { get; set; } = 5f;
    [Export] public float FullLightRange { get; set; } = 8f;

    private const string FillParameter = "fill";

    /// <summary>Share of the grooves the light has reached.</summary>
    public float Filled { get; private set; }

    /// <summary>Share the last <see cref="Fill"/> runs to.</summary>
    public float FillTarget { get; private set; }

    private ShaderMaterial? _stone;
    private OmniLight3D _light = null!;
    private Tween? _filling;

    public override void _Ready()
    {
        _stone = GetNode<Sprite3D>("%Stone").MaterialOverride as ShaderMaterial;
        _light = GetNode<OmniLight3D>("%Light");
    }

    /// <summary>Run the light from where it stands to <paramref name="share"/> of the grooves over
    /// <paramref name="seconds"/>.</summary>
    public void Fill(float share, float seconds)
    {
        FillTarget = share;
        _filling?.Kill();
        var tween = _filling = CreateTween().SetParallel();
        tween.TweenMethod(Callable.From<float>(SetFill), Filled, share, seconds);
        tween.TweenProperty(_light, "light_energy", FullLightEnergy * share, seconds);
        tween.TweenProperty(_light, "omni_range", FullLightRange, seconds);
    }

    private void SetFill(float share)
    {
        Filled = share;
        _stone?.SetShaderParameter(FillParameter, share);
    }
}
