using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Content;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// Instances each prop model at its marker and checks that its mesh bounds match the brief within
/// <see cref="Tolerance"/>, that its triangle count is in budget, and that each surface either
/// samples the atlas with nearest filtering from an uncompressed texture with no mipmaps or is the
/// unshaded void of an opening. Rendered, it stands the Player beside the models under one wall
/// torch and saves the game camera view (<see cref="FarDistance"/> m, pitch and FOV of the combat
/// rig) to <see cref="ShotPath"/> and a closer view to <see cref="CloseShotPath"/>. Then, for each
/// of <see cref="DetailTargets"/>, it moves the Player and the torch to the matching spots and saves a view from
/// its distance as <c>prop_&lt;target&gt;.png</c> in <see cref="DetailShotDirectory"/>.
/// </summary>
public partial class PropModelSpike : SpikeBase
{
    /// <summary>Per model, by index: its scene, the marker it stands on, its expected bounds in its
    /// own space (position and size, metres) and its triangle budget (least, most).</summary>
    [Export] public PackedScene[] Models { get; set; } = [];
    [Export] public Node3D[] Spots { get; set; } = [];
    [Export] public Vector3[] BoundsPositions { get; set; } = [];
    [Export] public Vector3[] BoundsSizes { get; set; } = [];
    [Export] public Vector2[] TriangleBudgets { get; set; } = [];
    [Export] public PackedScene? ActorScene { get; set; }
    [Export] public Node3D? ActorSpot { get; set; }
    [Export] public Camera3D? Camera { get; set; }
    [Export] public Node3D? Pivot { get; set; }

    /// <summary>Largest difference, metres, between a measured and an expected bound.</summary>
    [Export] public float Tolerance { get; set; } = 0.02f;

    /// <summary>Camera yaw and pitch, degrees, and the two framing distances, metres.</summary>
    [Export] public Vector2 Orbit { get; set; } = new(20f, 42f);
    [Export] public float FarDistance { get; set; } = 18f;
    [Export] public float CloseDistance { get; set; } = 6f;
    [Export] public string ShotPath { get; set; } = "";
    [Export] public string CloseShotPath { get; set; } = "";
    [Export] public float SettleSeconds { get; set; } = 1f;

    /// <summary>Detail views, by index: what the camera looks at, where the Player stands, where the
    /// torch hangs, and the camera distance in metres.</summary>
    [Export] public Node3D[] DetailTargets { get; set; } = [];
    [Export] public Node3D[] DetailActorSpots { get; set; } = [];
    [Export] public Node3D[] DetailTorchSpots { get; set; } = [];
    [Export] public float[] DetailDistances { get; set; } = [];
    [Export] public Node3D? Torch { get; set; }
    [Export] public string DetailShotDirectory { get; set; } = "";

    protected override async Task RunSpikeAsync(DataManager data)
    {
        int count = Models.Length;
        Check($"every model has a spot, bounds and budget ({count} models)", count > 0
            && new[] { Spots.Length, BoundsPositions.Length, BoundsSizes.Length, TriangleBudgets.Length }.All(n => n == count));
        for (int i = 0; i < new[] { count, Spots.Length, BoundsPositions.Length, BoundsSizes.Length, TriangleBudgets.Length }.Min(); i++)
            CheckModel(Models[i], Spots[i], new Aabb(BoundsPositions[i], BoundsSizes[i]), TriangleBudgets[i]);
        if (Headless)
        {
            GD.Print("[props] shots are rendered only, skipped");
            return;
        }
        if (ActorScene == null || ActorSpot == null || Camera == null || Pivot == null)
        {
            Check("stage nodes are bound", false);
            return;
        }
        GetWindow().SetFlag(Window.Flags.NoFocus, true);
        PartyActor.Attach(ActorSpot, ActorScene, PrologueCast.PlayerId, Vector2.Down);
        Camera.MakeCurrent();
        await Shoot(FarDistance, ShotPath, Pivot);
        await Shoot(CloseDistance, CloseShotPath, Pivot);
        int views = DetailTargets.Length;
        Check($"every detail view has a Player spot, torch spot and distance ({views})", Torch != null
            && new[] { DetailActorSpots.Length, DetailTorchSpots.Length, DetailDistances.Length }.All(n => n == views));
        if (Torch == null) return;
        for (int i = 0; i < new[] { views, DetailActorSpots.Length, DetailTorchSpots.Length, DetailDistances.Length }.Min(); i++)
        {
            ActorSpot.GlobalPosition = DetailActorSpots[i].GlobalPosition;
            Torch.GlobalPosition = DetailTorchSpots[i].GlobalPosition;
            string file = $"prop_{DetailTargets[i].Name.ToString().ToSnakeCase()}.png";
            await Shoot(DetailDistances[i], DetailShotDirectory.PathJoin(file), DetailTargets[i]);
        }
    }

