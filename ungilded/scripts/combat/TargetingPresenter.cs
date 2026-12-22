using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Terrain;
using Ungilded.UI;
using Godot;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Shows what the player is aiming: the controller's highlights, move bands, routes, areas and
/// attack previews on the board and the menu, the destination preview, and the staged order that
/// a second click on the same tile confirms. Board clicks go through here to the controller.
/// </summary>
public partial class TargetingPresenter : Node
{
    [Export] public GridOverlay3D Overlay { get; set; } = null!;
    [Export] public MoveBandOverlay3D MoveBands { get; set; } = null!;
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public ControlPanel ControlPanel { get; set; } = null!;
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;
    [Export] public DestinationPreview Destination { get; set; } = null!;
    [Export] public OrbitCameraRig CameraRig { get; set; } = null!;
    [Export] public HudRoot Hud { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public TutorialBridge Tutorial { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;
    [Export] public ForecastPresenter Forecasts { get; set; } = null!;

    private IReadOnlyDictionary<PF2eVec, MoveOption> _lastBands = new Dictionary<PF2eVec, MoveOption>();
    private PF2eVec? _stagedTile;
    private PlayerTurnMode _stagedMode;
    private ICharacter? _previewHeldOn;
    private bool _hoverPreviewShown;

    /// <summary>The Idle bands last pushed by the controller (empty while hidden).</summary>
    public IReadOnlyDictionary<PF2eVec, MoveOption> LastBands => _lastBands;

    public bool HasStagedOrder => _stagedTile != null;

    /// <summary>Raised when an attack preview shows (true) or clears (false).</summary>
    public event Action<bool>? TargetPreviewed;

    /// <summary>Raised as the controller changes mode, after a staged order is dropped.</summary>
    public event Action? ModeChanging;

    /// <summary>Raised with the id of a party member clicked while no command aims.</summary>
    public event Action<int>? PartyMemberPicked;

    /// <summary>Wire a new encounter's controller to the board and the menu.</summary>
    public void Bind(PlayerTurnController controller)
    {
        controller.HighlightsChanged += (tiles, kind) => Overlay.SetHighlights(tiles, kind);
        controller.MoveBandsChanged += bands =>
        {
            _lastBands = bands;
            MoveBands.SetBands(bands);
            Overlay.SetPathBands(bands);
        };
        controller.HoverTileChanged += tile => MoveBands.SetHoverTile(MarkersHeld ? null : tile);
        controller.MoveHoverChanged += hover =>
        {
            ActionBar.SetMoveHint(hover);
            ActionBar.PreviewMove(hover?.Actions ?? 0);
        };
        controller.PathPreviewChanged += path => { Overlay.SetPathPreview(path); PreviewDestination(path); };
        controller.AreaPreviewChanged += tiles => Overlay.SetAreaPreview(tiles);
        controller.AimCornerChanged += corner => Overlay.SetAimCorner(corner);
        controller.AttackPreviewChanged += preview =>
        {
            Forecasts.Show(preview);
            TargetPreviewed?.Invoke(preview != null);
            // A Strike costs one action; other aimed actions carry their cost on their own chip.
            if (controller.Mode == PlayerTurnMode.SelectingStrike) ActionBar.PreviewStrike(preview != null ? 1 : 0);
        };
        controller.SpellTargetsChanged += ActionBar.SetSpellTargetSelection;
        controller.SquaresChanged += ActionBar.SetSquareSelection;
        controller.ModeChanged += mode =>
        {
            ClearStagedOrder();
            ModeChanging?.Invoke();
            ActionBar.PreviewAbility(0);
            ActionBar.SetTargetingHint(mode is not (PlayerTurnMode.Idle or PlayerTurnMode.Moving),
                mode == PlayerTurnMode.SelectingDelaySlot);
        };
        controller.ActionCompleted += () => CameraRig.RestorePlanningView();
        // The held forecast replaces a cleared one, so it runs after the preview handler above.
        controller.AttackPreviewChanged += preview =>
        {
            _hoverPreviewShown = preview != null;
            ShowHeldPreview(controller);
        };
        controller.ModeChanged += _ => ShowHeldPreview(controller);
    }

    /// <summary>True through the intro and after the result: the board draws no hover frame.</summary>
    private bool MarkersHeld => Selection.IntroPlaying || Selection.Finished;

    /// <summary>Drop the hover frame now if the intro or the result holds the markers.</summary>
    public void RefreshHoverFrame()
    {
        if (MarkersHeld) MoveBands.SetHoverTile(null);
    }

    /// <summary>Forward a hover to the controller unless a staged order holds the preview.</summary>
    public void Hover(PF2eVec? tile)
    {
        if (_stagedTile == null) Encounter.Controller?.TileHovered(tile);
    }

    /// <summary>Forward the intersection nearest the pointer unless a staged order holds the aim.</summary>
    public void HoverCorner(PF2eVec? corner)
    {
        if (_stagedTile == null) Encounter.Controller?.CornerHovered(corner);
    }

    /// <summary>Forward the pointer's ground point (grid units) unless a staged order holds the aim.</summary>
    public void HoverPoint(Vector2? point)
    {
        if (_stagedTile == null) Encounter.Controller?.PointHovered(point is { } p ? new PF2e.Vector2(p.X, p.Y) : null);
    }

    /// <summary>A board click: picks a party member, stages an order, confirms a staged one, or
    /// passes the tile to the controller.</summary>
    public void Click(PF2eVec tile)
    {
        var session = Encounter.Session;
        var controller = Encounter.Controller;
        if (session == null || controller == null || Selection.Finished || Hud.ModalActive) return;
        var mode = controller.Mode;
        if (!Tutorial.AllowsClick(mode)) return;
        if (mode == PlayerTurnMode.Idle)
        {
            var member = Board.Units.Values.FirstOrDefault(u => session.CanCommand(u.Character)
                && u.Character.GridPosition.Equals(tile));
            if (member != null) { PartyMemberPicked?.Invoke(member.Character.UniqueId); return; }
        }
        bool canStage = controller.CanStageOrder(tile);
        if (ControlPanel.StageOrders && canStage)
        {
            if (_stagedTile is { } previous && previous.Equals(tile) && _stagedMode == mode) { ConfirmStagedOrder(); return; }
            _stagedTile = tile;
            _stagedMode = mode;
            ActionBar.SetStaged(true);
            controller.TileHovered(tile);
            if (mode is not (PlayerTurnMode.Idle or PlayerTurnMode.Moving) && session.CurrentActor is { } actor)
                CameraRig.FrameAction(GridSpace.GridToWorld(actor.GridPosition, Board.Heights),
                    GridSpace.GridToWorld(tile, Board.Heights));
            return;
        }
        controller.TileClicked(tile);
    }

    public void ConfirmStagedOrder()
    {
        var controller = Encounter.Controller;
        if (_stagedTile is not { } tile || controller == null || controller.Mode != _stagedMode
            || Hud.ModalActive || !controller.CanAcceptOrders) return;
        ClearStagedOrder(restoreCamera: false);
        controller.TileClicked(tile);
    }

    public void ClearStagedOrder(bool restoreCamera = true)
    {
        _stagedTile = null;
        ActionBar.SetStaged(false);
        Destination.Hide();
        if (restoreCamera) CameraRig.RestorePlanningView();
    }

    private void PreviewDestination(IReadOnlyList<PF2eVec>? path)
    {
        Destination.Hide();
        if (path == null || path.Count == 0 || Encounter.Session is not { } session || session.CurrentActor is not { } actor
            || !Board.Units.TryGetValue(actor.UniqueId, out var unit)) return;
        var tile = path[^1];
        if (tile.Equals(actor.GridPosition) || !_lastBands.TryGetValue(tile, out var option)) return;
        var view = DestinationTactics.Read(session.Grid, actor, tile, path, option.Kind, session.Team2);
        Destination.Render(unit, tile, Board.Heights, view.Targets, view.Caption);
    }

    /// <summary>While Strike aims, the preview card shows the forecast against the held target
    /// whenever the pointer is not on a target of its own, so a tip that points at the card keeps it
    /// on screen. Null lets it go.</summary>
    public void HoldPreview(ICharacter? target)
    {
        _previewHeldOn = target;
        if (Encounter.Controller is not { } controller || _hoverPreviewShown) return;
        Forecasts.Show(target != null ? controller.StrikePreview(target) : null);
    }

    /// <summary>Drop the held target, for a teardown.</summary>
    public void ReleaseHeldPreview() => _previewHeldOn = null;

    private void ShowHeldPreview(PlayerTurnController controller)
    {
        if (_previewHeldOn != null && !_hoverPreviewShown)
            Forecasts.Show(controller.StrikePreview(_previewHeldOn));
    }
}
