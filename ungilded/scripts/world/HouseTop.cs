using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The closed top of a cut house. It fills the outline of the walls that still stand. The top of the foot fills
/// the whole footprint, so an open shop front or a porch does not stay behind as a hole.</summary>
public static class HouseTop
{
    /// <summary>Metres: how far under the cut the walls are read, how far over it the top lies, how far its rim comes down, the
    /// shortest piece of wall that counts, and how far behind the edge a closed opening lies.</summary>
    private const float Under = 0.02f, Over = 0.015f, Rim = 0.06f, Shortest = 0.15f, Behind = 0.02f;

    /// <summary>A piece of wall that runs straight along x or z. It lies at <c>At</c> on the other axis and looks to its plus or minus side.</summary>
    private readonly record struct Wall(float At, float From, float To, int Looks);

    /// <param name="walls">The meshes of the floor that stands, and where each is in the space of the top.</param>
    /// <param name="footprint">In the space of the top. What it fills when the walls give no outline.</param>
    /// <param name="ground">For the foot, and for a wall that is only a facing: where the ground is. Openings in the footprint are filled, and closed down to there.</param>
    public static ArrayMesh Build(IEnumerable<(Mesh Mesh, Transform3D At)> walls, float height, Rect2 footprint, Material material, float? ground = null)
    {
        var (acrossX, acrossZ) = (new List<Wall>(), new List<Wall>());
        foreach (var (mesh, at) in walls) Slice(mesh, at, height - Under, acrossX, acrossZ);
        var (xs, zs) = (Lines(acrossX, acrossZ), Lines(acrossZ, acrossX));
        if (ground != null) (xs, zs) = (With(xs, footprint.Position.X, footprint.End.X), With(zs, footprint.Position.Y, footprint.End.Y));
        var filled = Fill(acrossX, acrossZ, xs, zs);
        if (!filled.Cast<bool>().Any(cell => cell)) (xs, zs, filled) = (new[] { footprint.Position.X, footprint.End.X }, new[] { footprint.Position.Y, footprint.End.Y }, new[,] { { true } });
        var openings = new bool[filled.GetLength(0), filled.GetLength(1)];
        if (ground != null) FillFootprint(xs, zs, filled, openings, footprint);
        return Draw(xs, zs, filled, openings, height + Over, ground ?? 0f, material);
    }

    private static float[] With(float[] lines, float from, float to) => lines.Append(Snap(from)).Append(Snap(to)).Distinct().Order().ToArray();

    private static void FillFootprint(float[] xs, float[] zs, bool[,] filled, bool[,] openings, Rect2 footprint)
    {
        for (int x = 0; x + 1 < xs.Length; x++)
            for (int z = 0; z + 1 < zs.Length; z++)
            {
                if (filled[x, z] || !footprint.HasPoint(new Vector2(xs[x] + xs[x + 1], zs[z] + zs[z + 1]) * 0.5f)) continue;
                filled[x, z] = openings[x, z] = true;
            }
    }

    private static void Slice(Mesh mesh, Transform3D at, float height, List<Wall> acrossX, List<Wall> acrossZ)
    {
        var corners = mesh.GetFaces();
        for (int i = 0; i < corners.Length; i++) corners[i] = at * corners[i];
        for (int i = 0; i + 2 < corners.Length; i += 3)
        {
            var (a, b, c) = (corners[i], corners[i + 1], corners[i + 2]);
            if (Mathf.Min(a.Y, Mathf.Min(b.Y, c.Y)) >= height || Mathf.Max(a.Y, Mathf.Max(b.Y, c.Y)) <= height) continue;
            var face = (c - a).Cross(b - a).Normalized();
            var cut = new List<Vector3>(3);
            foreach (var (p, q) in new[] { (a, b), (b, c), (c, a) })
                if (p.Y < height != q.Y < height) cut.Add(p.Lerp(q, (height - p.Y) / (q.Y - p.Y)));
            if (cut.Count != 2) continue;
            var (s, e) = (cut[0], cut[1]);
            if (Mathf.Abs(face.X) > 0.95f) acrossX.Add(new Wall(Snap(s.X), Mathf.Min(s.Z, e.Z), Mathf.Max(s.Z, e.Z), face.X > 0f ? 1 : -1));
            else if (Mathf.Abs(face.Z) > 0.95f) acrossZ.Add(new Wall(Snap(s.Z), Mathf.Min(s.X, e.X), Mathf.Max(s.X, e.X), face.Z > 0f ? 1 : -1));
        }
    }

    private static float Snap(float at) => Mathf.Snapped(at, 0.01f);

    /// <summary>Where the outline can turn: the walls that stand across this axis, and the ends of those along it.</summary>
    private static float[] Lines(List<Wall> across, List<Wall> along) =>
        across.Where(wall => wall.To - wall.From >= Shortest).Select(wall => wall.At)
            .Concat(along.Where(wall => wall.To - wall.From >= Shortest).SelectMany(wall => new[] { Snap(wall.From), Snap(wall.To) }))
            .Distinct().Order().ToArray();

