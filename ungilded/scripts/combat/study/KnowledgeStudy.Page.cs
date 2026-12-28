using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

public partial class KnowledgeStudy
{
    [ExportGroup("Page")]
    /// <summary>How far the page stays from the HUD, in screen pixels, and the sweep's line past the page, in pixels of a 270-line picture.</summary>
    [Export] public float HudGap { get; set; } = 12f;
    [Export] public float BandPast { get; set; } = 6f;
    /// <summary>Where on the body the first and the second thread start, as shares of its rect for a slot on the right.</summary>
    [Export] public Vector2[] Spots { get; set; } = { new(0.62f, 0.26f), new(0.6f, 0.58f) };
    [Export] public float FlashSeconds { get; set; } = 0.5f;
    [Export] public float FlashStrength { get; set; } = 0.4f;
    [Export] public float FlickerSeconds { get; set; } = 1.2f;
    [Export] public int SparkCount { get; set; } = 9;

    private sealed class Learned
    {
        public required StudyFact Fact;
        public required GhostPageFact Slot;
        public required Vector2 Share;
        public required float Start;
        public bool Lit;
    }

    private readonly List<Learned> _learned = new();
    private Vector2 _pageOff;
    private bool _pagePlaced, _sparksSent;

    private StudySprite Anchor => CreatureSprite.Shows ? CreatureSprite : HeroSprite;

    /// <summary>Everything the HUD shows now. The target card is away during a study.</summary>
    private List<Rect2> Panels()
    {
        var panels = new List<Rect2>();
        Geometry.HudPanels(panels, boardCard: false);
        foreach (var part in new Control[] { HeroFaces, Geometry.ActionBar.TrackPanel })
            if (part.IsVisibleInTree()) panels.Add(part.GetGlobalRect());
        return panels;
    }

    private bool FitPage()
    {
        var taken = Panels();
        for (int i = 0; i < taken.Count; i++) taken[i] = taken[i].Grow(HudGap);
        return Page.Fit(Anchor.Body, taken, Dark.GetViewportRect().Grow(-HudGap));
    }

    /// <summary>Fit the page once, as the camera rests. After that it keeps its place beside the unit's feet, so a pose does not move it.</summary>
    private void PlacePage(bool rests)
    {
        var unit = CreatureSprite.Shows ? _creature : _hero;
        if (unit == null || !Anchor.Shows) return;
        var feet = CameraRig.Camera.UnprojectPosition(unit.GlobalPosition);
        if (_pagePlaced) { Page.Settle(feet + _pageOff); return; }
        FitPage();
        _pageOff = Page.Place.Position - feet;
        _pagePlaced = rests;
    }

    private void PaintPage(Color edge, float broken, float sweep = -GhostJournalPage.Far, float paper = GhostJournalPage.Far, float torn = 0f, float red = 0f, float strength = 1f)
    {
        Page.Ghost.Sheet.Ink = edge;
        Page.Look(sweep, paper, broken, torn, red, Anchor.Shows ? Mathf.Clamp(strength, 0f, 1f) : 0f);
    }

    private void OpenFacts(IReadOnlyList<StudyFact> facts)
    {
        PlacePage(true);
        foreach (var fact in facts)
            if (Page.Slot(fact.Field) is { Known: false } slot)
            {
                bool right = Page.SlotPlace(slot).GetCenter().X > Anchor.Body.GetCenter().X;
                var share = Spots[_learned.Count % Spots.Length];
                _learned.Add(new Learned
                {
                    Fact = fact, Slot = slot, Share = right ? share : new Vector2(1f - share.X, share.Y),
                    Start = FactAfterSeconds + NextFactSeconds * _learned.Count,
                });
            }
    }

    private void PaintFacts()
    {
        PlacePage(true);
        foreach (var learned in _learned)
        {
            float since = OutcomeTime - learned.Start;
            if (since <= 0) continue;
            var body = Anchor.Body;
            var place = Page.SlotPlace(learned.Slot);
            var from = Anchor.Spot(learned.Share);
            bool below = place.Position.Y > body.End.Y;
            var to = below ? new Vector2(Mathf.Clamp(from.X, place.Position.X, place.End.X), place.Position.Y - HudGap * 0.5f)
                : new Vector2(place.GetCenter().X > body.GetCenter().X ? place.Position.X - HudGap : SlotEnd(learned.Slot, place), place.GetCenter().Y);
            var hue = learned.Fact.Colour ?? NewInk;
            float written = since - ThreadSeconds;
            if (written < WriteSeconds) Marks.Thread(from, to, Mathf.Clamp(since / ThreadSeconds, 0f, 1f), hue);
            if (written <= 0) continue;
            Page.Write(learned.Fact, NewInk, Mathf.Clamp(written / WriteSeconds, 0f, 1f),
                FlashStrength * Mathf.Clamp(1f - written / FlashSeconds, 0f, 1f));
            if (learned.Lit) continue;
            learned.Lit = true;
            Marks.Flick(to, hue, WriteSeconds);
            if (learned.Fact.Colour is { } burns) Marks.Flick(from, burns, FlickerSeconds);
        }

        PaintCompletion();
        if (_paperAt != null) return;
        if (_learned.Count == 0 || _sparksSent || OutcomeTime < _backAt) return;
        _sparksSent = true;
        if (!HeroFaces.Journal.IsVisibleInTree()) return;
        foreach (var learned in _learned)
            Sparks.Fly(Page.SlotPlace(learned.Slot), HeroFaces.Journal.GetGlobalRect().GetCenter(), SparkCount, BoardBackSeconds, learned.Fact.Colour ?? NewInk);
    }

    /// <summary>The right end of a left slot's words.</summary>
    private float SlotEnd(GhostPageFact slot, Rect2 place)
        => place.Position.X + Mathf.Min(place.Size.X, slot.Title.GetThemeFont("font").GetStringSize(slot.Title.Text, HorizontalAlignment.Left, -1,
            slot.Title.GetThemeFontSize("font_size")).X) + HudGap;

    private void ClearPage()
    {
        _learned.Clear();
        ClearCompletion();
        _pagePlaced = _sparksSent = false;
        if (IsInstanceValid(Page)) Page.Close();
    }
}
