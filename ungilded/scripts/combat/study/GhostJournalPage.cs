using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>The journal page of the creature under study: light around it, and paper once every fact is known. Each is laid out
/// in a viewport of its own, so that one shader can uncover, break, tear and tint the whole page.</summary>
public partial class GhostJournalPage : TextureRect
{
    [Export] public SubViewport GhostView { get; set; } = null!;
    [Export] public SubViewport PaperView { get; set; } = null!;
    [Export] public JournalPageLayout Ghost { get; set; } = null!;
    [Export] public JournalPageLayout Paper { get; set; } = null!;
    /// <summary>Shows the page over the HUD on its way to the journal button.</summary>
    [Export] public TextureRect Flyer { get; set; } = null!;
    /// <summary>The least height of the window, and the room it leaves around a larger creature.</summary>
    [Export] public float WindowLeastTall { get; set; } = 200f;
    [Export] public Vector2 WindowRoom { get; set; } = new(36f, 24f);
    /// <summary>The largest share of the screen the page takes.</summary>
    [Export] public Vector2 MostOfScreen { get; set; } = new(0.62f, 0.7f);
    /// <summary>Screen pixels around the page that a torn half can reach.</summary>
    [Export] public float Margin { get; set; } = 48f;
    [Export] public float FitStep { get; set; } = 6f;

    /// <summary>A height above or below every screen.</summary>
    public const float Far = 1e6f;

    /// <summary>The page's rect on screen.</summary>
    public Rect2 Place { get; private set; }
    public bool Full => Ghost.Full;

    public override void _Ready()
    {
        Texture = GhostView.GetTexture();
        SetLook("paper", PaperView.GetTexture());
        Visible = false;
    }

    public void Open(StudySubject subject)
    {
        Ghost.Open(subject);
        Paper.Open(subject);
        GhostView.RenderTargetUpdateMode = SubViewport.UpdateMode.Always;
        Look(-Far, Far, 0f, 0f, 0f, 1f);
        Visible = true;
    }

    public void Close()
    {
        Visible = false;
        if (IsInstanceValid(Flyer)) Flyer.Visible = false;
        GhostView.RenderTargetUpdateMode = PaperView.RenderTargetUpdateMode = SubViewport.UpdateMode.Disabled;
    }

    /// <summary>Lay out the paper page, so it is ready when the light uncovers it.</summary>
    public void PreparePaper() => PaperView.RenderTargetUpdateMode = SubViewport.UpdateMode.Always;

    /// <summary>Put the page around a body where it covers the least of the HUD, moving only as far as the window has room.</summary>
    /// <returns>True when all of it is on screen and clear of the HUD.</returns>
    public bool Fit(Rect2 body, IReadOnlyList<Rect2> taken, Rect2 screen)
    {
        var (frame, side) = Ghost.Measure();
        var wanted = (body.Size + WindowRoom * 2f).Max(new Vector2(Ghost.WindowLeast, WindowLeastTall));
        var size = new Vector2(frame.X + wanted.X, frame.Y + Mathf.Max(0f, wanted.Y - side)).Min(screen.Size * MostOfScreen)
            .Max(frame + new Vector2(Ghost.WindowLeast, 0f)).Round();
        Ghost.Arrange(size);
        Paper.Arrange(size);
        var window = Ghost.WindowIn(size, frame, side);
        var slack = ((window.Size - body.Size) * 0.5f).Max(Vector2.Zero);
        var centred = body.GetCenter() - window.GetCenter();
        float least = float.MaxValue;
        float step = Mathf.Max(1f, FitStep);
        for (float y = -slack.Y; y <= slack.Y + 0.5f; y += step)
            for (float x = -slack.X; x <= slack.X + 0.5f; x += step)
            {
                var place = new Rect2(centred + new Vector2(x, y), size);
                float hidden = place.Area - place.Intersection(screen).Area + taken.Sum(rect => rect.Intersection(place).Area);
                float cost = hidden * 100f + new Vector2(x, y).Length();
                if (cost < least) (least, Place) = (cost, place);
            }
        Settle(Place.Position);
        return least < 100f;
    }

    /// <summary>Move the page without a new fit.</summary>
    public void Settle(Vector2 at)
    {
        Place = new Rect2(at.Round(), Place.Size);
        Position = Place.Position - Vector2.One * Margin;
        Size = Place.Size + Vector2.One * Margin * 2f;
        // One drawn pixel to one pixel of the window, so the letters stay sharp at every size.
        float scale = Mathf.Max(0.1f, GetViewport().GetStretchTransform().Scale.X);
        var pixels = new Vector2I(Mathf.CeilToInt(Place.Size.X * scale), Mathf.CeilToInt(Place.Size.Y * scale));
        var logical = (Vector2I)Place.Size;
        foreach (var view in new[] { GhostView, PaperView })
        {
            if (view.Size != pixels) view.Size = pixels;
            if (view.Size2DOverride != logical) view.Size2DOverride = logical;
        }
        SetLook("page_size", Place.Size);
        SetLook("margin", Margin);
    }

    /// <summary>Move the picture alone, for the bump of the seal.</summary>
    public void Nudge(float down) => Position = Place.Position - Vector2.One * Margin + Vector2.Down * down;

    /// <param name="sweep">Screen height from which down the page shows.</param>
    /// <param name="paper">Screen height from which down it is paper.</param>
    /// <param name="broken">Share of its blocks that are gone.</param>
    /// <param name="torn">Screen pixels each half has moved away.</param>
    /// <param name="red">How far everything has turned red.</param>
    public void Look(float sweep, float paper, float broken, float torn, float red, float strength)
    {
        SetLook("sweep", sweep - Place.Position.Y);
        SetLook("paper_row", paper - Place.Position.Y);
        SetLook("broken", broken);
        SetLook("torn", torn);
        SetLook("red", red);
        SetLook("strength", strength);
    }

    /// <summary>The page over the HUD, shrinking into a place as <paramref name="share"/> goes from 0 to 1.</summary>
    public void Fly(Vector2 to, float share, float least)
    {
        Visible = false;
        Flyer.Visible = share < 1f;
        Flyer.Texture = Texture;
        Flyer.Material = Material;
        Flyer.Size = Size;
        Flyer.PivotOffset = Size * 0.5f;
        Flyer.Scale = Vector2.One * Mathf.Lerp(1f, least, share);
        Flyer.Position = Place.GetCenter().Lerp(to, share) - Size * 0.5f;
    }

    public GhostPageFact? Slot(CreatureKnowledgeField field) => Ghost.Slot(field);

    /// <summary>A slot's rect on screen.</summary>
    public Rect2 SlotPlace(GhostPageFact slot) => new(Place.Position + slot.GetGlobalRect().Position, slot.Size);

    public void Write(StudyFact fact, Color ink, float written, float flash)
    {
        Ghost.Write(fact, ink, written, flash);
        Paper.Write(fact, null, 1f, 0f);
    }

    /// <summary>Points along the page's edge, on screen.</summary>
    public IEnumerable<Vector2> EdgePoints(float step)
    {
        for (float x = Place.Position.X; x < Place.End.X; x += step)
        {
            yield return new(x, Place.Position.Y);
            yield return new(x, Place.End.Y);
        }
        for (float y = Place.Position.Y; y < Place.End.Y; y += step)
        {
            yield return new(Place.Position.X, y);
            yield return new(Place.End.X, y);
        }
    }

    private void SetLook(StringName parameter, Variant value) => ((ShaderMaterial)Material).SetShaderParameter(parameter, value);
}