    private void CheckModel(PackedScene? scene, Node3D spot, Aabb expected, Vector2 budget)
    {
        if (scene?.Instantiate() is not Node3D root)
        {
            Check("prop model scene is assigned", false);
            return;
        }
        string name = scene.ResourcePath.GetFile();
        spot.AddChild(root);
        var meshes = Meshes(root).ToList();
        Check($"{name} has a mesh ({meshes.Count})", meshes.Count > 0);
        if (meshes.Count == 0) return;

        var bounds = meshes.Select(m => LocalTo(root, m) * m.Mesh.GetAabb()).Aggregate((a, b) => a.Merge(b));
        float error = Mathf.Max(Largest(bounds.Position - expected.Position), Largest(bounds.Size - expected.Size));
        Check($"{name} bounds {Text(bounds.Position)} + {Text(bounds.Size)} match {Text(expected.Position)} + {Text(expected.Size)} (off {error:0.000} m)",
            error <= Tolerance);

        int triangles = meshes.Sum(m => m.Mesh.GetFaces().Length / 3);
        Check($"{name} has {triangles} triangles ({budget.X} to {budget.Y})", triangles >= budget.X && triangles <= budget.Y);

        foreach (var mesh in meshes)
            for (int s = 0; s < mesh.Mesh.GetSurfaceCount(); s++)
                CheckMaterial(name, mesh.GetActiveMaterial(s));
    }

    private void CheckMaterial(string name, Material? material)
    {
        if (material is BaseMaterial3D { AlbedoTexture: null } plain)
        {
            Check($"{name} untextured surface {plain.ResourceName} is unshaded (the void of an opening)",
                plain.ShadingMode == BaseMaterial3D.ShadingModeEnum.Unshaded);
            return;
        }
        if (material is not BaseMaterial3D standard || standard.AlbedoTexture is not { } texture)
        {
            Check($"{name} surface has a textured standard material", false);
            return;
        }
        using var image = texture.GetImage();
        Check($"{name} samples {texture.ResourcePath.GetFile()} with nearest filtering, uncompressed, no mipmaps "
            + $"(filter {standard.TextureFilter}, compressed {image.IsCompressed()}, mipmaps {image.HasMipmaps()})",
            standard.TextureFilter == BaseMaterial3D.TextureFilterEnum.Nearest && !image.IsCompressed() && !image.HasMipmaps());
    }

    private static IEnumerable<MeshInstance3D> Meshes(Node node)
    {
        if (node is MeshInstance3D { Mesh: not null } mesh) yield return mesh;
        foreach (var child in node.GetChildren())
            foreach (var found in Meshes(child))
                yield return found;
    }

    private static Transform3D LocalTo(Node3D root, Node3D node)
    {
        var transform = Transform3D.Identity;
        for (Node? n = node; n != null && n != root; n = n.GetParent())
            if (n is Node3D n3) transform = n3.Transform * transform;
        return transform;
    }

    private static float Largest(Vector3 v) => Mathf.Max(Mathf.Abs(v.X), Mathf.Max(Mathf.Abs(v.Y), Mathf.Abs(v.Z)));

    private static string Text(Vector3 v) => $"({v.X:0.000}, {v.Y:0.000}, {v.Z:0.000})";

    private async Task Shoot(float distance, string path, Node3D target)
    {
        float yaw = Mathf.DegToRad(Orbit.X), pitch = Mathf.DegToRad(Orbit.Y);
        float horizontal = distance * Mathf.Cos(pitch);
        var pivot = target.GlobalPosition;
        Camera!.GlobalPosition = pivot + new Vector3(horizontal * Mathf.Sin(yaw), distance * Mathf.Sin(pitch), horizontal * Mathf.Cos(yaw));
        Camera.LookAt(pivot, Vector3.Up);
        await WaitSeconds(SettleSeconds);
        Check($"{path.GetFile()} saved", SaveViewportCapture(path) == Error.Ok);
    }
}
