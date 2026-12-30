using System.Linq;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>Routes between the components, the controller, the session and the persistent HUD
/// nodes; the board input handlers and the result.</summary>
public partial class CombatScene
{
    /// <summary>Component signals; the components outlive encounters, so this runs once.</summary>
    private void WireComponents()
    {
        _encounter.Stopping += OnEncounterStopping;
        _encounter.Cancelled += OnEncounterCancelled;
        _targeting.TargetPreviewed += _projector.NotePlayerTarget;
        _targeting.ModeChanging += _projector.ClearPartyFocus;
        _targeting.PartyMemberPicked += FocusPartyMember;
        _tutorial.Changed += () => InEncounter(() =>
        {
            RefreshControlLock();
            if (_session != null) _cards.Refresh();
        });
    }

    /// <summary>A creature that joins the fight stays unseen this long, then fades in.</summary>
    private const float JoinUnseenSeconds = 0.35f;

    private void WireControllerToView()
    {
        var controller = _controller;
        _session.CombatantRemoved += character =>
        {
            _board.Units.Retire(character.UniqueId);
            _projector.ForgetUnit(character);
            _presenter.RetireUnit(character);
            _projector.RefreshBarVisibility();
        };
        _session.CombatantRestored += character =>
        {
            if (_board.Units.For(character) == null) AddUnitVisual(character);
            _ruleViews?.MarkTokensDirty();
            _projector.RefreshBarVisibility();
        };
        _session.CombatantJoined += character =>
        {
            if (_board.Units.For(character) == null) AddUnitVisual(character);
            _presenter.ShowArrival(character, JoinUnseenSeconds);
            RefreshTurnOrder();
            _ruleViews?.MarkTokensDirty();
            _projector.RefreshBarVisibility();
        };
        _targeting.Bind(controller);
        controller.ButtonStateChanged += state => _actionBar.Render(_tutorial.WithMoveHint(state));
        controller.ModeChanged += _ => _projector.RefreshCommandPrompt();
        controller.MoveLayerChanged += _projector.RefreshCommandPrompt;
        controller.ModeChanged += _ => _projector.RefreshMenuShown();
        controller.BusyChanged += _ => { _projector.RefreshMenuShown(); _projector.RefreshCommandPrompt(); };
        controller.EndTurnRequested += () => _session.RequestEndPlayerTurn();
        controller.DelayBlockedReason = character => _session.DelayBlockedReason(character);
        controller.DelayAnchors = _ => _session.GetDelayAnchors();
        controller.DelayAnchorsChanged += ids =>
        {
            _strip.SetPickable(ids);
            RefreshTurnOrder();
        };
        controller.DelayRequested += (_, after) => _session.RequestDelay(after);
    }

    private void WireInput()
    {
        WirePad();
        _input.TileClicked += ClickTile;
        _input.TileHovered += OnTileHovered;
        // A staged order keeps the creature it was staged on.
        _input.CreaturePointed += (tile, creature) => { if (!_targeting.HasStagedOrder) _session?.PlayerActions.Shared.Point(tile, creature); };
        _input.SwitchCreatureRequested += () => InEncounter(() =>
        {
            if (!_targeting.HasStagedOrder && _controller.SwitchCreature()) OnTileHovered(_controller.HoverTile);
        });
        _input.CornerHovered += corner => InEncounter(() => _targeting.HoverCorner(corner));
        _input.PointHovered += point => InEncounter(() => _targeting.HoverPoint(point));
        _input.Cancelled += OnCancel;
        _input.HasCancellable = () => _targeting.HasStagedOrder
            || _controller != null && _controller.Mode != PlayerTurnMode.Idle;
        _input.FocusRequested += () => InEncounter(() => { _projector.ClearPartyFocus(); _cards.Refresh(); _cameraRig.FocusOnActive(); });
        _input.LayerStepRequested += step => _controller?.ChangeMoveLayer(step);
        _turnBar.ChipPressed += id => _controller.DelayAnchorClicked(id);
        _turnBar.UnitPressed += FocusPartyMember;
        _turnBar.AutoPressed += id => { if (!_tacticalHud.ModalActive) SetAutobattle(id, false); };
    }

