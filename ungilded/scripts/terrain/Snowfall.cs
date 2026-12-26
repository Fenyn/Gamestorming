using Godot;

namespace Ungilded.Terrain;

/// <summary>Snow falling over a board whose layout says it snows.</summary>
public static class Snowfall
{
    private const int Flakes = 420;
    private const float FallSeconds = 6f, FallSpeed = 1.5f, Top = 9f, Padding = 5f, FlakeSize = 0.045f;

    public static GpuParticles3D Build(Vector3 boardCentre, int width, int height)
    {
        using var skin = new StandardMaterial3D
        {
            AlbedoColor = new Color(0.95f, 0.98f, 1f, 0.85f),
            ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
            Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
            BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
        };
        using var quad = new QuadMesh { Size = new Vector2(FlakeSize, FlakeSize), Material = skin };
        var half = new Vector3(width * 0.5f + Padding, 0.5f, height * 0.5f + Padding);
        // Disposed here for the reason given in ChannelMist.
        using var process = new ParticleProcessMaterial
        {
            EmissionShape = ParticleProcessMaterial.EmissionShapeEnum.Box,
            EmissionBoxExtents = half,
            Gravity = Vector3.Zero,
            Direction = new Vector3(0.25f, -1f, 0.1f),
            Spread = 9f,
            InitialVelocityMin = FallSpeed * 0.8f,
            InitialVelocityMax = FallSpeed * 1.2f,
            ScaleMin = 0.6f,
            ScaleMax = 1.4f,
        };
        return new GpuParticles3D
        {
            Name = "Snowfall",
            Amount = Flakes,
            Lifetime = FallSeconds,
            Preprocess = FallSeconds,
            DrawPass1 = quad,
            Position = new Vector3(boardCentre.X, Top, boardCentre.Z),
            VisibilityAabb = new Aabb(new Vector3(-half.X - 4f, -Top - 2f, -half.Z - 4f), new Vector3(half.X * 2f + 8f, Top + 3f, half.Z * 2f + 8f)),
            ProcessMaterial = process,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        };
    }
}
