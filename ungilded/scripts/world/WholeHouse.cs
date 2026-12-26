using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Draws a cut house whole for a view, in dots that fill in. The house is held, so <see cref="HouseCutaway"/> leaves it
/// alone meanwhile. At share 0 the cutaway has it back.</summary>
public sealed class WholeHouse
{
    private const float Close = 0.01f;
    private static readonly StringName[] Shades = { "level_part", "wall_part" };

    private readonly CutHouse _house;
    private readonly HouseCutaway _cutaway;
    private readonly Shader _lit, _unshaded;
    private readonly Dictionary<Material, Material> _copies;
    private readonly List<OverheadPiece> _off = new();
    private readonly List<Node3D> _lids = new();
    private ShaderMaterial? _shade;
    private bool _held;

    public WholeHouse(CutHouse house, HouseCutaway cutaway, Shader lit, Shader unshaded, Dictionary<Material, Material> copies) =>
        (_house, _cutaway, _lit, _unshaded, _copies) = (house, cutaway, lit, unshaded, copies);

    /// <summary>Draw <paramref name="share"/> of what is cut off, 0 to 1.</summary>
    public void Show(float share)
    {
        if (_house.Dissolves)
        {
            if (share > 0f) _cutaway.Hold(_house);
            _house.ShowWhole(share);
            if (share <= 0f) _cutaway.Release(_house);
            return;
        }
        if (share <= 0f)
        {
            Release();
            return;
        }
        if (!_held) Hold();
        foreach (var part in _off) part.Keep(share);
        // The room under the cut stays until the walls above it are whole.
        foreach (var lid in _lids) lid.Visible = share < 1f;
        if (_shade == null) return;
        foreach (var name in Shades) _shade.SetShaderParameter(name, Mathf.Lerp(Shade(name), 1f, share));
    }

    private void Hold()
    {
        _held = true;
        _cutaway.Hold(_house);
        var parts = _house.Floors.Where((_, i) => _house.Tops[i] > _house.Shown + Close).ToList();
        if (_house.Roof is { } roof && _house.Shown < _house.Size.Y - Close) parts.Add(roof);
        _lids.AddRange(_house.Lids.Where(lid => lid.Visible));
        foreach (var part in parts)
        {
            var piece = new OverheadPiece(part, _lit, _unshaded, _copies);
            piece.Keep(0f);
            Cast(piece, GeometryInstance3D.ShadowCastingSetting.On);
            _off.Add(piece);
        }
        if (_house.Floors[0] is MeshInstance3D { MaterialOverlay: ShaderMaterial } foot)
            foot.MaterialOverlay = _shade = (ShaderMaterial)_house.FootShade!.Duplicate();
    }

    private void Release()
    {
        if (!_held) return;
        _held = false;
        foreach (var piece in _off)
        {
            // Off first: the whole material is back on the next line.
            Cast(piece, GeometryInstance3D.ShadowCastingSetting.ShadowsOnly);
            piece.Keep(1f);
        }
        foreach (var lid in _lids) lid.Visible = true;
        if (_shade != null) ((MeshInstance3D)_house.Floors[0]).MaterialOverlay = _house.FootShade;
        _shade = null;
        _off.Clear();
        _lids.Clear();
        _cutaway.Release(_house);
    }

    private float Shade(StringName name)
    {
        var skin = (ShaderMaterial)_house.FootShade!;
        var own = skin.GetShaderParameter(name);
        return (own.VariantType == Variant.Type.Nil ? RenderingServer.ShaderGetParameterDefault(skin.Shader.GetRid(), name) : own).AsSingle();
    }

    private static void Cast(OverheadPiece piece, GeometryInstance3D.ShadowCastingSetting setting)
    {
        foreach (var mesh in piece.Meshes) mesh.CastShadow = setting;
    }
}
