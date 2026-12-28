using Godot;
using PF2e.Core;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>The one card: its place beside the target, the arrow from the actor, its own arrow, and their motion.</summary>
public partial class BoardCardPresenter
{
    private BoardCardRows _rows = null!;
    private ICharacter? _cardFor;
    private Forecast? _drawn;
    private bool _aiming;
    private CardSpot _spot;
    private Vector2 _anchor;
    private bool _pinned;

    /// <summary>Seconds since the line began, since the card last moved by choice, and since a card last showed.</summary>
    private float _age, _sinceMove, _unseen = float.MaxValue;
    private Vector2 _slideFrom;
    private float _slide = 1;

    private void LayoutCard(float delta)
    {
        _unseen += delta;
        _age += delta;
        _sinceMove += delta;
        if (Cards.TargetCardUnit is not { } target || !_space.Units.TryGetValue(target.UniqueId, out var body))
        {
            _cardFor = null;
            _drawn = null;
            _aiming = false;
            Card.Modulate = Colors.Transparent;
            return;
        }
        var forecast = Forecasts.Shown is { } shown && shown.TargetId == target.UniqueId ? shown : null;
        var actor = forecast != null ? Encounter.Controller?.ActingCreature ?? Encounter.Session!.CurrentActor : Cards.ActorCardUnit;
        Rect2? from = actor != null && actor != target && _space.Units.TryGetValue(actor.UniqueId, out var rect) ? rect : null;
        var line = from is { } start ? BoardSpots.Line(start, body, LeastLine) : null;
        var seat = _space.Seat(target.UniqueId);
        if (line is { } way) line = (way.From, BoardSpots.Edge(seat, way.From));

        bool fresh = !ReferenceEquals(_cardFor, target), aims = from != null;
        if (fresh || aims && !_aiming)
        {
            // A swap from another target, or an aim at a creature whose card already stands, skips the opening.
            bool swap = _unseen <= SwapGraceSeconds;
            _age = swap && _aiming ? LineSeconds + OpenSeconds : aims ? 0 : LineSeconds;
            if (fresh && !swap || Selection.PinnedCreature != null) _slide = 1;
        }
        bool pinned = Selection.PinnedCreature != null;
        bool changed = fresh || !ReferenceEquals(forecast, _drawn) || aims != _aiming || pinned != _pinned;
        if (fresh || _anchor.DistanceTo(body.GetCenter()) > Slack) _anchor = body.GetCenter();
        if (changed)
        {
            _rows.SetSide(target.TeamId == 1 ? UiColors.Ally : UiColors.Enemy);
            // The card keeps its place when the aim ends in the action, so its HP can be watched.
            if (fresh || forecast != null || aims) Place(target, body, from, forecast, keep: !fresh);
            else _rows.Render(null, pinned);
        }
        (_cardFor, _drawn, _aiming, _pinned) = (target, forecast, aims, pinned);

        _rows.FitWidth();
        Card.ResetSize();
        var size = Card.GetCombinedMinimumSize();
        if (!changed && _sinceMove >= RepickSeconds && Covered(target, size, body, from))
            Place(target, body, from, forecast, keep: true);
        size = Card.GetCombinedMinimumSize();
        var card = _spot.Rect(_anchor, size);
        _slide = Mathf.Min(1, _slide + delta / SwapSeconds);
        if (_slide < 1) card.Position = _slideFrom.Lerp(card.Position, _slide).Round();
        float opened = Selection.PinnedCreature != null ? 1 : Mathf.Clamp((_age - (line != null ? LineSeconds : 0)) / OpenSeconds, 0, 1);
        if (!fresh && _unseen <= SwapGraceSeconds && _slide >= 1) opened = Mathf.Max(opened, Card.Modulate.A);
        Card.Size = size;
        Card.GlobalPosition = card.Position;
        Card.Modulate = new Color(1, 1, 1, opened);
        if (opened > 0) _unseen = 0;

        var side = target.TeamId == 1 ? UiColors.Ally : UiColors.Enemy;
        if (line is { } drawn) Lines.Arrow(drawn.From, drawn.From.Lerp(drawn.To, Mathf.Clamp(_age / LineSeconds, 0, 1)), Lines.ActorColor);
        if (opened < 1) return;
        var (edge, tip) = BoardSpots.Tie(card, seat, line?.To);
        Lines.Arrow(edge, tip, side);
    }

    /// <param name="keep">The card stays where it is while that place is still about as good.</param>
    private void Place(ICharacter target, Rect2 body, Rect2? from, Forecast? forecast, bool keep)
    {
        var old = Card.GlobalPosition;
        _sinceMove = 0;
        _rows.Render(forecast, Selection.PinnedCreature != null);
        Card.ResetSize();
        var size = Card.GetCombinedMinimumSize();
        var next = BoardSpots.Card(_space, size, body, target.UniqueId, from);
        if (keep && BoardSpots.Cost(_space, _spot.Rect(_anchor, size), body, target.UniqueId, from) <= next.Cost + KeepMargin) return;
        _spot = next;
        if (_unseen > SwapGraceSeconds) return;
        _slideFrom = old;
        _slide = 0;
    }

    /// <summary>How much better a new place must be before a standing card moves.</summary>
    private const float KeepMargin = 1500;

    private bool Covered(ICharacter target, Vector2 size, Rect2 body, Rect2? from)
    {
        var rect = _spot.Rect(_anchor, size);
        if (_space.Blocked(rect)) return true;
        if (Selection.PinnedCreature != null) return false;
        return rect.Intersects(body) || _space.Covered(rect, target.UniqueId) > 0 || from is { } a && rect.Intersects(a);
    }
}
