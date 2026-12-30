using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A small pointer over each thing the interact key works on, while the party is away from it. It is drawn on the
/// screen, so the depth blur and the tone map leave it crisp.</summary>
public partial class FarPointers : CanvasLayer
{
    [Export] public Texture2D Picture { get; set; } = null!;

    /// <summary>Screen pixels to one of the picture's.</summary>
    [Export] public int PixelScale { get; set; } = 3;

    /// <summary>Multiplies the picture, whose own colour is warm, to the pale white of the line.</summary>
    [Export] public Color Tint { get; set; } = new(1.04f, 1.09f, 1.22f);

    /// <summary>Pixels between the thing and the tip of the pointer.</summary>
    [Export] public float Gap { get; set; } = 6f;

    [Export] public float FadeSeconds { get; set; } = 0.12f;

    private sealed class Pointer(TextureRect picture)
    {
        public readonly TextureRect Picture = picture;
        public IReadOnlyList<Vector3> Points = Array.Empty<Vector3>();
        public float Share;
    }

    private readonly Dictionary<Node3D, Pointer> _pointers = new();
    private HashSet<Node3D> _wanted = new();

    /// <summary>The thing whose words show, which needs no pointer.</summary>
    public Node3D? Named { get; set; }

    public void Point(IReadOnlyList<CueMark> marks)
    {
        _wanted = marks.Select(mark => mark.Over).ToHashSet();
        foreach (var mark in marks)
        {
            if (!_pointers.TryGetValue(mark.Over, out var pointer)) _pointers[mark.Over] = pointer = new Pointer(Draw());
            pointer.Points = mark.Points;
        }
    }

    private TextureRect Draw()
    {
        var picture = new TextureRect
        {
            Texture = Picture,
            TextureFilter = CanvasItem.TextureFilterEnum.Nearest,
            Scale = Vector2.One * PixelScale,
            MouseFilter = Control.MouseFilterEnum.Ignore,
            Modulate = Colors.Transparent,
        };
        AddChild(picture);
        return picture;
    }

    public override void _Process(double delta)
    {
        var camera = GetViewport().GetCamera3D();
        foreach (var (over, pointer) in _pointers.ToList())
        {
            bool stays = _wanted.Contains(over);
            pointer.Share = Mathf.MoveToward(pointer.Share, stays && over != Named ? 1f : 0f, (float)delta / FadeSeconds);
            if (!stays && pointer.Share <= 0f)
            {
                pointer.Picture.QueueFree();
                _pointers.Remove(over);
                continue;
            }
            pointer.Picture.Modulate = Tint with { A = pointer.Share };
            pointer.Picture.Visible = pointer.Share > 0f && camera != null && !pointer.Points.Any(camera.IsPositionBehind);
            if (pointer.Picture.Visible) Place(pointer, camera!);
        }
    }

    private void Place(Pointer pointer, Camera3D camera)
    {
        var points = pointer.Points.Select(point => camera.UnprojectPosition(point)).ToList();
        var size = Picture.GetSize() * PixelScale;
        float middle = (points.Min(point => point.X) + points.Max(point => point.X)) * 0.5f;
        pointer.Picture.Position = new Vector2(middle - size.X * 0.5f, points.Min(point => point.Y) - Gap - size.Y).Round();
    }

    /// <summary>The pointers go while a menu has the game paused, and fade in after it.</summary>
    public override void _Notification(int what)
    {
        if (what != NotificationPaused) return;
        foreach (var pointer in _pointers.Values) (pointer.Share, pointer.Picture.Visible) = (0f, false);
    }
}
