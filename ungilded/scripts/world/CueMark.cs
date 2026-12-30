using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using Godot;

namespace Ungilded.World;

/// <summary>Something the interact key works on, as the party sees it from across the room.</summary>
/// <param name="Over">The place that stands for it, as in <see cref="InteractCue.ShowKey"/>.</param>
/// <param name="Things">What the faint line goes round. Empty for a thing that is part of a larger model.</param>
/// <param name="Points">World points the pointer stays above on screen.</param>
public sealed record CueMark(Node3D Over, IReadOnlyList<GeometryInstance3D> Things, IReadOnlyList<Vector3> Points)
{
    /// <summary>The outermost points of a mesh, one for each way out of a cube's middle to its sides, edges and corners.</summary>
    private static readonly ConditionalWeakTable<Mesh, Vector3[]> Tips = new();

    /// <summary>The outermost points of <paramref name="things"/>, which put the pointer over the middle of them. The corners of
    /// a box stand well clear of a round heap.</summary>
    public static Vector3[] Corners(IEnumerable<GeometryInstance3D> things) =>
        things.SelectMany(thing => TipsOf(thing).Select(tip => thing.GlobalTransform * tip)).ToArray();

    private static IEnumerable<Vector3> TipsOf(GeometryInstance3D thing) => thing switch
    {
        MeshInstance3D { Mesh: { } mesh } => Tips.GetValue(mesh, Measured),
        MultiMeshInstance3D { Multimesh: { Mesh: { } mesh } many } =>
            Enumerable.Range(0, many.InstanceCount).SelectMany(i => Tips.GetValue(mesh, Measured).Select(tip => many.GetInstanceTransform(i) * tip)),
        _ => BoxOf(thing.GetAabb()),
    };

    private static Vector3[] BoxOf(Aabb box) => Enumerable.Range(0, 8).Select(box.GetEndpoint).ToArray();

    private static Vector3[] Measured(Mesh mesh)
    {
        var corners = mesh.GetFaces();
        if (corners.Length == 0) return BoxOf(mesh.GetAabb());
        var ways = from x in Sides from y in Sides from z in Sides where (x, y, z) != (0, 0, 0) select new Vector3(x, y, z).Normalized();
        return ways.Select(way => corners.MaxBy(corner => corner.Dot(way))).Distinct().ToArray();
    }

    private static readonly int[] Sides = { -1, 0, 1 };
}
