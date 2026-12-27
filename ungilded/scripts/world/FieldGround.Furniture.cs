using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>What stands on the floor of a room: the outlines of the colliders in the group "furniture". The party's body bumps into
/// the colliders themselves. This answers for everyone who is put or sent somewhere without a body.</summary>
public sealed partial class FieldGround
{
    private static readonly StringName FurnitureGroup = "furniture";

    /// <summary>Metres between the places <see cref="ClearBeside"/> tries, and the farthest it looks.</summary>
    private const float SearchStep = 0.15f, SearchReach = 2.5f;

    private const int SearchWays = 16;

    /// <summary>Metres up to which the party walks over a thing.</summary>
    private const float Low = 0.3f;

    private readonly List<(Vector2[] Outline, Rect2 Box)> _furniture = new();

    /// <summary>Add the furniture that stands under <paramref name="root"/>, which must be in the tree.</summary>
    public void AddFurniture(Node root)
    {
        foreach (var node in root.FindChildren("*", nameof(StaticBody3D), owned: false))
        {
            if (!node.IsInGroup(FurnitureGroup)) continue;
            var shapes = node.GetChildren().OfType<CollisionShape3D>().ToList();
            if (shapes.All(shape => shape.Shape is ConvexPolygonShape3D)) OutlinedBodies.Add((StaticBody3D)node);
            foreach (var shape in shapes)
            {
                if (shape.Shape is not ConvexPolygonShape3D solid) continue;
                if (solid.Points.Max(point => point.Y) < Low) continue;
                var place = shape.GlobalTransform;
                var outline = Geometry2D.ConvexHull(solid.Points.Select(point => place * point).Select(at => new Vector2(at.X, at.Z)).ToArray());
                var box = new Rect2(outline[0], Vector2.Zero);
                foreach (var corner in outline) box = box.Expand(corner);
                _furniture.Add((outline, box));
            }
        }
    }

    /// <summary>Metres from <paramref name="world"/> to the nearest furniture, less than zero inside it. Past <paramref name="reach"/> it
    /// is <paramref name="reach"/>.</summary>
    public float Clearance(Vector3 world, float reach = 1f)
    {
        var at = new Vector2(world.X, world.Z);
        float least = reach;
        foreach (var (outline, box) in _furniture)
        {
            if (!box.Grow(reach).HasPoint(at)) continue;
            float edge = float.PositiveInfinity;
            for (int i = 1; i < outline.Length; i++)
                edge = Mathf.Min(edge, at.DistanceTo(Geometry2D.GetClosestPointToSegment(at, outline[i - 1], outline[i])));
            least = Mathf.Min(least, Geometry2D.IsPointInPolygon(at, outline) ? -edge : edge);
        }
        return least;
    }

    /// <summary>The nearest floor to <paramref name="world"/> that is <paramref name="room"/> metres clear of furniture, or
    /// <paramref name="world"/> itself where there is none.</summary>
    public Vector3 ClearBeside(Vector3 world, float room)
    {
        if (_furniture.Count == 0 || Clearance(world) >= room) return world;
        for (float far = SearchStep; far <= SearchReach; far += SearchStep)
            for (int way = 0; way < SearchWays; way++)
            {
                var at = world + Vector3.Right.Rotated(Vector3.Up, Mathf.Tau * way / SearchWays) * far;
                if (Clearance(at) >= room && TryHeightAt(at, out float height)) return at with { Y = height };
            }
        return world;
    }
}
