using Godot;
using Godot.Collections;

namespace Ungilded.Terrain;

/// <summary>One model of a <see cref="RoomDressing"/> and everywhere it stands, over the ground of its square.</summary>
[GlobalClass]
public partial class RoomPieces : Resource
{
    [Export] public Mesh Mesh { get; set; } = null!;

    /// <summary>Null keeps the mesh's own.</summary>
    [Export] public Material? Paint { get; set; }

    [Export] public bool Shadow { get; set; } = true;

    /// <summary>The <see cref="RoomFind.Id"/> these pieces show the state of, or empty for pieces that always stand.</summary>
    [Export] public string Find { get; set; } = "";

    /// <summary>Shown once the find is used up, not until then.</summary>
    [Export] public bool After { get; set; }

    [Export] public Array<Transform3D> Places { get; set; } = new();

    /// <summary>The same in the room mirrored north to south. Empty for a room that never is.</summary>
    [Export] public Array<Transform3D> MirroredPlaces { get; set; } = new();
}
