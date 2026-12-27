using System.Collections.Generic;
using Godot;
using Ungilded.Props;

namespace Ungilded.Terrain;

/// <summary>
/// The deep woods round a walked map: the models of the <see cref="TreeProp"/> kinds, drawn many at a time with one
/// MultiMesh for each kind, shade and patch of ground. The scenery shader thins the leaves that hide the party and the trees
/// the camera stands in, which <see cref="TreeFader"/> does for a single tree.
/// </summary>
[Tool]
public partial class WoodsBatch : Node3D
{
    private const float PatchMetres = 16f;

    /// <summary>How much a tree's size varies, each way, as in <see cref="TreeProp"/>.</summary>
    private const float SizeSpread = 0.08f;

    private readonly record struct Kind(Mesh[] Models, Mesh[] Far, Material? Skin, float Fill, float Ghost);

    private readonly Dictionary<PackedScene, Kind> _kinds = new();
    private readonly Dictionary<(Mesh Mesh, Material? Skin, float Fill, float Ghost, float Shade, Vector2I Patch), List<Transform3D>> _places = new();
    private readonly List<MultiMeshInstance3D> _drawn = new();

    /// <summary>The clean cut the trees wear, set before <see cref="Build"/>; while it is on, <see cref="KeepInView"/> has no part.</summary>
    public TreeCut? Cut { get; set; }

    /// <summary>Stand one tree with its foot at <paramref name="at"/>. False for a kind that has no model.</summary>
    /// <param name="far">Take the model with fewer triangles, where the kind has one.</param>
    public bool Add(PackedScene scene, Vector3 at, float shade, bool far)
    {
        var kind = KindOf(scene);
        if (kind.Models.Length == 0) return false;
        int hx = Mathf.RoundToInt(at.X * 100f), hz = Mathf.RoundToInt(at.Z * 100f);
        int index = (int)(MapHash.Hash01(hx, hz, 0x7E3A) * kind.Models.Length) % kind.Models.Length;
        var mesh = far && kind.Far.Length == kind.Models.Length ? kind.Far[index] : kind.Models[index];
        float size = 1f + (MapHash.Hash01(hz, hx, 0x51C7) * 2f - 1f) * SizeSpread;
        var key = (mesh, kind.Skin, kind.Fill, kind.Ghost, shade, new Vector2I(Mathf.FloorToInt(at.X / PatchMetres), Mathf.FloorToInt(at.Z / PatchMetres)));
        if (!_places.TryGetValue(key, out var list)) _places[key] = list = new List<Transform3D>();
        list.Add(new Transform3D(new Basis(Vector3.Up, MapHash.Hash01(hx, hz, 0x51C7) * Mathf.Tau).Scaled(Vector3.One * size), at));
        return true;
    }

    /// <summary>Draw every tree added.</summary>
    public void Build()
    {
        foreach (var (key, places) in _places)
        {
            var multi = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, Mesh = key.Mesh, InstanceCount = places.Count };
            for (int i = 0; i < places.Count; i++) multi.SetInstanceTransform(i, places[i]);
            var node = new MultiMeshInstance3D { Multimesh = multi, MaterialOverride = Cut?.Skin(key.Skin) ?? key.Skin };
            AddChild(node);
            node.SetInstanceShaderParameter("fill", key.Fill);
            node.SetInstanceShaderParameter("ghost", key.Ghost);
            node.SetInstanceShaderParameter("room_light", key.Shade);
            node.SetInstanceShaderParameter("clears_eye", 1f);
            _drawn.Add(node);
        }
        _places.Clear();
    }

    /// <summary>Thin the leaves that hide <paramref name="box"/> (world space) from the camera.</summary>
    public void KeepInView(Aabb box)
    {
        if (Cut is { On: true }) return;
        foreach (var node in _drawn)
        {
            node.SetInstanceShaderParameter("box_min", box.Position);
            node.SetInstanceShaderParameter("box_size", box.Size);
        }
    }

    private Kind KindOf(PackedScene scene)
    {
        if (_kinds.TryGetValue(scene, out var kind)) return kind;
        var node = scene.Instantiate();
        if (node is TreeProp tree && SceneryCatalog.On)
            kind = new Kind(ToArray(tree.Models), ToArray(tree.FarModels), tree.ModelMaterial, tree.ModelFill, tree.ModelGhostShare);
        else
            kind = new Kind(System.Array.Empty<Mesh>(), System.Array.Empty<Mesh>(), null, 0f, 1f);
        node.Free();
        return _kinds[scene] = kind;
    }

    private static Mesh[] ToArray(Godot.Collections.Array<Mesh> meshes)
    {
        var copy = new Mesh[meshes.Count];
        meshes.CopyTo(copy, 0);
        return copy;
    }
}
