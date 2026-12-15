using System.Linq;
using Godot;
using Godot.Collections;

namespace Ungilded.World;

/// <summary>A camera flight over a field that ends on the party: the camera holds on the first of
/// <see cref="Keys"/>, flies through the rest, then comes down onto the follow pose at the start
/// screen's yaw (<see cref="FieldSegment.PoseFlyby"/>).</summary>
[GlobalClass]
public partial class FlybyPath : Resource
{
    [Export] public Array<FlybyKey> Keys { get; set; } = new();

    /// <summary>Seconds the camera holds the first key before it moves.</summary>
    [Export] public float HoldSeconds { get; set; }

    /// <summary>Seconds from the last key down to the follow pose.</summary>
    [Export] public float LandSeconds { get; set; } = 3f;

    /// <summary>Seconds the camera takes from wherever it is to the follow pose when the flight is
    /// cut short.</summary>
    [Export] public float SettleSeconds { get; set; } = 0.6f;

    /// <summary>Seconds from the start of the hold to the landing.</summary>
    public float Seconds => HoldSeconds + Keys.Skip(1).Sum(k => k.Seconds) + LandSeconds;
}
