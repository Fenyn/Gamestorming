using System.Linq;
using Godot;

namespace Ungilded.Fx;

/// <summary>Uneven lumps of stone, a few shapes shared by every effect that breaks the floor.</summary>
public static class StoneChunks
{
    private const int Shapes = 6;
    private static readonly int[] Faces = { 0, 2, 1, 1, 2, 3, 4, 5, 6, 5, 7, 6, 0, 1, 4, 1, 5, 4, 2, 6, 3, 3, 6, 7, 0, 4, 2, 2, 4, 6, 1, 3, 5, 3, 7, 5 };
    private static ArrayMesh[]? _shapes;

    public static Mesh Shape(int index) => (_shapes ??= Enumerable.Range(0, Shapes).Select(Make).ToArray())[index % Shapes];

    /// <summary>A block with every corner knocked out of place, about a metre across.</summary>
    private static ArrayMesh Make(int seed)
    {
        var random = new RandomNumberGenerator { Seed = (ulong)seed + 40 };
        var corners = Enumerable.Range(0, 8).Select(corner => new Vector3((corner & 1) - 0.5f, ((corner >> 1) & 1) - 0.5f, ((corner >> 2) & 1) - 0.5f)
            * new Vector3(random.RandfRange(0.45f, 1.15f), random.RandfRange(0.35f, 0.95f), random.RandfRange(0.45f, 1.15f))).ToArray();
        var skin = new SurfaceTool();
        skin.Begin(Mesh.PrimitiveType.Triangles);
        for (int face = 0; face < Faces.Length; face += 3)
        {
            var (a, b, c) = (corners[Faces[face]], corners[Faces[face + 1]], corners[Faces[face + 2]]);
            var out_ = (c - a).Cross(b - a).Normalized();
            if (out_.Dot(a + b + c) < 0) (b, c, out_) = (c, b, -out_);
            foreach (var point in new[] { a, b, c })
            {
                skin.SetNormal(out_);
                skin.SetUV(new Vector2(point.X + 0.5f, point.Y + point.Z + 0.5f));
                skin.AddVertex(point);
            }
        }
        return skin.Commit();
    }
}
