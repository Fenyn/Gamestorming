using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>The unbroken arrows from the acting creature to its target and from each card or tag to its creature. Drawn over
/// the board and under the cards, so an arrow that starts inside a card's edge grows out of it.</summary>
public partial class AimLines : Control
{
    [Export] public float Width { get; set; } = 4f;

    /// <summary>The dark edge on each side of a line and round its head.</summary>
    [Export] public float Edge { get; set; } = 2f;
    [Export] public float Head { get; set; } = 14f;
    [Export] public Color EdgeColor { get; set; } = new(0.054902f, 0.070588f, 0.082353f, 0.95f);

    /// <summary>The line of the acting creature.</summary>
    [Export] public Color ActorColor { get; set; } = new(0.956863f, 0.956863f, 0.933333f);

    private readonly List<(Vector2 From, Vector2 To, Color Color)> _arrows = new();

    public void Begin()
    {
        _arrows.Clear();
        QueueRedraw();
    }

    /// <summary>A line with its head at <paramref name="to"/>, or the head alone when there is no room for more.</summary>
    public void Arrow(Vector2 from, Vector2 to, Color color) => _arrows.Add((from.Round(), to.Round(), color));

    public override void _Draw()
    {
        foreach (var (from, to, _) in _arrows) Draw(from, to, EdgeColor, Edge);
        foreach (var (from, to, color) in _arrows) Draw(from, to, color, 0);
    }

    private void Draw(Vector2 from, Vector2 to, Color color, float grow)
    {
        float length = from.DistanceTo(to);
        if (length < 1) return;
        var way = (to - from) / length;
        var across = way.Orthogonal() * (Head * HeadHalf + grow * CornerGrow);
        var neck = to - way * Mathf.Min(Head, length);
        if (length > Head) DrawLine(from, neck + way, color, Width + grow * 2);
        var back = neck - way * grow;
        DrawColoredPolygon(new[] { back - across, to + way * grow * TipGrow, back + across }, color);
    }

    /// <summary>Half the head's breadth as a share of its length, and how far its corners and tip move out for an even edge.</summary>
    private const float HeadHalf = 0.62f, CornerGrow = 1.8f, TipGrow = 1.9f;
}
