using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>One thin slash of light across a control: a line that tapers to nothing at both ends, white in
/// the middle with a coloured edge. An animation drives <see cref="Drawn"/> and <see cref="Thickness"/>.</summary>
[Tool]
public partial class SlashMark : Control
{
    /// <summary>Where the slash starts and ends, as shares of the control's size.</summary>
    [Export] public Vector2 From { get; set; } = new(0.12f, 0.24f);
    [Export] public Vector2 To { get; set; } = new(0.9f, 0.7f);

    /// <summary>How far the line bows from straight, as a share of its length.</summary>
    [Export] public float Bow { get; set; } = 0.05f;

    /// <summary>Greatest width as a share of the control's height.</summary>
    [Export] public float Width { get; set; } = 0.012f;

    /// <summary>The coloured edge's width over the white middle's.</summary>
    [Export] public float EdgeScale { get; set; } = 2.6f;

    [Export] public Color Core { get; set; } = Colors.White;
    [Export] public Color Edge { get; set; } = new(0.8f, 0.06f, 0.08f, 0.85f);

    [Export] public int Segments { get; set; } = 28;

    private float _drawn, _thickness = 1f;

    /// <summary>Share of the line drawn so far.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")]
    public float Drawn { get => _drawn; set { _drawn = value; QueueRedraw(); } }

    /// <summary>Share of the width left as it dies away.</summary>
    [Export(PropertyHint.Range, "0,2,0.01")]
    public float Thickness { get => _thickness; set { _thickness = value; QueueRedraw(); } }

    public override void _Draw()
    {
        if (_drawn <= 0.02f || _thickness <= 0.02f) return;
        Blade(EdgeScale, Edge);
        Blade(1f, Core);
    }

    private void Blade(float scale, Color color)
    {
        Vector2 a = From * Size, b = To * Size;
        var along = b - a;
        var side = along.Orthogonal().Normalized();
        float half = Width * Size.Y * 0.5f * scale * _thickness;
        var points = new Vector2[Segments * 2];
        for (int i = 0; i < Segments; i++)
        {
            float s = i / (Segments - 1f), t = s * _drawn;
            var middle = a + along * t + side * Mathf.Sin(t * Mathf.Pi) * Bow * along.Length();
            // Widest two thirds along, so the leading end looks like the cut's point.
            float w = half * Mathf.Max(Mathf.Sin(Mathf.Pow(s, 1.6f) * Mathf.Pi), 0.02f);
            points[i] = middle + side * w;
            points[^(i + 1)] = middle - side * w;
        }
        DrawColoredPolygon(points, color);
    }
}
