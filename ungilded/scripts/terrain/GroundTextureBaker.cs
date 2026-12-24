using Godot;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Turns a painted <see cref="GroundSheet"/> into the board's ground-top material: a nearest-filtered
/// atlas seen from straight above, so each slope samples its own tile.
/// </summary>
public static class GroundTextureBaker
{
    /// <summary>
    /// The board's shared ground-top material. <paramref name="worldOrigin"/> is the world XZ of the
    /// layout's tile (0,0) corner: the atlas is sampled relative to it, so a mesh translated away from
    /// the origin keeps its own cells. <paramref name="sludgeFlow"/> is the world XZ velocity the
    /// sludge ripple drifts at.
    /// </summary>
    public static Material Bake(GroundSheet sheet, MapLayout layout, Vector2 worldOrigin, Vector2 sludgeFlow) =>
        BuildGroundMaterial(sheet.Board!, layout.Width, layout.Height, worldOrigin, sludgeFlow);

    private const string GroundShaderPath = "res://assets/shaders/terrain_ground.gdshader";

    public const string SludgeFlowUniform = "sludge_flow";

    /// <summary>Compile the ground shader ahead of the first board.</summary>
    public static void LoadShader() => MapMaterials.LoadShader(GroundShaderPath);

    /// <summary>
    /// The board material: a straight top-down projection (terrain_ground.gdshader), NOT triplanar —
    /// on a steep slope triplanar fades toward the side projections, which sample the board-spanning
    /// atlas at garbage coordinates and smear unrelated cells across the face. The planar projection
    /// stretches a slope's own cell down the incline instead, the way RPG Maker cliff art behaves.
    /// Falls back to a triplanar StandardMaterial3D if the shader asset is missing.
    /// </summary>
    private static Material BuildGroundMaterial(Image board, int w, int h, Vector2 worldOrigin, Vector2 sludgeFlow)
    {
        var texture = ImageTexture.CreateFromImage(board);

        var shader = MapMaterials.LoadShader(GroundShaderPath);
        if (shader != null)
        {
            var material = new ShaderMaterial { ResourceName = "terrain_ground_baked", Shader = shader };
            material.SetShaderParameter("ground_texture", texture);
            material.SetShaderParameter("board_inv_size", new Vector2(1f / w, 1f / h));
            material.SetShaderParameter("board_origin", worldOrigin);
            material.SetShaderParameter(SludgeFlowUniform, sludgeFlow);
            return material;
        }

        return new StandardMaterial3D
        {
            ResourceName = "terrain_ground_baked",
            AlbedoTexture = texture,
            TextureFilter = BaseMaterial3D.TextureFilterEnum.Nearest,
            Uv1Triplanar = true,
            Uv1WorldTriplanar = true,
            Uv1Offset = new Vector3(-worldOrigin.X / w, 0f, -worldOrigin.Y / h),
            Uv1Scale = new Vector3(1f / w, 1f, 1f / h),
            Roughness = 1f,
            Metallic = 0f,
        };
    }
}
