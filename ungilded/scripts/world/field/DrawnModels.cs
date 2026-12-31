using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

internal static class DrawnModels
{
    private const float FlatThing = 0.1f;

    /// <summary>The person under <paramref name="root"/>, or else its models. A flat one is a mark, a light or a picture on the floor.</summary>
    internal static IReadOnlyList<GeometryInstance3D> Models(Node root)
    {
        var all = Under(root).Where(thing => thing.IsVisibleInTree()).ToList();
        if (all.OfType<Combat.BillboardSpriteAnimator>().FirstOrDefault() is { } person) return new[] { person };
        var models = all.OfType<MeshInstance3D>().Where(IsModel).ToList();
        return models.Count > 0 ? models : all.OfType<Sprite3D>().OrderByDescending(sprite => sprite.GetAabb().Size.LengthSquared()).Take(1).ToList();
    }

    internal static bool IsModel(MeshInstance3D thing) =>
        thing.Mesh is not (null or QuadMesh or PlaneMesh) && WorldBox(thing).Size.Y > FlatThing;

    internal static Aabb WorldBox(VisualInstance3D thing) => thing.GlobalTransform * thing.GetAabb();

    internal static IEnumerable<GeometryInstance3D> Under(Node root)
    {
        foreach (var child in root.GetChildren())
        {
            if (child is GeometryInstance3D thing) yield return thing;
            foreach (var deeper in Under(child)) yield return deeper;
        }
    }
}