    private void WireActionBar()
    {
        _actionBar.ConfirmTargetsPressed += () => _controller.ConfirmSpellTargets();
        _actionBar.ConfirmOrderPressed += ConfirmStagedOrder;
        _actionBar.MovePressed += () => _controller.BeginMove();
        _actionBar.StrikePressed += () => _controller.BeginStrike();
        _actionBar.RaiseShieldPressed += () => _controller.RaiseShield();
        _actionBar.EndTurnPressed += () => _controller.EndTurn();
        _actionBar.DelayPressed += () => _controller.BeginDelay();
        _actionBar.SpellChipPressed += (spellId, variant) => _controller.BeginSpell(spellId, variant);
        _actionBar.SpellRankPressed += (spellId, variant, rank) => _controller.BeginSpell(spellId, variant, rank);
        _actionBar.SkillChipPressed += actionId => _controller.BeginSkill(actionId);
        _actionBar.AutobattlePressed += () => SetActorAutobattle(true);
        _projector.Autobattle.StopPressed += () => SetActorAutobattle(false);
    }

    private void WireSession()
    {
        var session = _session;
        session.AutobattleChanged += () => { if (_encounter.IsCurrent(session)) OnAutobattleChanged(); };
        session.PlayerTurnStarted += character =>
        {
            if (!_encounter.IsCurrent(session)) return;
            _actionBar.SetInteractable(true);
            _controller.BeginTurn(character);
            _projector.RefreshBarVisibility();
        };
        session.PlayerTurnEnded += () =>
        {
            if (!_encounter.IsCurrent(session)) return;
            // EndControl clears the overlay through the controller's own transient reset.
            _controller.EndControl();
            _actionBar.SetInteractable(false);
            _projector.RefreshBarVisibility();
        };
        session.TurnChanged += () =>
        {
            if (!_encounter.IsCurrent(session)) return;
            TurnBegan?.Invoke();
            _projector.TurnChanged();
            RefreshTurnOrder();
        };
        session.EncounterFinished += result => { if (_encounter.IsCurrent(session)) ShowResult(result); };
        session.RecallKnowledgeLearned += (target, degree) =>
        {
            if (_encounter.IsCurrent(session)) OnKnowledgeLearned(target, degree);
        };
    }

    /// <summary>Rebuild the strip from the engine's order and show the actor's controls.</summary>
    private void RefreshTurnOrder()
    {
        if (!_projector.RebuildTurnOrder()) return;
        _projector.ProjectTurn();
    }

    /// <summary>Forwards hover to the targeting controller (path/attack preview) and, independently,
    /// to the card slot and the board badges. This Node3D reads engine occupancy and hands the UI a
    /// view model, nothing more.</summary>
    private void OnTileHovered(PF2e.Vector2Int? pos) => InEncounter(() =>
    {
        _projector.NoteHover(pos.HasValue ? _controller.CreatureAt(pos.Value)?.UniqueId : null);
        _targeting.Hover(pos);
        _ruleViews?.SetHoverTile(pos);
        _projector.RefreshAfterHover(pos);
        _projector.RefreshCommandPrompt();
    });

    private void OnCancel() => InEncounter(() => { _targeting.ClearStagedOrder(); _controller.Cancel(); });

    private void ShowResult(PF2e.Core.BattleResult result)
    {
        // Only a Team1 win is a victory; everything else (loss OR draw) is scored as a defeat downstream
        // — penalty + day advance — so the banner reads "Defeat" for a draw too rather than lying "Draw".
        string text = result == PF2e.Core.BattleResult.Team1Wins ? VictoryText : DefeatText;
        Color color = result == PF2e.Core.BattleResult.Team1Wins
            ? UiColors.Victory
            : UiColors.Defeat;
        _projector.Finish();
        bool won = result == PF2e.Core.BattleResult.Team1Wins;
        Audio.SoundBoard.Instance?.EndFight(won);
        if (won) foreach (var hero in Heroes()) hero.SheatheWeapons();
        if (ResultBannerEnabled && (won ? VictoryBannerEnabled : DefeatBannerEnabled))
            _victoryBanner.ShowResult(text, color, new CombatResultsView
            {
                Dead = DiedHere,
                Summary = new FigureView[]
                {
                    new("Rounds", _session.RoundNumber.ToString()),
                    new("Foes defeated", _session.Team2.Count(foe => foe.Health.CurrentHP <= 0 || foe.Health.IsDead).ToString())
                        { Max = _session.Team2.Count.ToString() }
                }
            }, defeat: !won);
        _projector.AfterFinish();

        EncounterFinished?.Invoke(result);
    }
}