    /// <summary>A cell is inside when it looks at the back of a wall in two of the four directions, so an open door does not let the
    /// outside in. A cell the outside cannot reach is inside too.</summary>
    private static bool[,] Fill(List<Wall> acrossX, List<Wall> acrossZ, float[] xs, float[] zs)
    {
        var filled = new bool[Mathf.Max(0, xs.Length - 1), Mathf.Max(0, zs.Length - 1)];
        var votes = new int[filled.GetLength(0), filled.GetLength(1)];
        Count(acrossX, xs, zs, (x, z) => votes[x, z]++);
        Count(acrossZ, zs, xs, (z, x) => votes[x, z]++);
        for (int x = 0; x < filled.GetLength(0); x++)
            for (int z = 0; z < filled.GetLength(1); z++)
                filled[x, z] = votes[x, z] >= 2;
        FillHoles(filled);
        return filled;
    }

    private static void Count(List<Wall> walls, float[] lines, float[] rows, System.Action<int, int> vote)
    {
        for (int row = 0; row + 1 < rows.Length; row++)
        {
            float middle = (rows[row] + rows[row + 1]) * 0.5f;
            var steps = new int[lines.Length];
            foreach (var wall in walls)
                if (wall.From <= middle && middle < wall.To && System.Array.BinarySearch(lines, wall.At) is >= 0 and var line) steps[line] += wall.Looks;
            int behind = 0, ahead = steps.Sum();
            for (int cell = 0; cell + 1 < lines.Length; cell++)
            {
                behind -= steps[cell];
                ahead -= steps[cell];
                if (behind > 0) vote(cell, row);
                if (ahead > 0) vote(cell, row);
            }
        }
    }

    private static void FillHoles(bool[,] filled)
    {
        int wide = filled.GetLength(0), deep = filled.GetLength(1);
        var open = new bool[wide, deep];
        var next = new Stack<(int X, int Z)>();
        void Reach(int x, int z)
        {
            if (x < 0 || z < 0 || x >= wide || z >= deep || open[x, z] || filled[x, z]) return;
            open[x, z] = true;
            next.Push((x, z));
        }
        for (int x = 0; x < wide; x++)
        {
            Reach(x, 0);
            Reach(x, deep - 1);
        }
        for (int z = 0; z < deep; z++)
        {
            Reach(0, z);
            Reach(wide - 1, z);
        }
        while (next.TryPop(out var at))
        {
            Reach(at.X - 1, at.Z);
            Reach(at.X + 1, at.Z);
            Reach(at.X, at.Z - 1);
            Reach(at.X, at.Z + 1);
        }
        for (int x = 0; x < wide; x++)
            for (int z = 0; z < deep; z++)
                filled[x, z] = !open[x, z];
    }

    private static ArrayMesh Draw(float[] xs, float[] zs, bool[,] filled, bool[,] openings, float y, float ground, Material material)
    {
        var tool = new SurfaceTool();
        tool.Begin(Mesh.PrimitiveType.Triangles);
        tool.SetMaterial(material);
        int wide = filled.GetLength(0), deep = filled.GetLength(1);
        bool In(int x, int z) => x >= 0 && z >= 0 && x < wide && z < deep && filled[x, z];
        void Quad(Vector3 normal, Vector3 a, Vector3 b, Vector3 c, Vector3 d)
        {
            tool.SetNormal(normal);
            foreach (var corner in new[] { a, b, c, a, c, d }) tool.AddVertex(corner);
        }
        var down = Vector3.Down * Rim;
        void Side(Vector3 normal, Vector3 a, Vector3 b, bool opening)
        {
            Quad(normal, a, b, b + down, a + down);
            if (!opening) return;
            (a, b) = (a - normal * Behind, b - normal * Behind);
            var foot = Vector3.Down * (y - ground);
            Quad(normal, a, b, b + foot, a + foot);
        }
        for (int z = 0; z < deep; z++)
        {
            for (int x = 0; x < wide; x++)
            {
                if (!filled[x, z]) continue;
                int start = x;
                while (In(x + 1, z)) x++;
                Quad(Vector3.Up, new(xs[start], y, zs[z]), new(xs[x + 1], y, zs[z]), new(xs[x + 1], y, zs[z + 1]), new(xs[start], y, zs[z + 1]));
            }
            for (int x = 0; x < wide; x++)
            {
                if (!filled[x, z]) continue;
                Vector3 nw = new(xs[x], y, zs[z]), ne = new(xs[x + 1], y, zs[z]), se = new(xs[x + 1], y, zs[z + 1]), sw = new(xs[x], y, zs[z + 1]);
                if (!In(x, z - 1)) Side(Vector3.Forward, ne, nw, openings[x, z]);
                if (!In(x, z + 1)) Side(Vector3.Back, sw, se, openings[x, z]);
                if (!In(x - 1, z)) Side(Vector3.Left, nw, sw, openings[x, z]);
                if (!In(x + 1, z)) Side(Vector3.Right, se, ne, openings[x, z]);
            }
        }
        return tool.Commit();
    }
}
