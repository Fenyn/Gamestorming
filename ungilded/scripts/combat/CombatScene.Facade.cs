using System;
using System.Collections.Generic;
using Ungilded.Story;
using Ungilded.Tutorial;
using Ungilded.UI;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The members hosts, tutorial runners and spikes call, kept on the scene while the work lives in
/// the components. Each one delegates; none keeps state of its own.
/// </summary>
public partial class CombatScene
{
    /// <summary>The running encounter's session; null between encounters.</summary>
    private CombatSession _session => _encounter.Session!;

    /// <summary>The running encounter's player-turn controller; null between encounters.</summary>
    private PlayerTurnController _controller => _encounter.Controller!;

    private bool _tacticalFinished => _selection.Finished;

    private void RefreshBarVisibility() => _projector.RefreshBarVisibility();

    private void ClearStagedOrder(bool restoreCamera = true) => _targeting.ClearStagedOrder(restoreCamera);

    /// <summary>The tutorial hooks the next <see cref="StartEncounter"/> runs under. Null runs
    /// normal combat. Set before StartEncounter; the running encounter keeps the hooks it started with.</summary>
    public TutorialHooks? Tutorial { get; set; }

    /// <summary>True while a tutorial tip is on screen. The tip carries the move instruction then,
    /// so the forecast slot drops the tutorial's move hint.</summary>
    public bool TutorialTipShowing
    {
        get => _tutorial.TipShowing;
        set => _tutorial.TipShowing = value;
    }

    /// <summary>Keep the focus's transient targets up while its tip shows (true), or let them go.</summary>
    public void HoldFocus(TutorialFocus focus, bool hold) => _focus.HoldFocus(focus, hold);

    /// <summary>Fill <paramref name="quads"/> and <paramref name="clear"/> for a tip's focus
    /// (<see cref="TutorialFocusResolver.ResolveFocus"/>).</summary>
    public void ResolveFocus(TutorialFocus focus, List<Vector2[]> quads, TipClearance clear)
        => _focus.ResolveFocus(focus, quads, clear);

    /// <summary>Fill <paramref name="panels"/> with the drawn HUD panels, in HUD pixels.</summary>
    public void HudPanels(List<Rect2> panels) => _geometry.HudPanels(panels);

    /// <summary>Raised with the creature each time its card's Abilities row pulses.</summary>
    public event Action<ICharacter>? HiddenAbilityPulsed
    {
        add => _hidden.Pulsed += value;
        remove => _hidden.Pulsed -= value;
    }

    /// <summary>Dev use: pulses shown since the scene was made.</summary>
    public int HiddenAbilityPulseCount => _hidden.PulseCount;

    /// <summary>Refresh calls and strip renders since the scene was built, for the turn rows spike.</summary>
    internal int TurnRowRefreshCount => _strip.RefreshCount;
    internal int TurnRowRenderCount => _strip.RenderCount;
    internal IReadOnlyList<UnitView> TimelineRows => _strip.Rows;
    internal void RefreshTurnRows() => _strip.Refresh();
    internal UnitVisual3D? RowUnit(int id) => _strip.RowUnit(id);

    /// <summary>Strip and condition upkeep after the presenter played <paramref name="evt"/>.</summary>
    internal void AfterPresented(BattleEvent evt) => _projector.AfterPresented(evt);

    /// <summary>Inspect a party member: the camera centres on it and the hero card shows it.</summary>
    public void FocusPartyMember(int id) => InEncounter(() => FocusMember(id));

    private void FocusMember(int id)
    {
        if (_session == null || _selection.Finished || _tacticalHud.ModalActive || !_board.Units.TryGetValue(id, out var unit)
            || !_session.CanCommand(unit.Character)) return;
        _targeting.ClearStagedOrder();
        _projector.FocusMember(id);
        _cameraRig.RestorePlanningView(true);
        _cameraRig.FocusForInspection(unit.GlobalPosition);
        _selection.HoveredId = null;
        _cards.Refresh();
    }

    public void ConfirmStagedOrder() => InEncounter(_targeting.ConfirmStagedOrder);

    /// <summary>Dev use: the rect the prompt sits beside, or null while it is docked.</summary>
    public Rect2? ReactionTriggerRect => _placement.TriggerRect;

    /// <summary>Dev use: the reactor and its plate, which the prompt keeps off, or null.</summary>
    public Rect2? ReactionReactorRect => _placement.ReactorRect;

    /// <summary>Dev use: the prompt box, in HUD pixels.</summary>
    public Rect2 ReactionPromptRect => _reactionPrompt.BoxRect;

    /// <summary>Dev use: the farthest the box may sit from its trigger.</summary>
    public float ReactionPromptReach => _reactionPrompt.MaxReach;

    /// <summary>Dev use: true when the whole prompt box is on screen.</summary>
    public bool ReactionPromptOnScreen => _tacticalHud.GetGlobalRect().Encloses(_reactionPrompt.BoxRect);

    /// <summary>Dev use: true while the prompt's pointer aims at its trigger.</summary>
    public bool ReactionPromptPointing => _reactionPrompt.Pointing;

    /// <summary>Dev use: the open prompt's title and accept button text.</summary>
    public string ReactionPromptTitle => _reactionPrompt.TitleText;
    public string ReactionPromptAccept => _reactionPrompt.AcceptText;

    // Tunables moved to the components; these keep the old names.
    public PackedScene UnitTokenScene { get => _board.UnitTokenScene; set => _board.UnitTokenScene = value; }
    public float StrideHoldFraction { get => _tutorial.StrideHoldFraction; set => _tutorial.StrideHoldFraction = value; }
    public float StrideHoldSeconds { get => _tutorial.StrideHoldSeconds; set => _tutorial.StrideHoldSeconds = value; }
    public float FocusPadding { get => _focus.FocusPadding; set => _focus.FocusPadding = value; }
    public float FocusCardPadding { get => _focus.FocusCardPadding; set => _focus.FocusCardPadding = value; }
    public float FocusUnitPadding { get => _geometry.UnitPadding; set => _geometry.UnitPadding = value; }
    public float FocusUnitMinShownShare { get => _focus.FocusUnitMinShownShare; set => _focus.FocusUnitMinShownShare = value; }
    public int MaxFocusQuads { get => _focus.MaxFocusQuads; set => _focus.MaxFocusQuads = value; }
    public double TurnRowRefreshSeconds { get => _strip.RefreshSeconds; set => _strip.RefreshSeconds = value; }
    public float BandGap { get => _cards.BandGap; set => _cards.BandGap = value; }
    public int PlateNudgeSteps { get => _plates.NudgeSteps; set => _plates.NudgeSteps = value; }
}
