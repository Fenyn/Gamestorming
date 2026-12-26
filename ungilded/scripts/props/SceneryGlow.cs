using System.Collections.Generic;
using Godot;

namespace Ungilded.Props;

/// <summary>Models that shine by themselves: the mushrooms of the swamp and the sewer rooms.</summary>
public static class SceneryGlow
{
    public const string Material = "scenery_rooms_glow", CaveMaterial = "scenery_rooms_glow_cave";

    /// <summary>How much of its own colour a glowing model gives off.</summary>
    private const float Fill = 0.2f, CaveFill = 0.7f;

    /// <summary>The same for a snowed-over rock, so the snow on its shaded side stays pale, as on the snow trees.</summary>
    private const float SnowFill = 0.4f;

    /// <summary>Lights the glowing models among <paramref name="built"/> and returns the list.</summary>
    public static List<MultiMeshInstance3D> Light(List<MultiMeshInstance3D> built)
    {
        foreach (var node in built)
            if (node.Multimesh.Mesh.ResourcePath.Contains("rooms_snow_rock")) node.SetInstanceShaderParameter("fill", SnowFill);
            else if (node.Multimesh.Mesh.ResourcePath.Contains("glow_shroom"))
                node.SetInstanceShaderParameter("fill", node.MaterialOverride.ResourcePath.Contains(CaveMaterial) ? CaveFill : Fill);
        return built;
    }
}
