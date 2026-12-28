using Godot;

namespace Ungilded.Props;

/// <summary>
/// The root of a small arrangement a room file names on a tile (<c>prop: x y rakes n</c>): a raker's tools, a bed, a
/// stain. With a side, its origin is the foot of the wall there, +Z points into the room and +X runs along the wall.
/// Without one, its origin is the tile's centre on the floor, or on the water of a channel tile. It has no collider.
/// </summary>
[Tool]
public partial class RoomDetail : Node3D
{
    /// <summary>What hangs on the wall or leans on it, so it hides while the cutaway has the wall down.</summary>
    [Export] public Node3D? OnWall { get; set; }

    /// <summary>Tiles along +X it covers, its own included. None of them takes scattered bones or puddles.</summary>
    [Export(PropertyHint.Range, "1,4,1")] public int TilesWide { get; set; } = 1;

    /// <summary>It never moves a drain pipe or a wall grate: the rules place them as if it were not here.</summary>
    [Export] public bool LeavesPipes { get; set; }

    /// <summary>The board tile the room file names it on.</summary>
    public Vector2I Tile { get; set; }
}
