using System.Collections.Generic;
using Godot;
using PF2e.Core;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// Holds the aimed action's <see cref="Forecast"/>, which <see cref="BoardCardPresenter"/> draws on the board: it names
/// the target for the card, shows the HP change as a ghost on the card's HP bar and on each target's world HP bar,
/// and places the held details column on the side of the screen clear of the acting hero, the target, its card
/// and the timeline.
/// </summary>
public partial class ForecastPresenter : Node
{
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;
    [Export] public UnitInspectPanel TargetCard { get; set; } = null!;
    [Export] public TurnOrderBar TurnBar { get; set; } = null!;
    [Export] public UnitCardProjector Cards { get; set; } = null!;
    [Export] public BoardCardPresenter BoardCards { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public HudGeometry Geometry { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>Least gap between a popup and the panels and tokens it keeps clear of.</summary>
    [Export] public float MinGap { get; set; } = 12f;

    /// <summary>Top of the details panel's area: under the instruction pill and the log heading.</summary>
    [Export] public float DetailsTopMargin { get; set; } = 190f;

    /// <summary>The details search from the left unless the target stands left of this share of the screen width.</summary>
    [Export] public float DetailsLeftBias { get; set; } = 0.4f;

    /// <summary>Pixels between the x positions the details panel tries.</summary>
    [Export] public float DetailsStep { get; set; } = 16f;

    /// <summary>Bottom of the details panel's area, from the bottom of the screen: over the key hints.</summary>
    [Export] public float DetailsBottomMargin { get; set; } = 178f;

    private Forecast? _shown;
    private readonly List<WorldHpBar> _plates = new();

    public Forecast? Shown => _shown;

    /// <summary>The world HP bar of the named target while it shows the ghost, or null.</summary>
    public WorldHpBar? GhostPlate { get; private set; }

    /// <summary>The forecast at several creatures the player confirmed, while the action plays out.</summary>
    public Forecast? ResolvingGroup { get; private set; }

    private ForecastCard Card => ActionBar.Decision.Forecast;

    public void Show(Forecast? forecast)
    {
        // A preview that clears as the controller goes busy was confirmed, not cancelled.
        bool confirmed = forecast == null && _shown != null
            && Encounter.Controller is { Busy: true, Mode: PlayerTurnMode.Idle };
        var last = _shown;
        _shown = forecast;
        if (forecast != null || confirmed)
        {
            ResolvingGroup = confirmed && last!.Targets.Count > 1 ? last : null;
            Selection.ResolvingTargetId = confirmed && ResolvingGroup == null ? last!.TargetId : null;
        }
        bool group = forecast?.Targets.Count > 1;
        Selection.GroupAim = group || ResolvingGroup != null;
        Selection.PreviewTargetId = group ? null : forecast?.TargetId;
        Card.TargetFacts = forecast != null && !group && Board.Units.TryGetValue(forecast.TargetId, out var aimed)
            ? UnitInspectFactory.KnowledgeRows(aimed.Character, Encounter.Session?.Knowledge) : System.Array.Empty<Knowledge.JournalFact>();
        ActionBar.ShowAttackPreview(forecast);
        if (!ReferenceEquals(last, forecast)) Encounter.Session?.Run(Cards.RefreshBand);
        UpdateGhosts();
    }

    /// <summary>The confirmed action is over: its target gives the card back to the pointer.</summary>
    public void EndResolve()
    {
        ResolvingGroup = null;
        Selection.ResolvingTargetId = null;
        Selection.GroupAim = _shown?.Targets.Count > 1;
        Encounter.Session?.Run(Cards.RefreshBand);
    }

    public override void _Process(double delta)
    {
        if (_shown == null) return;
        UpdateGhosts();
        PlacePopups();
    }

    private void UpdateGhosts()
    {
        var hp = _shown?.Hp;
        GhostPlate = GhostOnPlate(hp);
        var ghosted = new List<WorldHpBar>();
        if (GhostPlate != null) ghosted.Add(GhostPlate);
        if (_shown != null)
            foreach (var each in _shown.Targets)
                if (each.TargetId != _shown.TargetId && GhostOnPlate(each.Hp) is { } other) ghosted.Add(other);
        foreach (var plate in _plates)
            if (!ghosted.Contains(plate) && IsInstanceValid(plate)) plate.ClearGhost();
        _plates.Clear();
        _plates.AddRange(ghosted);
        if (hp == null)
        {
            TargetCard.ClearHpChange();
            HeroCard.ClearHpChange();
            return;
        }
        if (Cards.TargetCardUnit is { } shown && shown.UniqueId == hp.TargetId)
            TargetCard.ShowHpChange(hp.Hp, hp.MaxHp, hp.Min, hp.Max, hp.Healing);
        else TargetCard.ClearHpChange();
        // A heal on the acting hero shows on the hero card, which the target card does not cover.
        if (Encounter.Session?.CurrentActor is { } actor && actor.UniqueId == hp.TargetId)
            HeroCard.ShowHpChange(hp.Hp, hp.MaxHp, hp.Min, hp.Max, hp.Healing);
        else HeroCard.ClearHpChange();
    }

    /// <summary>Draw the change on its creature's world HP bar, and return the bar.</summary>
    private WorldHpBar? GhostOnPlate(HpChange? hp)
    {
        if (hp == null || !Board.Units.TryGetValue(hp.TargetId, out var unit)) return null;
        float Share(int value) => (float)value / hp.MaxHp;
        int sign = hp.Healing ? 1 : -1;
        unit.HpPlate.ShowGhost(Share(hp.Hp), Share(hp.Hp + sign * hp.Min), Share(hp.Hp + sign * hp.Max), hp.Healing);
        return unit.HpPlate;
    }

    private void PlacePopups()
    {
        var screen = GetViewport().GetVisibleRect().Size;
        Card.PopupBounds = (MinGap, screen.X - ActionBar.RightMargin);
        if (!Card.DetailsPanel.Visible) return;
        var spot = DetailsSpot(screen, Card.DetailsPanel.Size, strict: true);
        // A column too tall for every gap goes into two columns, which lay out on the next frame.
        if (spot == null && Card.DetailsColumns == 1) Card.DetailsColumns = 2;
        else Card.DetailsArea = spot ?? DetailsSpot(screen, Card.DetailsPanel.Size, strict: false);
    }

    /// <summary>
    /// A place for the details panel clear of the acting hero, the target, the timeline and the action row,
    /// tried at every <see cref="DetailsStep"/> pixels across the screen from the side away from the target,
    /// each sitting on the HUD panel under it. Strict also keeps it off the other HUD panels (the hero card,
    /// the action menu) and the cards on the board. Null when nothing fits.
    /// </summary>
    private Rect2? DetailsSpot(Vector2 screen, Vector2 size, bool strict)
    {
        var hard = new List<Rect2>();
        var soft = new List<Rect2>();
        var actor = Encounter.Session?.CurrentActor;
        ICharacter? target = _shown != null && Board.Units.TryGetValue(_shown.TargetId, out var unit) ? unit.Character : null;
        if (actor != null && Geometry.UnitScreenRect(actor) is { } a) hard.Add(a);
        Rect2? targetRect = target != null ? Geometry.UnitScreenRect(target) : null;
        if (targetRect is { } t) hard.Add(t);
        if (TurnBar.IsVisibleInTree()) hard.Add(TurnBar.ContentRect);
        Geometry.HudPanels(soft, boardCard: false);
        var under = new List<Rect2>();
        if (strict) under.AddRange(soft);
        // The panel keeps off the cards on the board but does not sit on them.
        if (TargetCard.IsVisibleInTree()) soft.Add(TargetCard.GetGlobalRect());
        soft.AddRange(BoardCards.ExtraRects());
        if (ActionBar.AimRect is var actions && actions.HasArea())
        {
            hard.Add(actions);
            under.Add(actions);
        }

        float left = (TurnBar.IsVisibleInTree() ? TurnBar.ContentRect.End.X : 0) + MinGap;
        float right = screen.X - MinGap - size.X;
        float floor = screen.Y - DetailsBottomMargin;
        bool fromLeft = (targetRect?.GetCenter().X ?? screen.X / 2) >= screen.X * DetailsLeftBias;
        int steps = Mathf.Max(0, Mathf.FloorToInt((right - left) / DetailsStep));
        for (int i = 0; i <= steps; i++)
        {
            float x = fromLeft ? left + i * DetailsStep : right - i * DetailsStep;
            float bottom = floor;
            foreach (var panel in under)
                if (panel.Position.X < x + size.X && panel.End.X > x && panel.Position.Y > DetailsTopMargin)
                    bottom = Mathf.Min(bottom, panel.Position.Y - MinGap);
            var spot = new Rect2(x, bottom - size.Y, size.X, size.Y);
            if (spot.Position.Y < DetailsTopMargin) continue;
            bool clear = true;
            foreach (var rect in hard) clear &= !spot.Intersects(rect);
            if (strict) foreach (var rect in soft) clear &= !spot.Intersects(rect);
            if (clear) return spot;
        }
        return null;
    }
}
