using System.Collections.Generic;
using Godot;

namespace Ungilded.Props;

/// <summary>Collects the places of many small models and draws each kind with one MultiMesh for each patch of ground, so a
/// whole map of grass stays a few dozen draws and a patch out of view costs nothing.</summary>
public sealed class SceneryBatch
{
    /// <summary>Metres along one side of a patch.</summary>
    private const int PatchMetres = 16;

    private readonly Dictionary<(string Mesh, SceneryModel Model, Vector2I Patch), List<Transform3D>> _places = new();

    /// <summary>Stand <paramref name="model"/> with its foot at <paramref name="at"/>, as tall as a sprite of
    /// <paramref name="height"/> metres. <paramref name="roll"/> (0 to 1) picks the variant and <paramref name="turn"/> the angle.</summary>
    public void Add(SceneryModel model, Vector3 at, float height, float roll, float turn)
    {
        var key = (model.MeshPath(roll), model, new Vector2I(Mathf.FloorToInt(at.X / PatchMetres), Mathf.FloorToInt(at.Z / PatchMetres)));
        if (!_places.TryGetValue(key, out var list)) _places[key] = list = new List<Transform3D>();
        var basis = new Basis(Vector3.Up, model.Turns ? turn * Mathf.Tau : 0f).Scaled(Vector3.One * (height / model.Height));
        list.Add(new Transform3D(basis, at));
    }

    /// <summary>Add the drawn patches under <paramref name="parent"/> and return them.</summary>
    public List<MultiMeshInstance3D> Build(Node3D parent)
    {
        var built = new List<MultiMeshInstance3D>();
        foreach (var ((mesh, model, _), places) in _places)
        {
            var multi = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, Mesh = GD.Load<Mesh>(mesh), InstanceCount = places.Count };
            for (int i = 0; i < places.Count; i++) multi.SetInstanceTransform(i, places[i]);
            var node = new MultiMeshInstance3D
            {
                Multimesh = multi,
                MaterialOverride = GD.Load<Material>(model.MaterialPath),
                CastShadow = model.Shadow ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.Off,
            };
            parent.AddChild(node);
            built.Add(node);
        }
        _places.Clear();
        return built;
    }
}
