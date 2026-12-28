using Godot;

namespace Ungilded.Homestead;

/// <summary>The light at one time of day.</summary>
[GlobalClass]
public partial class DayLightKey : Resource
{
    /// <summary>Minutes from midnight.</summary>
    [Export] public float Minute { get; set; }

    /// <summary>Where the sun or the moon stands: degrees round from the north by the east, and degrees over the ground.</summary>
    [Export] public float Bearing { get; set; } = 180f;
    [Export] public float Height { get; set; } = 50f;
    [Export] public Color Light { get; set; } = Colors.White;
    [Export] public float Energy { get; set; } = 2.5f;

    [Export] public Color Shade { get; set; } = Colors.White;
    [Export] public float ShadeEnergy { get; set; } = 0.8f;
    [Export] public Color SkyTop { get; set; } = Colors.SkyBlue;
    [Export] public Color SkyRim { get; set; } = Colors.White;
    [Export] public Color Haze { get; set; } = Colors.White;
}
