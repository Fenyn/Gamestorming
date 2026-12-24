using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A save point's model and its answer to a save. The "saved" clip drives <see cref="Flash"/> and
/// <see cref="Burst"/>, which go to the shaders per instance.</summary>
public partial class SavePoint : Node3D
{
    /// <summary>How much brighter the light stands at the height of a save, as a share of its own energy.</summary>
    [Export] public float FlashLight { get; set; } = 0.8f;

    private GeometryInstance3D[] _flashing = [];
    private GeometryInstance3D _ring = null!;
    private OmniLight3D _light = null!;
    private float _energy, _flash, _burst;

    [Export(PropertyHint.Range, "0,1")]
    public float Flash
    {
        get => _flash;
        set
        {
            _flash = value;
            foreach (var part in _flashing) part.SetInstanceShaderParameter("flash", value);
            if (_light != null) _light.LightEnergy = _energy * (1f + FlashLight * value);
        }
    }

    [Export(PropertyHint.Range, "0,1")]
    public float Burst
    {
        get => _burst;
        set
        {
            _burst = value;
            _ring?.SetInstanceShaderParameter("burst", value);
        }
    }

    public override void _Ready()
    {
        _ring = GetNode<GeometryInstance3D>("%Ring");
        _light = GetNode<OmniLight3D>("%Light");
        _energy = _light.LightEnergy;
        _flashing = GetNode("%Spin").FindChildren("*", "GeometryInstance3D", true, false).OfType<GeometryInstance3D>().ToArray();
    }

    public void PlaySaved()
    {
        var saving = GetNode<AnimationPlayer>("%Saving");
        saving.Stop();
        saving.Play("saved");
    }
}
