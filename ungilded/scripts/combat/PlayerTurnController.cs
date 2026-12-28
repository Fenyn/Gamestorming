using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Plain-C# state machine translating player intents (from input / action bar) into validated
/// executor commands, and raising view-model events the presentation layer renders. Owns no Godot
/// types. Engine types (ICharacter, positions) are internal; everything crossing to UI is a Delve
/// view model (<see cref="ActionBarState"/>, <see cref="Forecast"/>, <see cref="MoveHoverView"/>).
///
/// Movement is a command, as in FFT: Idle shows no bands. <see cref="BeginMove"/> enters Moving,
/// which shows the <see cref="MovePlan"/> bands; hovering a band tile previews the route and cost,
/// and clicking one runs the plan's legs (a Step, or one Stride per action). Cancel or a finished
/// action returns to Idle with the board clear.
///
/// After every executed action it re-checks actions remaining and auto-requests end-of-turn at 0.
/// </summary>
public sealed partial class PlayerTurnController
{
    private readonly PlayerActionExecutor _exec;

    private ICharacter? _current;
    private PlayerTurnMode _mode = PlayerTurnMode.Idle;
    private bool _busy;
    public PlayerTurnMode Mode => _mode;

    /// <summary>True while an action plays out; the command menu stays closed until it ends.</summary>
    public bool Busy => _busy;
    public event Action<bool>? BusyChanged;

    private void SetBusy(bool busy)
    {
        if (_busy == busy) return;
        _busy = busy;
        BusyChanged?.Invoke(busy);
    }
    public bool CanAcceptOrders => Ready();
    public event Action? ActionCompleted;
    public bool CanStageOrder(PF2eVec tile) => Ready() && _mode switch
    {
        PlayerTurnMode.Moving => _plan?.Options.ContainsKey(tile) == true && MoveFilter?.Invoke(tile) != false,
        PlayerTurnMode.SelectingStrike => _strikeTargets.ContainsKey(tile),
        PlayerTurnMode.SelectingSpellTarget => _spellTiles.Contains(tile),
        PlayerTurnMode.SelectingSkillTarget => AimFor(tile, _skillTiles) != null,
        PlayerTurnMode.SelectingBombTarget => _bombTargets.ContainsKey(tile),
        _ => false,
    };

    /// <summary>Tutorial seam: false drops the creature from Strike, skill and bomb target sets.
    /// Null keeps every legal target.</summary>
    public Func<ICharacter, bool>? TargetFilter { get; set; }

    /// <summary>False keeps the turn open at 0 actions until End Turn is chosen.</summary>
    public bool AutoEndTurn { get; set; } = true;

    /// <summary>Runs as the player commits an order (an action starts, or End Turn), after every
    /// hover preview. A tutorial queues its forced dice here, read from the state the order runs in.</summary>
    public Action<PlayerOrder>? BeforeCommand { get; set; }

    private bool Targetable(ICharacter creature) => TargetFilter?.Invoke(creature) != false;

    /// <summary>An action was executed this turn. Delay is a free action as the turn BEGINS, so
    /// this closes it.</summary>
    private bool _actedThisTurn;
    private readonly TurnActionsTracker _turnActions = new();

    /// <summary>Chips offered while picking the Delay slot, by combatant id.</summary>
    private readonly Dictionary<int, ICharacter> _delayAnchors = new();

    /// <summary>The Moving-mode bands; null whenever they are hidden.</summary>
    private MovePlan? _plan;
    private HashSet<PF2eVec> _moveTiles = new();
    private readonly Dictionary<PF2eVec, ICharacter> _strikeTargets = new();

    /// <summary>The creatures the aiming action can target; empty while it aims at squares or nothing aims.</summary>
    private readonly HashSet<ICharacter> _aimed = new();

    /// <summary>The creature <paramref name="tile"/> means in a map of legal targets.</summary>
    private bool TargetAt(Dictionary<PF2eVec, ICharacter> targets, PF2eVec tile, [System.Diagnostics.CodeAnalysis.NotNullWhen(true)] out ICharacter? target)
    {
        if (targets.TryGetValue(tile, out target) && _exec.Shared.On(tile).Count > 0) target = _exec.Shared.At(tile, targets.ContainsValue);
        return target != null;
    }

    /// <summary>The creature under the pointer at <paramref name="tile"/>, for the card and the plates.</summary>
    public ICharacter? CreatureAt(PF2eVec tile) => _exec.Query(() => _exec.GetSpellTargetAt(tile, _aimed));

    /// <summary>Choose the other creature of the shared square under the pointer. False when there is none to choose.</summary>
    public bool SwitchCreature() => _exec.Query(() => _exec.Shared.Switch(_aimed.Count > 0 ? _aimed.Contains : null));

    /// <summary>True while the switch key would choose another creature under the pointer.</summary>
    public bool CanSwitchCreature => _hoverTile is { } tile
        && _exec.Shared.On(tile).Count(c => _aimed.Count == 0 || _aimed.Contains(c)) > 1;

