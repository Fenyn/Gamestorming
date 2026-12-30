using System.Threading.Tasks;
using Ungilded.UI;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// Projects the running encounter onto the HUD: the command menu's visibility, the mode
/// prompt, the turn strip, the cards and plates, the board HP bars, the tile readout and the
/// reaction prompt.
/// The scene routes the session's events here, and each presented event with its typed outcomes.
/// It keeps the selection the other HUD parts read.
/// </summary>
public partial class HudProjector : Node
{
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public AutobattlePanel Autobattle { get; set; } = null!;
    [Export] public CommandPromptView CommandPrompt { get; set; } = null!;
    [Export] public TileReadout TileReadout { get; set; } = null!;
    [Export] public ReactionPromptPanel ReactionPrompt { get; set; } = null!;
    [Export] public CombatJournalPanel JournalPanel { get; set; } = null!;
    [Export] public HudRoot Hud { get; set; } = null!;
    [Export] public OrbitCameraRig CameraRig { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public UnitCardProjector Cards { get; set; } = null!;
    [Export] public BoardPlates Plates { get; set; } = null!;
    [Export] public TurnStripProjector Strip { get; set; } = null!;
    [Export] public HiddenAbilityPulse HiddenAbilities { get; set; } = null!;
    [Export] public ReactionPromptPlacement PromptPlacement { get; set; } = null!;
    [Export] public TargetingPresenter Targeting { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    private CombatSession? Session => Encounter.Session;

    /// <summary>A new turn: the pointer's targets and the party focus go.</summary>
    public void TurnChanged()
    {
        ClearPartyFocus();
        Selection.ClearTargets();
    }

    /// <summary>Rebuild the strip from the engine's order and drop a staged order. False when
    /// there is no order (the encounter has not started, or has ended).</summary>
    public bool RebuildTurnOrder()
    {
        if (!Strip.Rebuild() || Session is not { } session) return false;
        Targeting.ClearStagedOrder();
        var current = session.CurrentActor;
        ActionBar.SetInteractable(current != null && session.IsPlayerControlled(current));
        return true;
    }

    /// <summary>The menu, the cards and the plates for the actor after the order changed.</summary>
    public void ProjectTurn()
    {
        RefreshBarVisibility();
        Cards.Refresh();
        Plates.Refresh();
    }

    /// <summary>The bar shows only while the player commands the current actor: never on enemy
    /// turns or AI hero turns, during a dead creature's closing beat, while the reaction prompt is
    /// open, during the intro or after the result. On a hero's autobattle turn the Stop Autobattle
    /// button shows instead.</summary>
    public void RefreshBarVisibility()
    {
        var session = Session;
        var current = session?.CurrentActor;
        bool hero = current is { TeamId: 1 } && current.Health?.IsAlive == true && !session!.CurrentTurnRemoved;
        bool commanding = hero && session!.PlayerTurnActive;
        bool open = !Selection.PromptOpen && !Selection.Finished && !Selection.IntroPlaying;
        ActionBar.Visible = commanding && open;
        bool autobattle = hero && session!.AutobattleActor == current;
        Autobattle.Render(autobattle && open, autobattle && session!.IsAutobattling(current!));
        Cards.Refresh();
        RefreshCommandPrompt();
    }

    /// <summary>FFT style: the command menu is open only while the player is choosing, never while
    /// a tile or target is being picked or an action plays out.</summary>
    public void RefreshMenuShown()
    {
        if (Encounter.Controller is not { } controller) return;
        ActionBar.SetMenuShown(controller.Mode == PlayerTurnMode.Idle && !controller.Busy);
    }

    /// <summary>Feat follow-ups can request board input while an action is suspended, including
    /// during another creature's turn.</summary>
    public void RefreshCommandPrompt()
    {
        var controller = Encounter.Controller;
        bool featChoice = controller?.Mode is PlayerTurnMode.SelectingFeatDestination or PlayerTurnMode.SelectingFeatTarget;
        bool show = !Selection.PromptOpen && !Selection.Finished && !Selection.IntroPlaying
            && (featChoice || ActionBar.Visible && controller is { Busy: false });
        CommandPrompt.Render(show ? CommandPrompts.For(controller!.Mode, controller.MoveLayerFeet, controller.CanChangeMoveLayer, controller.CanSwitchCreature) : null);
    }

    public void NoteHover(int? id) => Selection.HoveredId = id;

    /// <summary>The card slot, the plates and the height readout after the pointer moved.</summary>
    public void RefreshAfterHover(PF2e.Vector2Int? tile)
    {
        Cards.Refresh();
        Plates.Refresh();
        RefreshTileReadout(tile);
    }

    public void NoteBoardTarget(ICharacter target)
    {
        Selection.ActionTargetId = target.UniqueId;
        Plates.Refresh();
        Cards.RefreshBand();
    }

    public void NotePlayerTarget(bool previewing)
    {
        Selection.PlayerTargetId = previewing ? Selection.HoveredId : null;
        Plates.Refresh();
        Cards.RefreshBand();
    }

    /// <summary>Mark <paramref name="id"/> as the party member the player inspects.</summary>
    public void FocusMember(int id)
    {
        Selection.FocusedMember = id;
        foreach (var (key, visual) in Board.Units) visual.SetFocused(key == id);
    }

    public void ClearPartyFocus()
    {
        Selection.FocusedMember = null;
        foreach (var visual in Board.Units.Values) visual.SetFocused(false);
        Cards.Refresh();
    }

    /// <summary>A unit left the fight: it can no longer hold the party focus.</summary>
    public void ForgetUnit(ICharacter character)
    {
        if (Selection.FocusedMember == character.UniqueId) Selection.FocusedMember = null;
    }

    /// <summary>The FFT height readout for the hovered tile: its surface height in feet (one
    /// elevation step is 5 ft) and its surface name. A wall the camera cuts down has none.</summary>
    public void RefreshTileReadout(PF2e.Vector2Int? tile)
    {
        if (tile is not { } p || Session?.MapLayout is not { } layout || !layout.IsInBounds(p.x, p.y)
            || Selection.IntroPlaying || Selection.Finished || Board.IsCutAway(p))
        {
            TileReadout.Render(null, "");
            return;
        }
        float units = layout.GetCornerHeights(p.x, p.y).SampleSurfaceHeight(0.5f, 0.5f);
        int feet = Mathf.RoundToInt(units / PF2e.Grid.TileCornerHeights.UnitsPerElevation * PF2e.Grid.TileCornerHeights.FeetPerElevation);
        TileReadout.Render(feet, GroundText.Name(layout, p), GroundText.Cost(Session.Grid.GetTile(p), Encounter.Controller?.WalksAsDifficultInto(p) == true), FlatCheckText.Light(Session.LightAt(p)));
    }

    /// <summary>Dev use: every event of a turn has played, and what is left of a difference between the board and the
    /// rules is about to be copied over.</summary>
    public event System.Action? TurnEdge;

    /// <summary>The unit's bar has moved in the middle of an event: the timeline and the cards move with it.</summary>
    public void HpShown(ICharacter unit, bool falls)
    {
        Strip.HpShown(unit, falls);
        Cards.Refresh();
    }

    /// <summary>Bars, strip and pulse flags after the presenter played <paramref name="evt"/>.
    /// The bars move to the HP the event's typed outcomes recorded.</summary>
    public void Presented(BattleEvent evt)
    {
        if (evt.Type is BattleEventType.TurnStarted or BattleEventType.TurnEnded) TurnEdge?.Invoke();
        ShownHealth.AfterPresented(Board.Units, evt);
        AfterPresented(evt);
    }

    /// <summary>Strip and condition upkeep after the presenter played <paramref name="evt"/>.</summary>
    public void AfterPresented(BattleEvent evt)
    {
        if (evt.Type == BattleEventType.CreatureDied && evt.Source != null) HiddenAbilities.Forget(evt.Source);
        Strip.AfterPresented(evt);
    }

    public async Task<bool> ShowReactionPrompt(ReactionPromptView view)
    {
        Selection.ReactorId = view.ReactorId;
        Selection.ReactionSourceId = view.SourceId;
        Selection.PromptOpen = true;
        RefreshBarVisibility();
        Plates.Refresh();
        Cards.Refresh();
        try
        {
            var choice = ReactionPrompt.ShowAsync(view);
            PromptPlacement.Layout();
            return await choice;
        }
        finally
        {
            Selection.ReactorId = null;
            Selection.ReactionSourceId = null;
            Selection.PromptOpen = false;
            RefreshBarVisibility();
            Plates.Refresh();
            if (Session != null) Cards.Refresh();
        }
    }

    public void SetIntroPlaying(bool playing)
    {
        Selection.IntroPlaying = playing;
        Hud.IntroPlaying = playing;
        if (playing) JournalPanel.Visible = false;
        RefreshBarVisibility();
        RefreshBoardMarkers();
    }

    /// <summary>The result shows: the menu closes, the plates go, and the board markers hide through
    /// the banner and whatever follows it (Treat Wounds).</summary>
    public void Finish()
    {
        Selection.Finished = true;
        Targeting.ClearStagedOrder();
        RefreshBoardMarkers();
    }

    /// <summary>Through the intro and after the result the board shows no turn marker, no hover
    /// frame and no tile readout.</summary>
    private void RefreshBoardMarkers()
    {
        bool held = Selection.IntroPlaying || Selection.Finished;
        foreach (var unit in Board.Units.Values)
            if (IsInstanceValid(unit)) unit.HoldTurnMarker(held);
        Targeting.RefreshHoverFrame();
        if (held) TileReadout.Render(null, "");
    }

    /// <summary>After the result banner: the bar locks and hides, the plates drop.</summary>
    public void AfterFinish()
    {
        ActionBar.SetInteractable(false);
        RefreshBarVisibility();
        Plates.Refresh();
    }

    public void Reset()
    {
        Targeting.ClearStagedOrder();
        CameraRig.RestorePlanningView(true);
        Strip.Reset();
        Selection.Reset();
        Cards.ClearBand();
        RefreshBoardMarkers();
    }
}
