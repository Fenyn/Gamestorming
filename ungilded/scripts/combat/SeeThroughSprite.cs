using Godot;

namespace Ungilded.Combat;

/// <summary>Draws a lit sprite see-through. The sprite shader cuts its pixels out whole, and the engine gives a cut-out
/// shader no transparency, so a see-through sprite takes the same shader without the cut-out line.</summary>
public sealed class SeeThroughSprite
{
    /// <summary>The name lit_sprite.gdshader tests around its cut-out line, and where a shader keeps its other form.</summary>
    private const string Define = "SEE_THROUGH", Meta = "see_through";

    private readonly GeometryInstance3D _part;
    private readonly ShaderMaterial? _material;
    private readonly Shader? _whole, _clear;

    /// <summary>Compiles the see-through shader once for all sprites, at load and not at the first aim.</summary>
    public SeeThroughSprite(GeometryInstance3D part)
    {
        _part = part;
        _material = part.MaterialOverride as ShaderMaterial;
        _whole = _material?.Shader;
        if (_whole == null || !_whole.Code.Contains(Define)) return;
        if (!_whole.HasMeta(Meta)) _whole.SetMeta(Meta, new Shader { Code = $"#define {Define}\n{_whole.Code}" });
        _clear = _whole.GetMeta(Meta).As<Shader>();
    }

    public void Set(float transparency)
    {
        if (_part.Transparency != transparency) _part.Transparency = transparency;
        var shader = transparency > 0f ? _clear : _whole;
        if (_clear != null && _material!.Shader != shader) _material.Shader = shader;
    }
}