    /// <summary>The held weapon the pending Strike uses; null for the equipped one.</summary>
    private PF2e.Equipment.WeaponInstance? _strikeWeapon;
    private readonly Dictionary<PF2eVec, ICharacter> _bombTargets = new();
    private string _pendingBombId = "";

    // Pending spell/skill selection state.
    private readonly List<ICharacter> _selectedSpellTargets = new();
    private int _spellTargetLimit;
    public event Action<int, int>? SpellTargetsChanged;

    private string _pendingSpellId = "";
    private int _pendingVariant = -1;
    private string _pendingSkillId = "";
    private HashSet<PF2eVec> _spellTiles = new();
    private HashSet<PF2eVec> _skillTiles = new();
    private HashSet<PF2eVec> _featDestinationTiles = new();
    private TaskCompletionSource<PF2eVec?>? _featDestinationChoice;

    /// <summary>The creature the open destination picker moves; null while none is open.</summary>
    private ICharacter? _featActor;
    private readonly Dictionary<PF2eVec, ICharacter> _featTargets = new();
    private TaskCompletionSource<ICharacter>? _featTargetChoice;

    public PlayerTurnController(PlayerActionExecutor exec)
    {
        _exec = exec;
        _exec.CompanionControlChanged += OnCompanionControlChanged;
    }

    /// <summary>
    /// The encounter's cancellation token, set by <see cref="CombatScene"/> from the same source it
    /// cancels on scene exit or encounter reset. <see cref="RunAction"/> observes it after each await
    /// so a torn-down encounter never publishes state or asks for an end of turn. Defaults to None,
    /// which keeps a headless / standalone controller behaving exactly as before.
    /// </summary>
    public CancellationToken CancellationToken { get; set; } = CancellationToken.None;

    /// <summary>Session seam: why the actor cannot Delay now (null = allowed).</summary>
    public Func<ICharacter, string?>? DelayBlockedReason { get; set; }

    /// <summary>Session seam: the combatants the actor may Delay until after, in turn order.</summary>
    public Func<ICharacter, IReadOnlyList<ICharacter>>? DelayAnchors { get; set; }

    /// <summary>Tutorial seam: false refuses a move to the tile. Null allows every band tile.</summary>
    public Func<PF2eVec, bool>? MoveFilter { get; set; }

    /// <summary>A move click the <see cref="MoveFilter"/> refused. No action is spent and the bands stay.</summary>
    public event Action<PF2eVec>? MoveRefused;

    /// <summary>Awaited after every action, before the menu opens again: the tutorial's pause point
    /// for what the action caused.</summary>
    public Func<Task>? AfterAction { get; set; }

    /// <summary>Publish the action bar state again, for a change that is not an action (a tutorial
    /// restriction). No-op off-turn.</summary>
    public void RefreshState() => _exec.Run(PublishState);

    // ---------------------------------------------------------------- View events
    public event Action<IReadOnlyCollection<PF2eVec>, HighlightKind>? HighlightsChanged;
    /// <summary>The Moving-mode bands (empty when hidden).</summary>
    public event Action<IReadOnlyDictionary<PF2eVec, MoveOption>>? MoveBandsChanged;
    /// <summary>Cost readout of the hovered band tile (null when the cursor is off the bands).</summary>
    public event Action<MoveHoverView?>? MoveHoverChanged;
    /// <summary>The tile under the cursor in every mode (null off-board), for the board cursor.</summary>
    public event Action<PF2eVec?>? HoverTileChanged;
    public event Action<IReadOnlyList<PF2eVec>?>? PathPreviewChanged;
    /// <summary>The forecast of the aimed action against the hovered target; null clears it.</summary>
    public event Action<Forecast?>? AttackPreviewChanged;
    /// <summary>Tiles an area template currently covers (hover preview during SelectingAreaOrigin).</summary>
    public event Action<IReadOnlyCollection<PF2eVec>>? AreaPreviewChanged;
    public event Action<ActionBarState>? ButtonStateChanged;
    public event Action<PlayerTurnMode>? ModeChanged;
    public event Action? EndTurnRequested;
    /// <summary>Combatant ids the turn order bar should offer as Delay slots (empty when the pick ends).</summary>
    public event Action<IReadOnlyCollection<int>>? DelayAnchorsChanged;
    /// <summary>The actor Delays, returning after the given combatant.</summary>
    public event Action<ICharacter, ICharacter>? DelayRequested;

    // ---------------------------------------------------------------- Turn lifecycle

    // Every public intent is a Godot entry point (input, the command menu, the tutorial), so each one
    // runs inside the encounter's runtime through the executor.

    public void BeginTurn(ICharacter character) => _exec.Run(() => StartTurn(character));

    private void StartTurn(ICharacter character)
    {
        _current = character;
        ResetControl(character);
        SetBusy(false);
        _actedThisTurn = false;
        _turnActions.Begin(character);
        SetMode(PlayerTurnMode.Idle);
        ClearTransient();
        PublishState();
    }

    public void EndControl() => _exec.Run(ReleaseControl);

    private void ReleaseControl()
    {
        _current = null;
        ResetControl(null);
        SetBusy(false);
        SetMode(PlayerTurnMode.Idle);
        ClearTransient();
    }

