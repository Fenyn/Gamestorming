using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.World;

/// <summary>The shape of a mesh with one normal at each corner, so that it grows without tearing apart at its hard edges.
/// A plant of many loose leaves, or a heap of hay, gets one plain shape round all of them, since a line round every leaf reads as noise.</summary>
public static class ShellMesh
{
    /// <summary>Corners this near each other are one, metres.</summary>
    private const float Weld = 0.0005f;

    /// <summary>A mesh is loose when it has this many separate pieces, none of them longer than this share of the whole.</summary>
    private const int LoosePieces = 40;
    private const float LongestLoose = 0.6f;

    /// <summary>The largest mesh that is wrapped, metres corner to corner. A tree keeps the line of its crown.</summary>
    private const float LargestWrapped = 2f;

    /// <summary>The same for a mesh made only of flat scraps, as hay is, whatever the length of its longest one.</summary>
    private const float LargestScraps = 4f;

    /// <summary>Directions round and up a wrapped shape is measured in.</summary>
    private const int WrapSides = 24, WrapRows = 12;

    private readonly record struct Shape(List<Vector3> Corners, List<Vector3> Normals, int[] Indices);

    public static ArrayMesh Of(Mesh mesh) => Built(ShapeOf(mesh.GetFaces(), mesh.GetAabb()));

    /// <summary>The same, worked out off the main thread.</summary>
    public static async Task<ArrayMesh> Ahead(Mesh mesh)
    {
        var (faces, box) = (mesh.GetFaces(), mesh.GetAabb());
        return Built(await Task.Run(() => ShapeOf(faces, box)));
    }

    private static Shape ShapeOf(Vector3[] faces, Aabb box)
    {
        var cornerAt = new Dictionary<Vector3I, int>();
        var corners = new List<Vector3>();
        var normals = new List<Vector3>();
        var indices = new int[faces.Length];
        for (int i = 0; i < faces.Length; i++)
        {
            var key = (Vector3I)(faces[i] / Weld).Round();
            if (!cornerAt.TryGetValue(key, out int corner))
            {
                cornerAt[key] = corner = corners.Count;
                corners.Add(faces[i]);
                normals.Add(Vector3.Zero);
            }
            indices[i] = corner;
        }
        if (IsLoose(corners, indices, box.Size.Length(), out var body)) return Wrapped(body);
        for (int i = 0; i + 2 < faces.Length; i += 3)
        {
            // A front face winds clockwise.
            var normal = (faces[i] - faces[i + 2]).Cross(faces[i] - faces[i + 1]);
            for (int c = 0; c < 3; c++) normals[indices[i + c]] += normal;
        }
        var middle = box.GetCenter();
        for (int i = 0; i < normals.Count; i++)
            normals[i] = normals[i].IsZeroApprox() ? (corners[i] - middle).Normalized() : normals[i].Normalized();

        return new Shape(corners, normals, indices);
    }

    /// <param name="body">The corners to wrap: all of them, or those of the heap that scraps lie on.</param>
    private static bool IsLoose(List<Vector3> corners, int[] indices, float whole, out List<Vector3> body)
    {
        body = corners;
        if (whole > LargestScraps) return false;
        var root = new int[corners.Count];
        for (int i = 0; i < root.Length; i++) root[i] = i;
        int Root(int at)
        {
            while (root[at] != at) at = root[at] = root[root[at]];
            return at;
        }
        for (int i = 0; i + 2 < indices.Length; i += 3)
        {
            root[Root(indices[i])] = Root(indices[i + 1]);
            root[Root(indices[i + 1])] = Root(indices[i + 2]);
        }
        var pieces = new Dictionary<int, Aabb>();
        for (int i = 0; i < corners.Count; i++)
            pieces[Root(i)] = pieces.TryGetValue(Root(i), out var box) ? box.Expand(corners[i]) : new Aabb(corners[i], Vector3.Zero);
        if (pieces.Count < LoosePieces) return false;
        if (IsScraps(indices, Root, pieces.Count))
        {
            body = HeapOf(corners, indices, Root) ?? corners;
            return true;
        }
        if (whole > LargestWrapped) return false;
        foreach (var box in pieces.Values)
            if (box.Size.Length() > whole * LongestLoose) return false;
        return true;
    }

    /// <summary>True when every piece has an open edge, so that none of them is a solid.</summary>
    private static bool IsScraps(int[] indices, System.Func<int, int> root, int pieces)
    {
        var uses = new Dictionary<(int, int), int>();
        for (int i = 0; i < indices.Length; i++)
        {
            int from = indices[i], to = indices[i % 3 == 2 ? i - 2 : i + 1];
            var edge = from < to ? (from, to) : (to, from);
            uses[edge] = uses.GetValueOrDefault(edge) + 1;
        }
        var open = new HashSet<int>();
        foreach (var (edge, count) in uses)
            if (count == 1) open.Add(root(edge.Item1));
        return open.Count == pieces;
    }

    /// <summary>The corners of the piece that holds most of the surface, or null where no piece does.</summary>
    private static List<Vector3>? HeapOf(List<Vector3> corners, int[] indices, System.Func<int, int> root)
    {
        var areas = new Dictionary<int, float>();
        float all = 0f;
        for (int i = 0; i + 2 < indices.Length; i += 3)
        {
            var from = corners[indices[i]];
            float area = (corners[indices[i + 1]] - from).Cross(corners[indices[i + 2]] - from).Length();
            areas[root(indices[i])] = areas.GetValueOrDefault(root(indices[i])) + area;
            all += area;
        }
        foreach (var (piece, area) in areas)
        {
            if (area <= all * 0.5f) continue;
            var heap = new List<Vector3>();
            for (int i = 0; i < corners.Count; i++)
                if (root(i) == piece) heap.Add(corners[i]);
            return heap;
        }
        return null;
    }

    /// <summary>A shape drawn tight round the corners: in each direction, the corner that lies farthest out.</summary>
    private static Shape Wrapped(List<Vector3> corners)
    {
        var points = new List<Vector3>();
        var ways = new List<Vector3>();
        var indices = new List<int>();
        for (int row = 0; row <= WrapRows; row++)
            for (int side = 0; side < WrapSides; side++)
            {
                float down = Mathf.Pi * row / WrapRows, round = Mathf.Tau * side / WrapSides;
                var way = new Vector3(Mathf.Sin(down) * Mathf.Cos(round), Mathf.Cos(down), Mathf.Sin(down) * Mathf.Sin(round));
                var farthest = corners[0];
                foreach (var corner in corners)
                    if (corner.Dot(way) > farthest.Dot(way)) farthest = corner;
                points.Add(farthest);
                ways.Add(way);
                if (row == WrapRows) continue;
                int next = (side + 1) % WrapSides, here = row * WrapSides, below = here + WrapSides;
                indices.AddRange(new[] { here + side, here + next, below + side, here + next, below + next, below + side });
            }
        return new Shape(points, ways, indices.ToArray());
    }

    private static ArrayMesh Built(Shape shape)
    {
        var (corners, normals, indices) = shape;
        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = corners.ToArray();
        arrays[(int)Mesh.ArrayType.Normal] = normals.ToArray();
        arrays[(int)Mesh.ArrayType.Index] = indices;
        var shell = new ArrayMesh();
        if (corners.Count > 0) shell.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
        return shell;
    }
}
