using System.Collections.Generic;
using Godot;
using Godot.Collections;

namespace Ungilded.Terrain;

/// <summary>One model of a <see cref="RoomDressing"/> and everywhere it stands, over the ground of its square.</summary>
[GlobalClass]
public partial class RoomPieces : Resource
{
    /// <summary>One draw of the model at every place.</summary>
    public MultiMeshInstance3D Draw(IReadOnlyList<Transform3D> places)
    {
        var multi = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, Mesh = Mesh, InstanceCount = places.Count };
        for (int i = 0; i < places.Count; i++) multi.SetInstanceTransform(i, places[i]);
        return new MultiMeshInstance3D
        {
            Multimesh = multi,
            MaterialOverride = Paint,
            CastShadow = Shadow ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.Off,
        };
    }

    /// <summary>A scene of its own with some of the pieces, whose origin is at a point.</summary>
    public static PackedScene Scene(IReadOnlyList<(RoomPieces Pieces, Transform3D At)> pieces, Vector3 foot)
    {
        var root = new Node3D();
        foreach (var (piece, at) in pieces)
        {
            var part = new MeshInstance3D
            {
                Mesh = piece.Mesh,
                MaterialOverride = piece.Paint,
                Transform = at with { Origin = at.Origin - foot },
                CastShadow = piece.Shadow ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.Off,
            };
            root.AddChild(part);
            part.Owner = root;
        }
        var scene = new PackedScene();
        scene.Pack(root);
        root.Free();
        return scene;
    }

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
