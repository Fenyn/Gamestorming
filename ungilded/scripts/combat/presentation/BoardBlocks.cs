using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// Pooled box meshes for rule objects standing on the board (spell walls, spell objects, illusory
/// objects). One <see cref="BoxMesh"/> per size and one material per colour, shared by every box.
/// The owner places boxes, then calls <see cref="Finish"/> to hide the ones it did not use.
/// </summary>
public sealed class BoardBlocks
{
    private readonly Node3D _parent;
    private readonly List<MeshInstance3D> _pool = new();
    private readonly Dictionary<Vector3I, BoxMesh> _meshes = new();
    private readonly Dictionary<Color, StandardMaterial3D> _materials = new();
    private int _used;

    public BoardBlocks(Node3D parent) => _parent = parent;

    /// <summary>Boxes placed since the last <see cref="Finish"/>.</summary>
    public int Count { get; private set; }

    /// <summary>Place a box of <paramref name="size"/> whose bottom centre is <paramref name="foot"/>.
    /// A colour with alpha below 1 draws see-through; <paramref name="glow"/> adds emission.</summary>
    public void Place(Vector3 foot, Vector3 size, Color color, bool glow = false)
    {
        MeshInstance3D mi;
        if (_used < _pool.Count) mi = _pool[_used];
        else
        {
            mi = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.On };
            _pool.Add(mi);
            _parent.AddChild(mi);
        }
        _used++;
        mi.Mesh = MeshFor(size);
        mi.MaterialOverride = MaterialFor(color, glow);
        mi.CastShadow = color.A < 1f ? GeometryInstance3D.ShadowCastingSetting.Off : GeometryInstance3D.ShadowCastingSetting.On;
        mi.Position = foot + new Vector3(0f, size.Y * 0.5f, 0f);
        mi.Visible = true;
    }

    public void Finish()
    {
        Count = _used;
        for (int i = _used; i < _pool.Count; i++) _pool[i].Visible = false;
        _used = 0;
    }

    private BoxMesh MeshFor(Vector3 size)
    {
        var key = new Vector3I(Mathf.RoundToInt(size.X * 1000), Mathf.RoundToInt(size.Y * 1000), Mathf.RoundToInt(size.Z * 1000));
        if (!_meshes.TryGetValue(key, out var mesh)) _meshes[key] = mesh = new BoxMesh { Size = size };
        return mesh;
    }

    private StandardMaterial3D MaterialFor(Color color, bool glow)
    {
        var key = glow ? color with { R = -1f - color.R } : color;
        if (_materials.TryGetValue(key, out var material)) return material;
        material = new StandardMaterial3D
        {
            AlbedoColor = color,
            Roughness = 0.9f,
            TextureFilter = BaseMaterial3D.TextureFilterEnum.Nearest,
            Transparency = color.A < 1f ? BaseMaterial3D.TransparencyEnum.Alpha : BaseMaterial3D.TransparencyEnum.Disabled,
            EmissionEnabled = glow,
            Emission = color,
            EmissionEnergyMultiplier = glow ? 0.6f : 0f,
        };
        _materials[key] = material;
        return material;
    }
}
