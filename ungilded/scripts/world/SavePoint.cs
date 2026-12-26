using Godot;

namespace Ungilded.World;

/// <summary>A save point's statue and its answer to a save: the light in its hands swells once. The "saved" clip
/// drives <see cref="Flash"/>.</summary>
public partial class SavePoint : Node3D
{
    /// <summary>How much brighter the light stands at the height of a save, as a multiple of its own energy.</summary>
    [Export] public float FlashLight { get; set; } = 2f;

    private GeometryInstance3D? _glow;
    private OmniLight3D? _light;
    private float _energy, _flash;

    [Export(PropertyHint.Range, "0,1")]
    public float Flash
    {
        get => _flash;
        set
        {
            _flash = value;
            _glow?.SetInstanceShaderParameter("flash", value);
            if (_light != null) _light.LightEnergy = _energy * (1f + FlashLight * value);
        }
    }

    public override void _Ready()
    {
        _glow = GetNode<GeometryInstance3D>("%Glow");
        _light = GetNode<OmniLight3D>("%Light");
        _energy = _light.LightEnergy;
    }

    public void PlaySaved()
    {
        var saving = GetNode<AnimationPlayer>("%Saving");
        saving.Stop();
        saving.Play("saved");
        Audio.SoundBoard.Instance?.Play("save");
    }
}
