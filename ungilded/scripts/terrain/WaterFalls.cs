using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>The water that falls down the front of a channel in a room: a sheet of moving streaks in front of the plain
/// face, foam where it lands and spray over the foam. Looks only.</summary>
public static class WaterFalls
{
    private const string FallShader = "res://assets/shaders/water_fall.gdshader", FoamShader = "res://assets/shaders/water_foam.gdshader";
    private const float Out = 0.05f, LipReach = 0.35f, FoamReach = 1.5f, FoamLift = 0.03f, Bury = 0.1f;

    /// <summary>The falls of <paramref name="layout"/>, a skirt whose board lies <paramref name="margin"/> tiles in.</summary>
    public static Node3D Build(MapLayout layout, TerrainHeightMap heights, int margin)
    {
        var root = new Node3D { Name = "WaterFalls", Position = new Vector3(-margin, 0f, -margin) };
        for (int y = margin; y < layout.Height - margin - 1; y++)
            for (int x = margin; x < layout.Width - margin; x++)
            {
                if (!Falls(layout, x, y) || Falls(layout, x - 1, y)) continue;
                int end = x;
                while (Falls(layout, end + 1, y)) end++;
                AddFall(root, x, end + 1, y + 1, GridSpace.GridToWorld(new PF2eVec(x, y), heights).Y, GridSpace.GridToWorld(new PF2eVec(x, y + 1), heights).Y);
            }
        return root;
    }

    private static bool Falls(MapLayout layout, int x, int y) => layout.GetTile(x, y) == TileRole.Water && layout.GetTile(x, y + 1) == TileRole.Water
        && layout.GetElevation(x, y) - layout.GetElevation(x, y + 1) >= 2;

    private static void AddFall(Node3D root, float from, float to, float z, float top, float bottom)
    {
        float width = to - from, middle = (from + to) * 0.5f, height = top - bottom + Bury;
        var sheet = new ShaderMaterial { Shader = GD.Load<Shader>(FallShader) };
        sheet.SetShaderParameter("size", new Vector2(width, height));
        Add(root, new QuadMesh { Size = new Vector2(width, height), Material = sheet }, new Vector3(middle, top - height * 0.5f + 0.02f, z + Out), Vector3.Zero);

        AddFoam(root, width, FoamReach, new Vector3(middle, bottom + FoamLift, z + Out + FoamReach * 0.5f), 1f, 0f);
        AddFoam(root, width, LipReach, new Vector3(middle, top + FoamLift, z + Out - LipReach * 0.5f), 0.35f, 180f);

        using var process = new ParticleProcessMaterial
        {
            EmissionShape = ParticleProcessMaterial.EmissionShapeEnum.Box,
            EmissionBoxExtents = new Vector3(width * 0.5f, 0.02f, 0.12f),
            Direction = new Vector3(0f, 1f, 0.55f),
            Spread = 28f,
            InitialVelocityMin = 0.7f,
            InitialVelocityMax = 1.7f,
            Gravity = new Vector3(0f, -4.5f, 0f),
            ScaleMin = 0.6f,
            ScaleMax = 1.6f,
        };
        using var skin = new StandardMaterial3D
        {
            AlbedoColor = new Color(0.8f, 0.93f, 0.9f, 0.7f),
            Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
            BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
        };
        root.AddChild(new GpuParticles3D
        {
            Name = "Spray",
            Amount = Mathf.RoundToInt(width * 16f),
            Lifetime = 0.7f,
            Preprocess = 0.7f,
            Position = new Vector3(middle, bottom + 0.05f, z + Out + 0.12f),
            VisibilityAabb = new Aabb(new Vector3(-width, -1f, -2f), new Vector3(width * 2f, 3f, 4f)),
            DrawPass1 = new QuadMesh { Size = new Vector2(0.045f, 0.045f), Material = skin },
            ProcessMaterial = process,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        });
    }

    private static void AddFoam(Node3D root, float width, float reach, Vector3 at, float strength, float turn)
    {
        var foam = new ShaderMaterial { Shader = GD.Load<Shader>(FoamShader) };
        foam.SetShaderParameter("size", new Vector2(width, reach));
        foam.SetShaderParameter("strength", strength);
        Add(root, new PlaneMesh { Size = new Vector2(width, reach), Material = foam }, at, new Vector3(0f, turn, 0f));
    }

    private static void Add(Node3D root, Mesh mesh, Vector3 at, Vector3 turn) =>
        root.AddChild(new MeshInstance3D { Mesh = mesh, Position = at, RotationDegrees = turn, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off, SortingOffset = 2f });
}
