using Godot;
using PF2e.Data;
using Ungilded.Knowledge;

namespace Ungilded.Combat;

/// <summary>One fixed slot of the ghost page: a field's label over its value, or over a dashed blank while it is unknown.</summary>
public partial class GhostPageFact : VBoxContainer
{
    [Export] public CreatureKnowledgeField Field { get; set; }
    [Export] public int Lines { get; set; } = 1;
    [Export] public Label Title { get; set; } = null!;
    [Export] public Label Value { get; set; } = null!;
    [Export] public float LineHeight { get; set; } = 21f;
    [Export] public Color KnownInk { get; set; } = new(0.745f, 0.86f, 0.91f);
    [Export] public Color BlankInk { get; set; } = new(0.5f, 0.64f, 0.71f, 0.6f);
    [Export] public Color FlashInk { get; set; } = new(0.6f, 0.82f, 0.92f);
    [Export] public Vector2 Dash { get; set; } = new(12f, 2f);
    [Export] public float DashStep { get; set; } = 18f;
    [Export] public int Dashes { get; set; } = 3;
    [Export] public float FlashGrow { get; set; } = 5f;

    private float _flash;
    private Color _flashInk, _weakness;

    public bool Known { get; private set; }

    public override void _Ready()
    {
        Title.Text = KnowledgeRevealOrder.LabelFor(Field);
        Value.CustomMinimumSize = new Vector2(0, Lines * LineHeight);
        Value.MaxLinesVisible = Lines;
    }

    /// <param name="weakness">The ink of a weakness, or clear for the colour of its damage.</param>
    public void Ink(Color label, Color value, Color weakness)
    {
        Title.AddThemeColorOverride("font_color", label);
        (KnownInk, _weakness) = (value, weakness);
    }

    public void Fill(StudyFact? fact)
    {
        Known = fact != null;
        Value.Text = fact?.Value ?? "";
        Value.VisibleRatio = 1f;
        Value.AddThemeColorOverride("font_color", Own(fact) ?? KnownInk);
        Title.SelfModulate = new Color(1, 1, 1, Known ? 1f : 0.7f);
        _flash = 0;
        QueueRedraw();
    }

    /// <summary>Write a value just learned.</summary>
    /// <param name="written">Share of its letters shown.</param>
    /// <param name="flash">Strength of the light over the slot.</param>
    public void Write(StudyFact fact, Color ink, float written, float flash)
    {
        if (!Known)
        {
            Fill(fact);
            Value.AddThemeColorOverride("font_color", Own(fact) ?? ink);
        }
        Value.VisibleRatio = written;
        (_flash, _flashInk) = (flash, ink);
        QueueRedraw();
    }

    private Color? Own(StudyFact? fact) => fact?.Colour is { } colour ? _weakness.A > 0 ? _weakness : colour : null;

    public override void _Draw()
    {
        if (_flash > 0) DrawRect(new Rect2(Vector2.Zero, Size).Grow(FlashGrow), _flashInk with { A = _flash });
        if (Known) return;
        float y = Value.Position.Y + LineHeight * 0.5f;
        for (int i = 0; i < Dashes; i++) DrawRect(new Rect2(i * DashStep, y, Dash), BlankInk);
    }
}
