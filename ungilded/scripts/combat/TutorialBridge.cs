using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Ungilded.Knowledge;
using Ungilded.Terrain;
using Ungilded.Tutorial;
using Ungilded.UI;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// The scene side of <see cref="TutorialHooks"/>: the command gate on the menu, the move filter and
/// guide tiles on the board, the move hint, the knowledge rows and callout on the cards, the
/// auto-pass log line, forced reveal order and the lean of a held enemy stride.
/// </summary>
public partial class TutorialBridge : Node
{
    [Export] public MoveBandOverlay3D MoveBands { get; set; } = null!;
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public CombatLogPanel Log { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>Share of the way to the next tile a held enemy stride leans before it waits.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float StrideHoldFraction { get; set; } = 0.4f;

    /// <summary>Seconds the lean of a held enemy stride takes.</summary>
    [Export(PropertyHint.Range, "0,2,0.05")] public float StrideHoldSeconds { get; set; } = 0.35f;

    public static readonly PF2eVec[] NoTiles = Array.Empty<PF2eVec>();

    /// <summary>Raised after the hooks changed and the board, menu and controller follow them:
    /// the cards and the Control lock are the scene's to refresh.</summary>
    public event Action? Changed;

    /// <summary>The hooks whose Changed event this bridge listens to. The hooks outlive encounters,
    /// so the subscription follows the object, not the encounter.</summary>
    private TutorialHooks? _listened;

    private bool _tipShowing;

    private TutorialHooks? Hooks => Encounter.Session?.Tutorial;

    /// <summary>Wire the new encounter's controller and session to its hooks (or to none).</summary>
    public void Bind(CombatSession session, PlayerTurnController controller)
    {
        var hooks = session.Tutorial;
        Listen(hooks);
        ActionBar.CommandAllowed = hooks == null ? null : hooks.IsCommandAllowed;
        if (hooks != null)
        {
            controller.MoveFilter = hooks.IsMoveAllowed;
            controller.MoveRefused += hooks.RaiseMoveRefused;
            controller.AfterAction = session.SettleTutorialAsync;
            session.NarrationLogged += (_, line) =>
            {
                if (Encounter.IsCurrent(session)) Log.AppendEntry(line, (int)CombatLogSeverity.Info, false);
            };
            session.StrideHoldPresenter = HoldStride;
        }
        OnTutorialChanged();
    }

    private void Listen(TutorialHooks? hooks)
    {
        if (ReferenceEquals(_listened, hooks)) return;
        if (_listened != null) _listened.Changed -= OnTutorialChanged;
        _listened = hooks;
        if (hooks != null) hooks.Changed += OnTutorialChanged;
    }

    private void OnTutorialChanged()
    {
        if (!IsInsideTree()) return;
        var hooks = Hooks;
        MoveBands.SetGuideTiles(hooks?.MoveTiles ?? NoTiles, hooks?.MoveTilesAreHint == true);
        ActionBar.AutobattleOffered = hooks?.ControlLocked != true;
        ActionBar.RefreshCommandGate();
        Encounter.Controller?.RefreshState();
        Changed?.Invoke();
    }

    public void ResetPresentation() => MoveBands.SetGuideTiles(NoTiles);

    public void StopListening() => Listen(null);

    /// <summary>True while a tutorial tip is on screen. The tip carries the move instruction then,
    /// so the forecast slot drops the tutorial's move hint.</summary>
    public bool TipShowing
    {
        get => _tipShowing;
        set
        {
            if (_tipShowing == value) return;
            _tipShowing = value;
            Encounter.Controller?.RefreshState();
        }
    }

    /// <summary>The bar state with the tutorial's move hint in place of the engine's, or with no
    /// hint while a tip says it.</summary>
    public ActionBarState WithMoveHint(ActionBarState state)
    {
        if (Hooks?.MoveHint is not { } hint || state.ActionsRemaining <= 0) return state;
        return state with { MoveRestriction = _tipShowing ? null : hint };
    }

    /// <summary>False when a tutorial restriction refuses the command the current mode belongs to,
    /// so a board click cannot finish an order the menu would not start.</summary>
    public bool AllowsClick(PlayerTurnMode mode)
    {
        if (Hooks is not { CommandsRestricted: true } hooks) return true;
        string? command = mode switch
        {
            PlayerTurnMode.Moving or PlayerTurnMode.SelectingMove => "Move",
            PlayerTurnMode.SelectingStrike => "Strike",
            _ => null,
        };
        return command == null || hooks.IsCommandAllowed(command);
    }

    /// <summary>An enemy card with the knowledge rows and the callout while a tutorial runs.</summary>
    public static UnitInspectView WithKnowledgeRows(TutorialHooks? hooks, ICreatureKnowledgeProvider? knowledge,
        ICharacter character, UnitInspectView view)
    {
        if (hooks == null || character.CreatureStats == null) return view;
        return view with
        {
            KnowledgeRows = UnitInspectFactory.KnowledgeRows(character, knowledge),
            HiddenCallout = hooks.CalloutShown ? hooks.CalloutText : "",
        };
    }

    /// <summary>Forced fields first, then the journal's own order. Each revealed field reaches the
    /// OnKnowledgeRevealed callbacks at the next pause point.</summary>
    public IReadOnlyList<CreatureKnowledgeField> RevealFor(CombatSession session,
        ICharacter target, DegreeOfSuccess degree, MonsterJournal journal, string speciesName)
    {
        string id = target.CreatureStats!.KnowledgeId;
        var hooks = session.Tutorial;
        var forced = hooks?.TakeForcedReveals(id, KnowledgeRevealOrder.RevealCount(degree));
        var fields = journal.Reveal(id, degree, speciesName, forced);
        if (hooks != null)
            foreach (var field in fields)
            {
                var revealed = field;
                session.DeferTutorial(() => hooks.RaiseKnowledge(target, revealed));
            }
        return fields;
    }

    /// <summary>Lean the token part of the way toward the next tile, then hold there. The walk
    /// resumes from the lean, and an interrupted stride snaps back to its tile.</summary>
    private async Task HoldStride(ICharacter unit, PF2eVec next)
    {
        if (!Board.Units.TryGetValue(unit.UniqueId, out var visual) || !IsInstanceValid(visual)
            || !Encounter.Running) return;
        var token = Encounter.Token;
        visual.Facing = new Vector2(next.x - unit.GridPosition.x, next.y - unit.GridPosition.y);
        var target = GridSpace.CreatureBodyToWorld(next, unit.TileWidth, Board.Heights);
        var tween = visual.CreateTween();
        tween.TweenProperty(visual, "position", visual.Position.Lerp(target, StrideHoldFraction), StrideHoldSeconds);
        var done = new TaskCompletionSource<bool>();
        tween.Finished += () => done.TrySetResult(true);
        using (token.Register(static t => ((TaskCompletionSource<bool>)t!).TrySetResult(false), done))
            await done.Task;
        token.ThrowIfCancellationRequested();
    }
}
