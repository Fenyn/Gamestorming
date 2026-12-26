using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>The ropes along both sides of a rope bridge, hung between the posts that stand on its four corners. The side
/// nearest the camera shows only its low rope, so nothing crosses a creature on the bridge.</summary>
public partial class RopeRails : Node3D
{
    private const float HandHeight = 0.92f, LowHeight = 0.42f, HandSag = 0.24f, LowSag = 0.16f;
    private const float Thickness = 0.028f, HangerThickness = 0.016f, HangerGap = 0.5f;
    private const int Segments = 12;

    private readonly List<(MeshInstance3D Upper, float Outward)> _sides = new();

    public static RopeRails Build(MapLayout layout, TerrainHeightMap heights, int margin)
    {
        var rails = new RopeRails { Name = "RopeRails", Position = new Vector3(-margin, 0f, -margin) };
        var posts = new List<PF2eVec>();
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
                if (layout.Holds(x, y, SquareFeature.Tall)) posts.Add(new PF2eVec(x, y));
        var pairs = posts.GroupBy(p => p.y).Where(row => row.Count() == 2).ToList();
        if (pairs.Count == 0) return rails;

        var rope = new StandardMaterial3D { AlbedoColor = new Color(0.62f, 0.5f, 0.33f), Roughness = 1f, CullMode = BaseMaterial3D.CullModeEnum.Disabled };
        float middle = (float)pairs.Average(row => row.Key);
        foreach (var row in pairs)
        {
            Vector3 from = GridSpace.GridToWorld(row.OrderBy(p => p.x).First(), heights), to = GridSpace.GridToWorld(row.OrderBy(p => p.x).Last(), heights);
            rails.AddRope(rope, mesh => Hang(mesh, from, to, LowHeight, LowSag));
            var upper = rails.AddRope(rope, mesh =>
            {
                Hang(mesh, from, to, HandHeight, HandSag);
                int hangers = Mathf.RoundToInt((to.X - from.X) / HangerGap);
                for (int i = 1; i < hangers; i++)
                    Bar(mesh, Point(from, to, HandHeight, HandSag, (float)i / hangers), Point(from, to, 0f, 0f, (float)i / hangers), HangerThickness);
            });
            rails._sides.Add((upper, row.Key - middle));
        }
        return rails;
    }

    public override void _Process(double delta)
    {
        if (GetViewport()?.GetCamera3D() is not { } camera) return;
        float toward = camera.GlobalBasis.Z.Z;
        foreach (var (upper, outward) in _sides) upper.Visible = toward * outward <= 0f;
    }

    private MeshInstance3D AddRope(Material material, System.Action<ImmediateMesh> draw)
    {
        var mesh = new ImmediateMesh();
        mesh.SurfaceBegin(Mesh.PrimitiveType.Triangles, material);
        draw(mesh);
        mesh.SurfaceEnd();
        var node = new MeshInstance3D { Mesh = mesh, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
        AddChild(node);
        return node;
    }

    private static Vector3 Point(Vector3 from, Vector3 to, float height, float sag, float t) =>
        from.Lerp(to, t) + Vector3.Up * (height - sag * 4f * t * (1f - t));

    private static void Hang(ImmediateMesh mesh, Vector3 from, Vector3 to, float height, float sag)
    {
        for (int i = 0; i < Segments; i++)
            Bar(mesh, Point(from, to, height, sag, (float)i / Segments), Point(from, to, height, sag, (i + 1f) / Segments), Thickness);
    }

    /// <summary>A square bar from <paramref name="a"/> to <paramref name="b"/>.</summary>
    private static void Bar(ImmediateMesh mesh, Vector3 a, Vector3 b, float half)
    {
        var along = (b - a).Normalized();
        var side = along.Cross(Mathf.Abs(along.Y) > 0.9f ? Vector3.Right : Vector3.Up).Normalized() * half;
        var up = side.Cross(along).Normalized() * half;
        foreach (var (n, w) in new[] { (up, side), (-up, side), (side, up), (-side, up) })
        {
            mesh.SurfaceSetNormal(n.Normalized());
            foreach (var v in new[] { a + n - w, a + n + w, b + n + w, a + n - w, b + n + w, b + n - w }) mesh.SurfaceAddVertex(v);
        }
    }
}
