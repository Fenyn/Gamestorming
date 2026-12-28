using System.Collections.Generic;
using Godot;
using PF2e.Core;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// Shows the aimed action's <see cref="Forecast"/>: the card in the decision slot, the HP change as a ghost on
/// the target card's HP bar and on the target token's world HP bar, and the places the card's popups may use.
/// The row hover stays left of the target card; the held details column goes on the side of the screen clear
/// of the acting hero, the target and the timeline.
/// </summary>
public partial class ForecastPresenter : Node
{
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;
    [Export] public UnitInspectPanel TargetCard { get; set; } = null!;
    [Export] public TurnOrderBar TurnBar { get; set; } = null!;
    [Export] public UnitCardProjector Cards { get; set; } = null!;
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

    private Forecast? _shown;
    private WorldHpBar? _plate;

    public Forecast? Shown => _shown;

    /// <summary>The world HP bar showing the ghost, or null.</summary>
    public WorldHpBar? GhostPlate => _plate;

    private ForecastCard Card => ActionBar.Decision.Forecast;

    public void Show(Forecast? forecast)
    {
        _shown = forecast;
        ActionBar.ShowAttackPreview(forecast);
        UpdateGhosts();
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
        var plate = hp != null && Board.Units.TryGetValue(hp.TargetId, out var unit) ? unit.HpPlate : null;
        if (!ReferenceEquals(plate, _plate)) _plate?.ClearGhost();
        _plate = plate;
        if (hp == null)
        {
            TargetCard.ClearHpChange();
            HeroCard.ClearHpChange();
            return;
        }
        float Share(int value) => (float)value / hp.MaxHp;
        int sign = hp.Healing ? 1 : -1;
        _plate?.ShowGhost(Share(hp.Hp), Share(hp.Hp + sign * hp.Min), Share(hp.Hp + sign * hp.Max), hp.Healing);
        if (Cards.TargetCardUnit is { } shown && shown.UniqueId == hp.TargetId)
            TargetCard.ShowHpChange(hp.Hp, hp.MaxHp, hp.Min, hp.Max, hp.Healing);
        else TargetCard.ClearHpChange();
        // A heal on the acting hero shows on the hero card, which the target card does not cover.
        if (Encounter.Session?.CurrentActor is { } actor && actor.UniqueId == hp.TargetId)
            HeroCard.ShowHpChange(hp.Hp, hp.MaxHp, hp.Min, hp.Max, hp.Healing);
        else HeroCard.ClearHpChange();
    }

    private void PlacePopups()
    {
        var screen = GetViewport().GetVisibleRect().Size;
        Card.PopupBounds = (MinGap, TargetCard.IsVisibleInTree() ? TargetCard.GetGlobalRect().Position.X - MinGap : screen.X - MinGap);
        if (!Card.DetailsPanel.Visible) return;
        var spot = DetailsSpot(screen, Card.DetailsPanel.Size, strict: true);
        // A column too tall for every gap goes into two columns, which lay out on the next frame.
        if (spot == null && Card.DetailsColumns == 1) Card.DetailsColumns = 2;
        else Card.DetailsArea = spot ?? DetailsSpot(screen, Card.DetailsPanel.Size, strict: false);
    }

    /// <summary>
    /// A place for the details panel clear of the acting hero, the target, the timeline, the action row and the forecast card,
    /// tried at every <see cref="DetailsStep"/> pixels across the screen from the side away from the target,
    /// each sitting on the HUD panel under it. Strict also keeps it off the other HUD panels (the hero card,
    /// the target card, the action menu). Null when nothing fits.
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
        hard.Add(Card.CardPanel.GetGlobalRect());
        Geometry.HudPanels(soft);
        var under = new List<Rect2>();
        if (strict) under.AddRange(soft);
        if (ActionBar.AimRect is var actions && actions.HasArea())
        {
            hard.Add(actions);
            under.Add(actions);
        }

        float left = (TurnBar.IsVisibleInTree() ? TurnBar.ContentRect.End.X : 0) + MinGap;
        float right = screen.X - MinGap - size.X;
        float floor = Card.CardPanel.GetGlobalRect().Position.Y - MinGap;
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
