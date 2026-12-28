using Godot;

namespace Ungilded.Combat;

/// <summary>The drawn paper of the ghost page: a faint fill, an edge with clipped corners, an inner rule, stitches down the left,
/// the pages behind it and two rules across; or the same sheet as solid paper.</summary>
public partial class GhostPageSheet : Control
{
    [Export] public Control Head { get; set; } = null!;
    [Export] public Control Foot { get; set; } = null!;
    [Export] public Color Fill { get; set; } = new(0.1f, 0.17f, 0.22f, 0.3f);
    [Export] public float Clip { get; set; } = 12f;
    [Export] public float Edge { get; set; } = 2f;
    /// <summary>Room outside the paper for the stitches on the left and the pages behind on the right and below.</summary>
    [Export] public float Outside { get; set; } = 8f;
    [Export] public float InnerInset { get; set; } = 6f;
    [Export] public float StitchStep { get; set; } = 36f;
    [Export] public Vector2 Stitch { get; set; } = new(12f, 4f);
    [Export] public Color Ink { get => _ink; set { if (_ink == value) return; _ink = value; QueueRedraw(); } }

    [ExportGroup("Paper")]
    /// <summary>A sheet of paper in place of light.</summary>
    [Export] public bool Solid { get; set; }
    [Export] public Color PaperEdge { get; set; } = new(0.796f, 0.722f, 0.584f);
    [Export] public Color PaperUnder { get; set; } = new(0.447f, 0.365f, 0.267f);
    [Export] public Color PaperFleck { get; set; } = new(0.835f, 0.769f, 0.639f);
    [Export] public Color PaperShine { get; set; } = new(0.925f, 0.886f, 0.8f);
    [Export] public int Flecks { get; set; } = 420;
    [Export] public float FleckSize { get; set; } = 3f;

    private Color _ink = Colors.White;

    public override void _Draw()
    {
        var paper = new Rect2(Outside, 0, Size - new Vector2(Outside * 2f, Outside));
        if (Solid) DrawPaper(paper);
        else DrawLight(paper);
        for (float y = paper.Position.Y + StitchStep * 0.75f; y < paper.End.Y - Clip; y += StitchStep)
            DrawRect(new Rect2(new Vector2(paper.Position.X - Stitch.X * 0.5f, Mathf.Round(y)), Stitch), _ink with { A = 0.7f });
        Rule(Head.GetGlobalRect().End.Y + 4f, paper, 0.5f);
        Rule(Foot.GetGlobalRect().Position.Y - 8f, paper, 0.3f);
    }

    private void Rule(float y, Rect2 paper, float strength)
        => DrawRect(new Rect2(paper.Position.X + 18f, Mathf.Round(y - GlobalPosition.Y), paper.Size.X - 36f, Edge), _ink with { A = strength });

    private void Outline(Rect2 rect, Color colour)
    {
        var line = Corners(rect, Clip);
        DrawPolyline(new[] { line[0], line[1], line[2], line[3], line[4], line[5], line[6], line[7], line[0] }, colour, Edge);
    }

    private static Vector2[] Corners(Rect2 r, float c) => new Vector2[]
    {
        new(r.Position.X + c, r.Position.Y), new(r.End.X - c, r.Position.Y), new(r.End.X, r.Position.Y + c), new(r.End.X, r.End.Y - c),
        new(r.End.X - c, r.End.Y), new(r.Position.X + c, r.End.Y), new(r.Position.X, r.End.Y - c), new(r.Position.X, r.Position.Y + c),
    };

    private void DrawLight(Rect2 paper)
    {
        for (int i = 2; i >= 1; i--) Outline(new Rect2(paper.Position + Vector2.One * (i * Outside * 0.5f), paper.Size), _ink with { A = 0.22f / i });
        DrawColoredPolygon(Corners(paper, Clip), Fill);
        Outline(paper.Grow(-Edge * 0.5f), _ink with { A = 0.85f });
        Outline(paper.Grow(-InnerInset), _ink with { A = 0.25f });
    }

    private void DrawPaper(Rect2 paper)
    {
        DrawColoredPolygon(Corners(new Rect2(paper.Position + Vector2.One * Outside, paper.Size), Clip), PaperUnder);
        DrawColoredPolygon(Corners(paper, Clip), PaperEdge);
        var face = paper.Grow(-InnerInset);
        DrawColoredPolygon(Corners(face, Clip), Fill);
        var random = new RandomNumberGenerator { Seed = 7 };
        var room = face.Grow(-Clip);
        for (int i = 0; i < Flecks; i++)
        {
            var at = room.Position + new Vector2(random.Randf(), random.Randf()) * room.Size;
            DrawRect(new Rect2((at / FleckSize).Floor() * FleckSize, Vector2.One * FleckSize), i % 3 == 0 ? PaperShine : PaperFleck);
        }
    }
}
