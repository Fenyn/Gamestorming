using Godot;

namespace Ungilded.World;

/// <summary>A patch of ground where no grass grows, in a map's details (<see cref="FieldDressing.Details"/>): under a floor,
/// a burrow or a bed. It lies centred on the marker, and every tile it touches is bare.</summary>
public partial class BarePatch : Marker3D
{
    /// <summary>Metres along the marker's x and z.</summary>
    [Export] public Vector2 Size { get; set; } = Vector2.One;
}