    // ---------------------------------------------------------------- Intents

    /// <summary>Show the smart-move bands: Step, Stride legs or Crawl, whichever the actor can take.
    /// A second Move while the bands are up puts them away.</summary>
    public void BeginMove() => _exec.Run(ShowMove);

    private void ShowMove()
    {
        if (!Ready()) return;
        if (_mode == PlayerTurnMode.Moving) { Cancel(); return; }
        if (_exec.MoveCompulsion(_current!) != null) return;
        ClearTransient();
        _plan = PlanMove(_current!);
        if (_plan.Options.Count == 0 && _layers.Count <= 1) { Cancel(); return; }
        SetMode(PlayerTurnMode.Moving);
        MoveBandsChanged?.Invoke(_plan.Options);
    }

    public void BeginStrike() => BeginStrike(null);

    /// <param name="weapon">The held weapon to Strike with; null for the equipped one.</param>
    public void BeginStrike(PF2e.Equipment.WeaponInstance? weapon) => _exec.Run(() => AimStrike(weapon));

    private void AimStrike(PF2e.Equipment.WeaponInstance? weapon)
    {
        if (!Ready()) return;
        ClearTransient();
        _strikeWeapon = weapon;
        foreach (var t in _exec.GetStrikeTargets(_current!, weapon))
        {
            if (!Targetable(t)) continue;
            foreach (var tile in CreatureTargetTiles.For(t))
                _strikeTargets[tile] = t;
            _aimed.Add(t);
        }
        if (_strikeTargets.Count == 0) { Cancel(); return; }
        SetMode(PlayerTurnMode.SelectingStrike);
        HighlightsChanged?.Invoke(new List<PF2eVec>(_strikeTargets.Keys), HighlightKind.StrikeTarget);
    }

    public void RaiseShield() => _exec.Run(() =>
    {
        if (!Ready()) return;
        if (_current!.Equipment?.CanRaiseShield() != true) return;
        RunAction(() => _exec.ExecuteRaiseShield(_current!));
    });

    public void EndTurn() => _exec.Run(() =>
    {
        if (_busy) return;
        BeforeCommand?.Invoke(new PlayerOrder(PlayerOrderKind.EndTurn));
        EndTurnRequested?.Invoke();
    });

    public void Cancel() => _exec.Run(CancelIntent);

    private void CancelIntent()
    {
        if (_busy && _mode == PlayerTurnMode.SelectingFeatTarget)
        {
            _featTargetChoice?.TrySetResult(null!);
            return;
        }
        if (_busy && _mode == PlayerTurnMode.SelectingFeatDestination)
        {
            _featDestinationChoice?.TrySetResult(null);
            return;
        }
        SetMode(PlayerTurnMode.Idle);
        ClearTransient();
        PublishState();
    }

    // ---------------------------------------------------------------- Helpers

    private static bool CanAct(ICharacter actor) => actor.Health?.IsAlive == true
        && actor.Conditions?.HasCondition(Condition.Unconscious) != true;

    private bool Ready() => !_busy && _current != null && CanAct(_current)
        && (_current.Actions?.TotalActionsRemaining ?? 0) > 0;

    private void SetMode(PlayerTurnMode mode)
    {
        if (_mode == mode) return;
        _mode = mode;
        ModeChanged?.Invoke(mode);
    }

    private static readonly IReadOnlyDictionary<PF2eVec, MoveOption> EmptyOptions =
        new Dictionary<PF2eVec, MoveOption>();

    private void ClearTransient()
    {
        _exec.ForgetPreviews();
        _featDestinationChoice?.TrySetResult(null);
        _featTargetChoice?.TrySetResult(null!);
        _featDestinationChoice = null;
        _featTargetChoice = null;
        _featDestinationTiles.Clear();
        _featTargets.Clear();
        _aimed.Clear();
        _plan = null;
        _moveTiles = new();
        _strikeTargets.Clear();
        _strikeWeapon = null;
        _bombTargets.Clear();
        _pendingBombId = "";
        _spellTiles = new();
        _selectedSpellTargets.Clear();
        _spellTargetLimit = 0;
        SpellTargetsChanged?.Invoke(0, 0);
        ClearSquares();
        _skillTiles = new();
        _pendingSpellId = "";
        _pendingVariant = -1;
        _pendingSlotRank = null;
        _pendingSkillId = "";
        _skillAreaAim = false;
        ClearCornerAim();
        _delayAnchors.Clear();
        DelayAnchorsChanged?.Invoke(Array.Empty<int>());
        MoveBandsChanged?.Invoke(EmptyOptions);
        MoveHoverChanged?.Invoke(null);
        HighlightsChanged?.Invoke(Array.Empty<PF2eVec>(), HighlightKind.None);
        PathPreviewChanged?.Invoke(null);
        AttackPreviewChanged?.Invoke(null);
        AreaPreviewChanged?.Invoke(Array.Empty<PF2eVec>());
    }

    private void PublishState()
    {
        if (_current == null) return;
        ButtonStateChanged?.Invoke(ActionBarStateBuilder.Build(_exec, _current, _turnActions.View(_current), DelayReason()));
    }
}
