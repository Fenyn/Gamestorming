using System.Collections.Generic;
using System.Linq;
using Ungilded.Story;
using Ungilded.Tutorial;
using Ungilded.UI;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Resolves a <see cref="TutorialFocus"/> to screen quads in HUD coordinates: a HUD part to its
/// padded rect, a tile set to one quad per block of tiles projected at surface height. A unit gets
/// no quad: its rect from its feet to its HP bar goes to the rects the box keeps clear of, and a
/// mark over it tells the tip where to draw its arrow. A part that is not drawn now adds nothing.
/// Also keeps a focused tip's transient targets up: the pinned hero card, the pinned creature card,
/// the held roll banner and the held attack preview.
/// </summary>
public partial class TutorialFocusResolver : Node
{
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public DiceRollPanel Dice { get; set; } = null!;
    [Export] public TurnOrderBar TurnBar { get; set; } = null!;
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;

    /// <summary>The Journal button in the log heading. An export, not a %-name: the button is added
    /// inside the instanced log scene, and a unique name there is not found in an exported build.</summary>
    [Export] public HeroFaceStrip HeroFaces { get; set; } = null!;

    [Export] public UnitCardProjector Cards { get; set; } = null!;
    [Export] public BoardCardPresenter BoardCards { get; set; } = null!;
    [Export] public TargetingPresenter Targeting { get; set; } = null!;
    [Export] public HudGeometry Geometry { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public OrbitCameraRig CameraRig { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>Pixels a focused HUD part's cutout reaches past its rect.</summary>
    [Export] public float FocusPadding { get; set; } = 8f;

    /// <summary>Pixels a focused part of a unit card reaches past its rect. Card rows sit close
    /// together, so this stays small enough to leave the next row's text uncovered.</summary>
    [Export] public float FocusCardPadding { get; set; } = 2f;

    /// <summary>A focused unit the command menu covers more of than this share adds no rect until
    /// the menu closes.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float FocusUnitMinShownShare { get; set; } = 0.5f;

    /// <summary>The most quads one focus resolves to; a tile set that needs more becomes one block.
    /// Matches MAX_QUADS in the spotlight shader.</summary>
    [Export] public int MaxFocusQuads { get; set; } = 16;

    private readonly List<Vector2[]> _contextQuads = new();
    private readonly List<Rect2> _markRects = new();
    private readonly List<Rect2> _contextRects = new();

    /// <summary>Keep the focus's transient targets up while its tip shows (true), or let them go.</summary>
    public void HoldFocus(TutorialFocus focus, bool hold)
    {
        if (focus.PinnedHero is { } hero) Selection.PinnedHero = hold ? hero : null;
        if (focus.PinnedCreature is { } creature) Selection.PinnedCreature = hold ? creature : null;
        if (focus.HoldsRollBanner) Dice.Hold(hold);
        if (focus.PreviewTarget is { } previewed) Targeting.HoldPreview(hold ? previewed : null);
        if (Encounter.Session != null) Cards.Refresh();
    }

    /// <summary>Drop every pin, for a teardown.</summary>
    public void ReleaseHolds()
    {
        Selection.PinnedHero = null;
        Selection.PinnedCreature = null;
        Dice.Hold(false);
        Targeting.ReleaseHeldPreview();
    }

    /// <summary>Fill <paramref name="quads"/> with the focus's screen quads, four corners each,
    /// clockwise on screen, and <paramref name="clear"/> with what a tip box must not cover (the
    /// cards the focused parts sit on, the named units and the context targets) and with a mark
    /// over each named unit, where the tip draws its arrow. A focus of units alone fills only
    /// <paramref name="clear"/>. When no target that is not context shows, both stay empty.</summary>
    public void ResolveFocus(TutorialFocus focus, List<Vector2[]> quads, TipClearance clear)
    {
        quads.Clear();
        clear.Reset();
        if (Encounter.Session is not { } session) return;
        // The tip's first layout runs before its Shown hook pins the cards; pin them here so a knowledge
        // row or a hero card part resolves from the first frame. On an enemy turn the hero card is
        // hidden until it is pinned, and a rule tip can be dismissed after one frame.
        bool repin = false;
        if (focus.PinnedCreature is { } pinned && Selection.PinnedCreature != pinned)
        {
            Selection.PinnedCreature = pinned;
            repin = true;
        }
        if (focus.PinnedHero is { } hero && Selection.PinnedHero != hero)
        {
            Selection.PinnedHero = hero;
            repin = true;
        }
        if (repin) Cards.Refresh();
        _markRects.Clear();
        _contextRects.Clear();
        foreach (var target in focus.Targets)
        {
            if (target.Part == FocusPart.Units)
            {
                foreach (var unit in target.Units ?? System.Array.Empty<ICharacter>())
                {
                    AddUnit(target.Context ? _contextRects : _markRects, unit);
                    if (!target.Context) AddMark(clear.Marks, unit);
                }
                continue;
            }
            if (!target.Context)
            {
                ResolveTarget(session, target, quads, clear);
                continue;
            }
            _contextQuads.Clear();
            ResolveTarget(session, target, _contextQuads, clear);
            foreach (var quad in _contextQuads) _contextRects.Add(HudGeometry.QuadBounds(quad));
        }
        if (quads.Count == 0 && _markRects.Count == 0 && clear.Marks.Count == 0)
        {
            clear.Reset();
            return;
        }
        clear.AddRange(_markRects);
        clear.AddRange(_contextRects);
        if (quads.Count > MaxFocusQuads) quads.RemoveRange(MaxFocusQuads, quads.Count - MaxFocusQuads);
    }

    private void ResolveTarget(CombatSession session, FocusTarget target, List<Vector2[]> quads, List<Rect2> clear)
    {
        switch (target.Part)
        {
            case FocusPart.ActionPips:
                if (!AddTrackPart(session, target.Unit, quads, clear, ActionBar.Track.SlotsPart))
                    AddCardPart(quads, clear, CardFor(target.Unit), c => c.ActionPipsPart);
                break;
            case FocusPart.Reaction:
                if (!AddTrackPart(session, target.Unit, quads, clear, ActionBar.Track.ReactionPart))
                    AddCardPart(quads, clear, CardFor(target.Unit), c => c.ReactionPart);
                break;
            case FocusPart.HpBar:
                if (CardFor(target.Unit) is { } heroCard)
                {
                    AddParts(quads, heroCard.HpParts(), FocusCardPadding);
                    clear.Add(heroCard.GetGlobalRect());
                }
                break;
            case FocusPart.Command:
                // The box keeps off the whole menu, so the disabled entries stay readable, and off
                // the hero the menu belongs to.
                if (!AddParts(quads, ActionBar.CommandParts(target.Label))) break;
                clear.Add(ActionBar.MenuRect);
                if (session.CurrentActor is { } actor) AddUnit(clear, actor);
                break;
            case FocusPart.KnowledgeRow:
                if (KnowledgePart(target.Unit, target.Field) is { } row)
                {
                    AddPart(quads, row, FocusCardPadding);
                    clear.Add(Cards.TargetCard.GetGlobalRect());
                }
                break;
            case FocusPart.RollBanner: AddPart(quads, Dice.IsVisibleInTree() ? Dice : null); break;
            case FocusPart.Timeline:
                if (TurnBar.IsVisibleInTree()) AddRect(quads, TurnBar.ContentRect, FocusPadding);
                break;
            case FocusPart.Condition:
                if (target.Unit == null || TurnBar.MarksFor(target.Unit.UniqueId) is not { } marks) break;
                AddPart(quads, marks);
                // The timeline row and the hero card both list the condition; the box covers neither.
                clear.Add(TurnBar.ContentRect);
                if (CardFor(target.Unit) is { } conditionCard) clear.Add(conditionCard.GetGlobalRect());
                break;
            case FocusPart.JournalButton: AddPart(quads, HeroFaces.Journal.IsVisibleInTree() ? HeroFaces.Journal : null); break;
            case FocusPart.MoveBand:
                AddTiles(quads, Targeting.LastBands.Keys.Concat(session.Tutorial?.MoveTiles ?? TutorialBridge.NoTiles).Distinct().ToArray());
                break;
            case FocusPart.GuideTiles: AddTiles(quads, (session.Tutorial?.MoveTiles ?? TutorialBridge.NoTiles).ToArray()); break;
            case FocusPart.Tiles: AddTiles(quads, target.Tiles ?? TutorialBridge.NoTiles); break;
            case FocusPart.AttackPreview:
                foreach (var preview in BoardCards.ForecastParts()) AddPart(quads, preview);
                break;
        }
    }

    /// <summary>The hero card when it shows <paramref name="hero"/> (or anyone, for null).</summary>
    private UnitInspectPanel? CardFor(ICharacter? hero)
        => HeroCard.Visible && (hero == null || HeroCard.NameText == hero.Name) ? HeroCard : null;

    private Control? KnowledgePart(ICharacter? creature, CreatureKnowledgeField field)
    {
        if (creature == null || Cards.TargetCardUnit != creature) return null;
        return field == CreatureKnowledgeField.Name
            ? Cards.TargetCard.NamePart
            : Cards.TargetCard.KnowledgePart(UnitInspectFactory.CardLabel(field));
    }

    /// <summary>A part of the action row, when the row on screen is <paramref name="hero"/>'s.</summary>
    private bool AddTrackPart(CombatSession session, ICharacter? hero, List<Vector2[]> quads, List<Rect2> clear, Control part)
    {
        if (!part.IsVisibleInTree() || hero != null && hero != session.CurrentActor) return false;
        AddPart(quads, part, FocusCardPadding);
        clear.Add(ActionBar.TrackPanel.GetGlobalRect());
        return true;
    }

    private void AddCardPart(List<Vector2[]> quads, List<Rect2> clear, UnitInspectPanel? card,
        System.Func<UnitInspectPanel, Control?> part)
    {
        if (card == null || part(card) is not { } control) return;
        AddPart(quads, control, FocusCardPadding);
        clear.Add(card.GetGlobalRect());
    }

    /// <summary>True when any part was drawn.</summary>
    private bool AddParts(List<Vector2[]> quads, IEnumerable<Control> parts, float? padding = null)
    {
        float pad = padding ?? FocusPadding;
        Rect2? union = null;
        bool any = false;
        foreach (var part in parts)
        {
            any = true;
            // A sub-menu or quick-slot row is a separate panel; the entry and its own label merge.
            var rect = part.GetGlobalRect();
            if (part is ChipFlyout) AddRect(quads, rect, pad);
            else union = union is { } u ? u.Merge(rect) : rect;
        }
        if (union is { } merged) AddRect(quads, merged, pad);
        return any;
    }

    private void AddPart(List<Vector2[]> quads, Control? part, float? padding = null)
    {
        if (part != null) AddRect(quads, part.GetGlobalRect(), padding ?? FocusPadding);
    }

    private static void AddRect(List<Vector2[]> quads, Rect2 rect, float padding)
    {
        var r = rect.Grow(padding);
        quads.Add(new[] { r.Position, new Vector2(r.End.X, r.Position.Y), r.End, new Vector2(r.Position.X, r.End.Y) });
    }

    private void AddTiles(List<Vector2[]> quads, IReadOnlyCollection<PF2eVec> allTiles)
    {
        // Only tiles that show: on screen and not under a HUD panel, which draws over the board.
        var tiles = Geometry.TilesInView(allTiles);
        if (tiles.Count == 0) return;
        var heights = Board.Heights;
        var blocks = TileRegions.Blocks(tiles, heights.CenterY);
        if (quads.Count + blocks.Count > MaxFocusQuads) blocks = new() { TileRegions.Bounds(tiles, heights.CenterY) };
        var camera = CameraRig.Camera;
        foreach (var block in blocks)
        {
            var corners = new[]
            {
                new Vector3(block.X0, block.Height, block.Y0),
                new Vector3(block.X1 + 1, block.Height, block.Y0),
                new Vector3(block.X1 + 1, block.Height, block.Y1 + 1),
                new Vector3(block.X0, block.Height, block.Y1 + 1),
            };
            if (corners.Any(camera.IsPositionBehind)) continue;
            quads.Add(HudGeometry.Clockwise(corners.Select(camera.UnprojectPosition).ToArray()));
        }
    }

    /// <summary>The unit's rect from its feet to its HP bar, one footprint wide. Only the part
    /// outside the open command menu counts, since the menu draws over the board.</summary>
    private void AddUnit(List<Rect2> rects, ICharacter unit)
    {
        if (Geometry.UnitScreenRect(unit) is not { } rect) return;
        var menu = ActionBar.MenuRect;
        if (menu.HasArea())
        {
            if (HudGeometry.OutsideOf(rect, menu) is not { } visible
                || visible.Area < rect.Area * FocusUnitMinShownShare) return;
            rect = visible;
        }
        rects.Add(rect);
    }

    /// <summary>The point the tip's arrow over <paramref name="unit"/> points down at, when its token shows.</summary>
    private void AddMark(List<Vector2> marks, ICharacter unit)
    {
        if (Board.Units.TryGetValue(unit.UniqueId, out var visual) && visual.IsVisibleInTree()
            && visual.TipArrowPoint(CameraRig.Camera) is { } point)
            marks.Add(point);
    }
}
