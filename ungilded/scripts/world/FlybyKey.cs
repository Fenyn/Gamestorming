using Godot;

namespace Ungilded.World;

/// <summary>One key of a <see cref="FlybyPath"/>: the camera orbits a point on a screen at
/// <see cref="Yaw"/>, <see cref="Pitch"/> and <see cref="Distance"/>, and reaches it
/// <see cref="Seconds"/> after the key before. Yaw 0 puts the camera south of the point (+y), 90 east
/// (+x). With no <see cref="Screen"/> the whole key is measured from the landing: <see cref="Tile"/> and
/// <see cref="Height"/> from the party's follow point, and yaw, pitch and distance are added to the
/// follow pose, so the flight closes in at any zoom the player has set.</summary>
[GlobalClass]
public partial class FlybyKey : Resource
{
    /// <summary>Id of the screen <see cref="Tile"/> is on. The screen must be on the built floor. Empty
    /// measures the key from the landing.</summary>
    [Export] public string Screen { get; set; } = "";

    /// <summary>The screen's layout tile the camera looks at. Fractions move the point within the
    /// tile; (2, 3) is the centre of tile (2, 3).</summary>
    [Export] public Vector2 Tile { get; set; }

    /// <summary>Metres above the tile's floor the camera looks at.</summary>
    [Export] public float Height { get; set; } = 0.6f;

    [Export(PropertyHint.Range, "-720,720,1")] public float Yaw { get; set; }

    [Export(PropertyHint.Range, "-85,89,1")] public float Pitch { get; set; } = 50f;

    [Export] public float Distance { get; set; } = 20f;

    /// <summary>Seconds from the key before. The first key's are not used.</summary>
    [Export] public float Seconds { get; set; } = 3f;
}
