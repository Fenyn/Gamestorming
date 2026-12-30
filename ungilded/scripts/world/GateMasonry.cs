using Godot;
using PF2e.MapGen;
using Ungilded.Data;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// Masonry of a prop drawn as the room's walls are: the terrain's own wall brick on the sides, at the
/// same size and with its courses in line with the walls, and the wall tops' stone and pale edge above.
/// Each block is a box in this node's space.
/// </summary>
public partial class GateMasonry : MeshInstance3D
{
    /// <summary>The terrain theme whose stone walls these blocks match.</summary>
    [Export] public string BiomeId { get; set; } = "sewer";
    /// <summary>Which of the theme's walls the brick is.</summary>
    [Export] public SurfaceType Surface { get; set; } = SurfaceType.Stone;
    [Export] public Godot.Collections.Array<Aabb> Blocks { get; set; } = new();

    /// <summary>Height of the wall tops beside it. The brick is measured down from there.</summary>
    [Export] public float WallTop { get; set; } = 2f;

    /// <summary>Where this node stands within a tile, x and z, so its brick lines up with the walls'.</summary>
    [Export] public Vector2 TileShift { get; set; }

    /// <summary>Draw the pale edge of a wall top along the north, south and east edges.</summary>
    [Export] public bool Edged { get; set; }

    /// <summary>Share of the wall tint the top stone takes.</summary>
    [Export] public float TopShade { get; set; } = 1f;

    /// <summary>Metres the edge lies over the top, as the terrain's lip strips do.</summary>
    private const float EdgeLift = 0.005f;

    public override void _Ready()
    {
        var theme = MapThemes.All[BiomeId];
        var sides = new MeshBuffer();
        var tops = new MeshBuffer();
        var edges = new MeshBuffer();
        foreach (var block in Blocks)
        {
            var (a, b) = (block.Position, block.End);
            Side(sides, new(a.X, 0f, b.Z), new(b.X, 0f, b.Z), a.Y, b.Y);
            Side(sides, new(b.X, 0f, a.Z), new(a.X, 0f, a.Z), a.Y, b.Y);
            Side(sides, new(b.X, 0f, b.Z), new(b.X, 0f, a.Z), a.Y, b.Y);
            Side(sides, new(a.X, 0f, a.Z), new(a.X, 0f, b.Z), a.Y, b.Y);
            Under(sides, a, b);
            Top(tops, a.X, a.Z, b.X, b.Z, b.Y);
            if (!Edged) continue;
            float w = theme.CliffEdgeStripWidth, y = b.Y + EdgeLift;
            Top(edges, a.X, a.Z, b.X, a.Z + w, y);
            Top(edges, a.X, b.Z - w, b.X, b.Z, y);
            Top(edges, b.X - w, a.Z + w, b.X, b.Z - w, y);
        }
        var mesh = new ArrayMesh { ResourceName = "gate_masonry" };
        var wall = MapMaterials.Wall(theme, Surface);
        sides.AppendTo(mesh, wall);
        tops.AppendTo(mesh, MapMaterials.StoneTrim(theme, "gate_top", TopShade, always: true) ?? wall);
        edges.AppendTo(mesh, MapMaterials.TerrainOverlay(theme.EdgeStripColor, "terrain_edge_strip"));
        Mesh = mesh;
    }

    /// <summary>An upright face from <paramref name="left"/> to <paramref name="right"/> as seen from outside.</summary>
    private void Side(MeshBuffer buffer, Vector3 left, Vector3 right, float bottom, float top)
    {
        var up = Vector3.Up;
        var normal = (right - left).Cross(up).Normalized();
        Quad(buffer, left + up * top, right + up * top, right + up * bottom, left + up * bottom, normal,
            U(left, normal), U(right, normal), WallTop - top, WallTop - bottom);
    }

    /// <summary>The terrain runs its wall art along the world axis the face runs along.</summary>
    private float U(Vector3 at, Vector3 normal) => Mathf.Abs(normal.Z) > 0.5f ? at.X + TileShift.X : at.Z + TileShift.Y;

    private void Under(MeshBuffer buffer, Vector3 a, Vector3 b)
    {
        float v = WallTop - a.Y;
        Quad(buffer, new(a.X, a.Y, b.Z), new(b.X, a.Y, b.Z), new(b.X, a.Y, a.Z), new(a.X, a.Y, a.Z), Vector3.Down,
            a.X + TileShift.X, b.X + TileShift.X, v, v + b.Z - a.Z);
    }

    private static void Top(MeshBuffer buffer, float x0, float z0, float x1, float z1, float y) =>
        Quad(buffer, new(x0, y, z0), new(x1, y, z0), new(x1, y, z1), new(x0, y, z1), Vector3.Up, x0, x1, z0, z1);

    /// <summary>Four corners clockwise as seen from outside, the order Godot takes for a front face.</summary>
    private static void Quad(MeshBuffer buffer, Vector3 p0, Vector3 p1, Vector3 p2, Vector3 p3, Vector3 normal,
        float u0, float u1, float v0, float v1) =>
        buffer.AddQuad(null, p0, p1, p2, p3, normal, new(u0, v0), new(u1, v0), new(u1, v1), new(u0, v1),
            Colors.White, Colors.White, Colors.White, Colors.White);
}
