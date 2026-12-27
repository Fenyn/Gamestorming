using Godot;

namespace Ungilded.Audio;

/// <summary>One named sound: the takes it picks from and how it plays.</summary>
[GlobalClass]
public partial class SoundSet : Resource
{
    [Export] public Godot.Collections.Array<AudioStream> Takes { get; set; } = new();
    [Export] public float VolumeDb { get; set; }

    /// <summary>How far the pitch may stray either way, as a share of 1.</summary>
    [Export] public float PitchSpread { get; set; } = 0.06f;

    /// <summary>Up to this many dB softer, chosen each time.</summary>
    [Export] public float VolumeSpread { get; set; }

    /// <summary>Seconds before the same sound may start again.</summary>
    [Export] public float GapSeconds { get; set; } = 0.05f;
}
