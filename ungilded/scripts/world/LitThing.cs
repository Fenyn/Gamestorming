using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>One sprite or model with the light of <see cref="TargetGlow"/> round it.</summary>
public abstract class LitThing
{
    private static readonly StringName ShownParameter = "shown", LineParameter = "line_color", EdgeParameter = "edge_color";

    /// <summary>The materials that draw the light.</summary>
    protected abstract IReadOnlyList<ShaderMaterial> Lines { get; }

    public abstract bool Alive { get; }

    public void Show(float share)
    {
        foreach (var line in Lines) line.SetShaderParameter(ShownParameter, share);
    }

    /// <summary>Draw the light in <paramref name="line"/>, with <paramref name="edge"/> outside it.</summary>
    public void Paint(Color line, Color edge)
    {
        foreach (var material in Lines)
        {
            material.SetShaderParameter(LineParameter, line);
            material.SetShaderParameter(EdgeParameter, edge);
        }
    }

    /// <summary>Take what the thing shows this frame.</summary>
    public virtual void Refresh() { }

    /// <summary>Leave the thing as it was.</summary>
    public abstract void Release();
}

/// <summary>The line round a sprite, on the picture it shows now.</summary>
public sealed class LitSprite : LitThing
{
    private static readonly StringName TowardCamera = "toward_camera";

    /// <summary>Metres the line stands before the body.</summary>
    private const float Ahead = 0.01f;

    private readonly Sprite3D _sprite;
    private readonly ShaderMaterial _line;
    private readonly Material? _before;
    private Texture2D? _drawn;
    private Rect2 _frame;
    private bool _flipped;

    public LitSprite(Sprite3D sprite, ShaderMaterial line, bool billboard)
    {
        _sprite = sprite;
        _line = (ShaderMaterial)line.Duplicate();
        _line.SetShaderParameter("billboard", billboard);
        var toward = (sprite.MaterialOverride as ShaderMaterial)?.GetShaderParameter(TowardCamera) ?? default;
        _line.SetShaderParameter(TowardCamera, (toward.VariantType == Variant.Type.Float ? toward.AsSingle() : 0f) + Ahead);
        // The line lies over the dark edge of a person, which shows again as the line fades.
        _line.NextPass = _before = sprite.MaterialOverlay;
        Refresh();
        sprite.MaterialOverlay = _line;
    }

    protected override IReadOnlyList<ShaderMaterial> Lines => new[] { _line };

    public override bool Alive => GodotObject.IsInstanceValid(_sprite);

    public override void Refresh()
    {
        if (_sprite.Texture is not { } texture) return;
        var frame = FrameOf(texture);
        if (texture == _drawn && frame == _frame && _sprite.FlipH == _flipped) return;
        (_drawn, _frame, _flipped) = (texture, frame, _sprite.FlipH);
        _line.SetShaderParameter("sprite_tex", texture);
        _line.SetShaderParameter("frame", new Vector4(frame.Position.X, frame.Position.Y, frame.Size.X, frame.Size.Y));
        _line.SetShaderParameter("flipped", _flipped);
        _line.SetShaderParameter("pixel_size", _sprite.PixelSize);
    }

    private Rect2 FrameOf(Texture2D texture)
    {
        var page = texture is AtlasTexture { Region.Size: { X: > 0f, Y: > 0f } } atlas ? atlas.Region : new Rect2(Vector2.Zero, texture.GetSize());
        if (_sprite.RegionEnabled) page = new Rect2(page.Position + _sprite.RegionRect.Position, _sprite.RegionRect.Size);
        var cell = page.Size / new Vector2(_sprite.Hframes, _sprite.Vframes);
        return new Rect2(page.Position + cell * _sprite.FrameCoords, cell);
    }

    public override void Release()
    {
        if (Alive && _sprite.MaterialOverlay == _line) _sprite.MaterialOverlay = _before;
    }
}

/// <summary>The line round a model: a grown copy of its shape under it.</summary>
public sealed class LitModel : LitThing
{
    private readonly Node3D _model;
    private readonly ShaderMaterial[] _lines;
    private readonly List<MeshInstance3D> _shells;

    /// <param name="mask">Marks the thing on screen. Its next pass draws the line, and the pass after that the edge.</param>
    public LitModel(GeometryInstance3D model, Mesh shell, IEnumerable<Transform3D> places, ShaderMaterial mask)
    {
        _model = model;
        var marks = (ShaderMaterial)mask.Duplicate();
        var line = (ShaderMaterial)mask.NextPass.Duplicate();
        var edge = (ShaderMaterial)line.NextPass.Duplicate();
        marks.NextPass = line;
        line.NextPass = edge;
        _lines = new[] { line, edge };
        _shells = places.Select(at => new MeshInstance3D
        {
            Mesh = shell,
            Transform = at,
            MaterialOverride = marks,
            Layers = model.Layers,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        }).ToList();
        foreach (var part in _shells) model.AddChild(part);
    }

    protected override IReadOnlyList<ShaderMaterial> Lines => _lines;

    public override bool Alive => GodotObject.IsInstanceValid(_model);

    public override void Release()
    {
        foreach (var part in _shells.Where(GodotObject.IsInstanceValid)) part.QueueFree();
    }
}
