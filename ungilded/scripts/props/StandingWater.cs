using Godot;

namespace Ungilded.Props;

/// <summary>The sheets of standing water a field raises and drains (<c>field_flood.tscn</c>), as a prop sees them.</summary>
public static class StandingWater
{
    private static readonly StringName Group = "standing_water";

    /// <summary>World height of the surface over <paramref name="prop"/>, or null where no sheet stands.</summary>
    public static float? Over(Node3D prop)
    {
        var at = prop.GlobalPosition;
        float? top = null;
        foreach (var node in prop.GetTree().GetNodesInGroup(Group))
        {
            if (node is not MeshInstance3D { Mesh: not null } sheet || sheet.IsQueuedForDeletion()) continue;
            var box = sheet.GlobalTransform * sheet.GetAabb();
            if (at.X < box.Position.X || at.X > box.End.X || at.Z < box.Position.Z || at.Z > box.End.Z) continue;
            top = Mathf.Max(top ?? float.MinValue, sheet.GlobalPosition.Y);
        }
        return top;
    }
}
