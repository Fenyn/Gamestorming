using Godot;

namespace Ungilded.Terrain;

/// <summary>The meshes <see cref="TerrainCutaway"/> adds for a map: stub caps, the dark floor under
/// dropped masonry, and the masonry end faces where a cut wall meets a standing one.</summary>
public partial class TerrainCutaway
{
    /// <summary>The end faces. A sight line through a wall cut by the open room rule ends in the room, never inside the
    /// wall, so that rule shows none.</summary>
    private const string SeamsName = "CutawaySeams";

    private void FreeMeshes()
    {
        foreach (var mesh in _meshes)
        {
            RemoveChild(mesh);
            mesh.QueueFree();
        }
        _meshes.Clear();
    }

    /// <summary>The masonry end faces where a cut wall meets a standing one, drawn with the terrain's
    /// wall material so the standing wall ends in brick with its top lip, like any other face.</summary>
    private void AddSeams(CutawayMap map, Vector2 origin, float heightScale, Material? material)
    {
        if (material == null || map.Seams.Count == 0) return;
        var buffer = new MeshBuffer();
        var depth = Fades ? map.FloorDepth() : null;
        var lit = depth != null ? LitEnds(map) : null;
        foreach (var seam in map.Seams)
        {
            var (topLeft, topRight, bottomLeft, bottomRight) = LayoutQueries.GetEdgeWorldPositions(
                seam.X, seam.Y, seam.Toward, seam.Top, seam.Top, seam.Bottom, seam.Bottom, heightScale);
            if (depth != null) AddEndFace(buffer, map, depth, lit!, seam, topLeft, topRight, bottomLeft, bottomRight);
            else TerrainGeometry.AddWallQuad(buffer, null, topLeft, topRight, bottomRight, bottomLeft);
        }
        var mesh = new MeshInstance3D
        {
            Name = SeamsName,
            Visible = !_openRoom,
            Mesh = buffer.ToArrayMesh("cutaway_seams", FadingWall(material)),
            Position = new Vector3(origin.X, 0f, origin.Y),
        };
        AddChild(mesh);
        _meshes.Add(mesh);
    }

    /// <summary>One flat quad per tile the camera or a reveal can take down, of one kind (stub or
    /// dropped), at its stub top, its UV 0..1 across the tile. Returns how many. The stub caps show only while cut
    /// (their shader checks the texel); the dark floor needs no check, because a standing wall
    /// covers it.</summary>
    private int AddLayer(string name, CutawayMap map, Vector2 origin, Material? material, bool deep,
        System.Func<int, float> height)
    {
        if (material == null) return 0;
        var buffer = new MeshBuffer(withUv: true, withColor: Fades);
        int tiles = 0;
        for (int y = 0; y < map.Height; y++)
            for (int x = 0; x < map.Width; x++)
            {
                if (!map.CanReveal(x, y) || map.IsDeep(x, y) != deep) continue;
                float top = height(map.StubTop(x, y));
                var flags = Fades ? FrontFlags(map, x, y) : Colors.White;
                TerrainGeometry.AddQuad(buffer, null,
                    new Vector3(x, top, y), new Vector3(x + 1, top, y),
                    new Vector3(x + 1, top, y + 1), new Vector3(x, top, y + 1), flags, flags, flags, flags);
                tiles++;
            }
        if (buffer.IsEmpty) return 0;
        var mesh = new MeshInstance3D
        {
            Name = name,
            Mesh = buffer.ToArrayMesh(name, material),
            Position = new Vector3(origin.X, 0f, origin.Y),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        };
        AddChild(mesh);
        _meshes.Add(mesh);
        return tiles;
    }
}
