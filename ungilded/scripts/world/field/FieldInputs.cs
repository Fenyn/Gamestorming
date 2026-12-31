using Godot;
using Ungilded.Combat;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>What a field is given and does not make itself: the nodes of its scene, the run's state, and the rooms of a host
/// that makes them.</summary>
public sealed class FieldInputs
{
    public TerrainStage Stage { get; internal set; } = null!;

    public OrbitCameraRig Camera { get; internal set; } = null!;

    /// <summary>Parent of the built floor's screen nodes.</summary>
    public Node3D RoomLayer { get; internal set; } = null!;

    /// <summary>The run's field state. The host may set it before the field enters the tree or later.</summary>
    public WorldState State { get; internal set; } = new();

    /// <summary>Null for a field whose screens are painted scenes.</summary>
    public IMadeRooms? MadeRooms { get; internal set; }
}
