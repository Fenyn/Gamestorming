using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Combat;

/// <summary>Redraws a unit's sprite over the darkened board, at the place and size the camera shows it. A body drawn in
/// several rows gets one quad for each, the farthest first.</summary>
public partial class StudySprite : Node2D
{
    [Export] public ShaderMaterial Look { get; set; } = null!;
    /// <summary>Sprite pixels around the picture that the outline's light can reach.</summary>
    [Export] public int Margin { get; set; } = 3;
    /// <summary>How far the tone must fall from one pixel to the next for an inner line, 0 to 1.</summary>
    [Export] public float ToneStep { get; set; } = 0.102f;

    private readonly List<(ColorRect Quad, ShaderMaterial Material)> _quads = new();
    private readonly List<Drawn> _drawn = new();

    private readonly record struct Drawn(Sprite3D Sprite, Rect2 Screen, Vector2 Pixels, StudyPage? Page);

    /// <summary>The body's rect on screen, without the empty part of its picture.</summary>
    public Rect2 Body { get; private set; }
    /// <summary>Screen pixels to one sprite pixel.</summary>
    public float Cell { get; private set; } = 3f;
    public bool Shows => _drawn.Count > 0;

    /// <summary>Follow the unit for this frame, or draw nothing for null.</summary>
    public void Follow(UnitVisual3D? unit, Camera3D camera)
    {
        _drawn.Clear();
        if (unit is { BodyShown: true, Presence: TokenPresence.Shown or TokenPresence.Translucent } && unit.IsVisibleInTree())
        {
            IEnumerable<Sprite3D> parts = unit.StudyRows.Count > 0
                ? unit.StudyRows.OrderByDescending(row => camera.GlobalPosition.DistanceSquaredTo(row.GlobalPosition))
                : new[] { unit.StudyBody };
            foreach (var part in parts)
                if (Place(part, camera) is { } placed) _drawn.Add(placed);
        }
        Rect2? body = null;
        for (int i = 0; i < _drawn.Count; i++)
        {
            var part = _drawn[i];
            Bind(i, part);
            if (part.Page is not { } page) continue;
            var own = OnScreen(part, page.Body);
            body = body?.Merge(own) ?? own;
            Cell = Mathf.Max(1f, part.Screen.Size.Y / part.Pixels.Y);
        }
        Body = body ?? default;
        for (int i = 0; i < _quads.Count; i++) _quads[i].Quad.Visible = i < _drawn.Count;
    }

    public void SetLook(StringName parameter, Variant value)
    {
        foreach (var (_, material) in _quads) material.SetShaderParameter(parameter, value);
    }

    /// <summary>Show the lines from this height of the screen down.</summary>
    public void SetLineHeight(float y)
    {
        for (int i = 0; i < _drawn.Count; i++)
        {
            var part = _drawn[i];
            _quads[i].Material.SetShaderParameter("line_row", Mathf.Floor((y - part.Screen.Position.Y) / part.Screen.Size.Y * part.Pixels.Y));
        }
    }

    /// <summary>Hide the body from this height of the screen down.</summary>
    public void CutBelow(float y)
    {
        for (int i = 0; i < _drawn.Count; i++)
        {
            var part = _drawn[i];
            _quads[i].Material.SetShaderParameter("cut_row", (y - part.Screen.Position.Y) / part.Screen.Size.Y * part.Pixels.Y);
        }
    }

    /// <summary>The pictures the body is drawn from now, the farthest first.</summary>
    public IEnumerable<(Texture2D Page, Vector4 Sheet, Vector2 Pixels, bool Flip, Rect2 Screen)> Pictures
        => _drawn.Select(part => (part.Sprite.Texture, Sheet(part.Sprite), part.Pixels, part.Sprite.FlipH, part.Screen));

    /// <summary>The line pixel nearest to a share of the body's rect, on screen.</summary>
    public Vector2 Spot(Vector2 share)
    {
        var wanted = Body.Position + Body.Size * share;
        Vector2? best = null;
        foreach (var at in LinePoints())
            if (best is not { } kept || at.DistanceSquaredTo(wanted) < kept.DistanceSquaredTo(wanted)) best = at;
        return best ?? wanted;
    }

    /// <summary>The middle of every line pixel, on screen.</summary>
    public IEnumerable<Vector2> LinePoints()
    {
        foreach (var part in _drawn)
            if (part.Page is { } page)
                foreach (var pixel in page.Lines) yield return OnScreen(part, new Rect2I(pixel, Vector2I.One)).GetCenter();
    }

    /// <summary>The sprite is a full billboard, so it covers an upright rect of the screen.</summary>
    private Drawn? Place(Sprite3D sprite, Camera3D camera)
    {
        if (sprite.Texture is not { } page || camera.IsPositionBehind(sprite.GlobalPosition)) return null;
        var pixels = new Vector2(page.GetWidth() / sprite.Hframes, page.GetHeight() / sprite.Vframes);
        var basis = camera.GlobalBasis.Orthonormalized();
        var size = sprite.PixelSize * sprite.GlobalBasis.Scale;
        Vector3 Corner(float x, float y) => sprite.GlobalPosition + basis.X * (size.X * (x + sprite.Offset.X)) + basis.Y * (size.Y * (y + sprite.Offset.Y));
        var low = camera.UnprojectPosition(Corner(-pixels.X * 0.5f, pixels.Y * 0.5f));
        var high = camera.UnprojectPosition(Corner(pixels.X * 0.5f, -pixels.Y * 0.5f));
        if (high.X - low.X < 1f || high.Y - low.Y < 1f) return null;
        return new(sprite, new Rect2(low, high - low), pixels, StudyPage.Read(page, sprite.Hframes, sprite.Vframes, sprite.Frame, ToneStep));
    }

    private static Rect2 OnScreen(Drawn part, Rect2I on)
    {
        float x = part.Sprite.FlipH ? part.Pixels.X - on.End.X : on.Position.X;
        var step = part.Screen.Size / part.Pixels;
        return new(part.Screen.Position + new Vector2(x, on.Position.Y) * step, (Vector2)on.Size * step);
    }

    private static Vector4 Sheet(Sprite3D sprite)
        => new(sprite.Hframes, sprite.Vframes, sprite.Frame % sprite.Hframes, sprite.Frame / sprite.Hframes);

    private void Bind(int index, Drawn part)
    {
        if (index == _quads.Count)
        {
            var made = (ShaderMaterial)Look.Duplicate();
            made.SetShaderParameter("margin", (float)Margin);
            made.SetShaderParameter("tone_step", ToneStep);
            var rect = new ColorRect { Material = made, MouseFilter = Control.MouseFilterEnum.Ignore };
            AddChild(rect);
            _quads.Add((rect, made));
        }
        var (quad, material) = _quads[index];
        var grow = part.Screen.Size / part.Pixels * Margin;
        quad.Position = part.Screen.Position - grow;
        quad.Size = part.Screen.Size + grow * 2f;
        material.SetShaderParameter("page", part.Sprite.Texture);
        material.SetShaderParameter("sheet", Sheet(part.Sprite));
        material.SetShaderParameter("pixels", part.Pixels);
        material.SetShaderParameter("flip", part.Sprite.FlipH);
    }
}
