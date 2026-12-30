using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Rules;
using System.Threading;
using System.Threading.Tasks;
using Ungilded.Data;
using PF2e;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.AI;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.TurnManagement;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Owns a single tactical encounter: the grid, the shared BattleRunner, the TurnManager /
/// CombatantRegistry lifecycle, the AI and player executors, spatial-delegate + reaction wiring,
/// and the turn loop with victory checking. Plain C#; presentation subscribes via
/// <see cref="SetPresenter"/> and the turn events.
///
/// Turn loop: while the encounter is active, the current combatant either runs engine AI
/// (team 2, an ally toggled to AI, or a confused or fleeing hero) or hands control to the player (awaiting an End-Turn / AI
/// hand-off signal). After each turn <c>EncounterOutcome.Evaluate</c> decides whether to end.
/// </summary>
public sealed partial class CombatSession
{
    private enum PlayerTurnResolution { EndTurn, HandOffToAi, Delay }

    // Engine surfaces (created in Setup).
    public BattleGrid Grid { get; private set; } = null!;
    public PlayerActionExecutor PlayerActions { get; private set; } = null!;

    /// <summary>
    /// The generated battle map this encounter runs on, or null for a flat board. Read by the scene to
    /// decide whether to build terrain geometry and an elevation-aware view; the rules themselves need
    /// nothing from it, because everything they ask about elevation is already baked into
    /// <see cref="Grid"/>'s per-tile corner heights.
    /// </summary>
    public PF2e.MapGen.MapLayout? MapLayout { get; private set; }

    private BattleRunner _runner = null!;
    private EncounterRuntime? _runtime;
    private string? _mapKey;
    private TurnManager _turnManager = null!;
    private AITurnExecutor _ai = null!;

    /// <summary>
    /// Every engine global this encounter claims, in one owner. Disposed by <see cref="Teardown"/>,
    /// which is what keeps a late teardown from stripping a newer encounter's wiring.
    /// </summary>
    private EngineEncounterScope? _scope;

    private readonly List<EidolonLink> _eidolons = new();
    private readonly HashSet<ICharacter> _removed = new();
    public event Action<ICharacter>? CombatantRemoved;

    private readonly List<ICharacter> _team1 = new();
    private readonly List<ICharacter> _team2 = new();
    private readonly HashSet<ICharacter> _aiControlled = new();
    private readonly HashSet<ICharacter> _commandable = new();
    // Team 1 but not the party: they fight for free and their survival never decides the encounter.
    private readonly HashSet<ICharacter> _allies = new();
    private AllyAiRules _allyAi = AllyAiRules.Default;
    // Allies toggled to auto-use reactions (skip the prompt). Default is empty = everyone PROMPTS.
    private readonly HashSet<ICharacter> _autoReactions = new();

    /// <summary>
    /// Recall Knowledge attempts already spent this encounter, as (actor UniqueId, creature slug).
    /// RAW gives each character ONE attempt per creature per encounter; the tracking is per-SPECIES
    /// (the journal is), so studying one goblin closes the book on every goblin in the fight.
    /// An instance field on purpose — it dies with the session, which is exactly the per-encounter
    /// lifetime the rule wants (contrast the engine's static Battle Medicine tracker, reset below).
    /// </summary>
    private readonly HashSet<(int ActorId, string CreatureId)> _recallAttempts = new();

    /// <summary>From <see cref="CombatSetup.RecallAfterSuccess"/>.</summary>
    private bool _recallAfterSuccess;

    /// <summary>From <see cref="CombatSetup.FixedInitiative"/>.</summary>
    private bool _fixedInitiative;

    /// <summary>From <see cref="CombatSetup.PlayOutDownedRounds"/>.</summary>
    private bool _playOutDownedRounds;

    private TaskCompletionSource<PlayerTurnResolution>? _playerTurnTcs;
    private bool _finished;

    /// <summary>The combatant a pending Delay returns after.</summary>
    private ICharacter? _pendingDelayAnchor;

    // External presentation sink, wrapped so we can watch the shared event stream for mid-turn
    // deaths. Decisive result latched here the instant it is detected; the turn loop's gate reads it.
    private Func<BattleEvent, Task>? _presenter;
    private BattleResult _pendingResult = BattleResult.InProgress;

    // ---------------------------------------------------------------- Events
    public event Action<ICharacter>? PlayerTurnStarted;
    public event Action? PlayerTurnEnded;
    public event Action<BattleResult>? EncounterFinished;
    /// <summary>Fires whenever a new combatant's turn begins (player or AI) — for turn-order UI.</summary>
    public event Action? TurnChanged;
    /// <summary>Each battle event once the presenter has played it. Spikes read the event order.</summary>
    public event Action<BattleEvent>? EventPresented;

    /// <summary>
    /// Raised when a party-side Recall Knowledge check in THIS encounter succeeded, with the studied
    /// creature and the degree. The hosting scene forwards it to the journal; the session owns none.
    /// Failures do not fire this (they still consume the attempt).
    /// </summary>
    public event Action<ICharacter, DegreeOfSuccess>? RecallKnowledgeLearned;

    /// <summary>
    /// Interactive reaction prompt seam, set by the scene. Given a UI view model, resolve true
    /// (Use) or false (Skip) — typically by showing a modal panel and completing on click. While
    /// the returned Task is pending the entire combat pipeline is suspended (the engine awaits it
    /// through ReactionManager.PlayerReactionPolicy), including mid-enemy-turn prompts.
    /// Null (headless / no UI wired) → auto-use, preserving the old behaviour safely.
    /// </summary>
    public Func<ReactionPromptView, Task<bool>>? ReactionPromptHandler { get; set; }

    /// <summary>A creature that needs light takes one from its pack into a free hand as the fight starts, and lights it.
    /// False where another light serves the party, so an emptied hand stays empty.</summary>
    public bool DrawsPackLights { get; set; } = true;

    // ---------------------------------------------------------------- Pass-throughs
    /// <summary>The combatant whose turn it is. A creature killed during its own turn stays the
    /// current actor until that turn ends (<see cref="CurrentTurnRemoved"/>).</summary>
    public ICharacter? CurrentActor => _turnManager?.CurrentTurn?.Character;
    /// <summary>The turn being played. A creature with two heads has two in the order.</summary>
    public TurnEntry? CurrentEntry => _turnManager?.CurrentTurn;

    /// <summary>The current actor left the fight during its own turn; the turn has not ended yet.</summary>
    public bool CurrentTurnRemoved => _turnManager?.CurrentTurnRemoved == true;

    /// <summary>True from <see cref="PlayerTurnStarted"/> to <see cref="PlayerTurnEnded"/>: the
    /// player is choosing commands for the current actor.</summary>
    public bool PlayerTurnActive { get; private set; }

    /// <summary>The pause after a mid-turn death, while that turn is still current. Set by the
    /// scene; null ends the turn at once.</summary>
    public Func<Task>? RemovedTurnBeat { get; set; }
    public IReadOnlyList<TurnEntry>? TurnOrder => _turnManager?.TurnOrder;
    /// <summary>Combatants waiting out a Delay, in the order they delayed (see <see cref="TurnEntry.ReturnAfter"/>).</summary>
    public IReadOnlyList<TurnEntry>? DelayedEntries => _turnManager?.Delayed;
    private int _lastRound;
    /// <summary>The round being fought; after the fight, the round it ended in. The engine's own count goes back to 1 there.</summary>
    public int RoundNumber => _turnManager is { IsEncounterActive: true } turns ? turns.RoundNumber : _lastRound;
    public IReadOnlyList<ICharacter> Team1 => _team1;
    public IReadOnlyList<ICharacter> Team2 => _team2;
    public EnemyLetters Letters { get; } = new();

    /// <summary>From <see cref="CombatSetup.ArtNames"/>.</summary>
    public IReadOnlyDictionary<ICharacter, string> ArtNames => _artNames;

    private Dictionary<ICharacter, string> _artNames = new();

    /// <summary>One who joins later wears the sprite of the creature <paramref name="art"/>. Empty: its own.</summary>
    public void Dress(ICharacter unit, string art)
    {
        if (art.Length > 0) _artNames[unit] = art;
    }

    // ---------------------------------------------------------------- Setup / teardown

    /// <summary>Deployment corrections from <see cref="CombatSetup.Normalize"/> (empty when legal).</summary>
    public IReadOnlyList<string> SetupCorrections { get; private set; } = Array.Empty<string>();

    /// <param name="knowledge">The journal that masks unrevealed creature fields; null leaves them known.</param>
    /// <param name="tutorial">Tutorial control hooks; null runs normal combat.</param>
    public void Setup(CombatSetup setup, ICreatureKnowledgeProvider? knowledge = null,
        Ungilded.Tutorial.TutorialHooks? tutorial = null)
    {
        if (_runtime != null) throw new InvalidOperationException("Create a new CombatSession for each encounter.");
        Tutorial = tutorial;
        _knowledge = knowledge;
        // The scope owns the runtime and everything wired on it. SetupCore subscribes the session
        // step by step, so a throw partway leaves some of it wired. Teardown checks each step for null
        // or identity, so it unwinds a half-built session and disposes the scope; then the fault surfaces.
        try
        {
            SetupCore(setup);
        }
        catch
        {
            Teardown();
            throw;
        }
    }

    /// <summary>The hazards of the room, or null when it has none.</summary>
    public PF2e.Hazards.EncounterHazards? Hazards { get; private set; }

    private void SetupCore(CombatSetup setup)
    {
        _mapKey = setup.MapKey;
        // Self-heal out-of-bounds/stacked anchors BEFORE placement; the scene surfaces these
        // loudly so data/board mismatches never silently render units off the visible board.
        SetupCorrections = setup.Normalize();

        // The single grid swap point. A generated layout brings per-tile roles, corner heights, cover
        // flags and climb DCs with it (MapLayoutGridBuilder), which is all the engine's movement,
        // forced-movement and fall handling needs to become terrain-aware — no rule code changes here.
        MapLayout = setup.Layout;
        Grid = setup.Layout != null
            ? PF2e.MapGen.MapLayoutGridBuilder.Build(setup.Layout)
            : BattleGrid.CreateFlat(setup.GridWidth, setup.GridHeight);
        Grid.IsFilthy = setup.BiomeId == Content.SewerBoard.BiomeId;
        Grid.IsUnderground = Grid.IsFilthy || setup.BiomeId == Data.RoomThemes.Cave.BiomeId || setup.BiomeId == Data.RoomThemes.Crypt.BiomeId
            || setup.BiomeId == Data.RoomThemes.Tomb.BiomeId || setup.BiomeId == Data.FarmThemes.Cellar.BiomeId;
        foreach (var item in setup.ThrowableObjects) Grid.GetTile(item.Position)?.ThrowableObjects.Add(item);
        // A brazier fills its square for movement. Its tile stays flat floor with no cover flag, so
        // lines of sight and effect pass over it (GridSpatialRules, AreaLineOfEffect).
        foreach (var at in setup.Braziers)
            if (Grid.GetTile(at) is { } tile) tile.Inaccessible = true;

        // The scope owns this encounter's runtime: turn manager, registry, grid and spatial delegates,
        // the reaction manager and its two policies, forced movement and Step validation. Player-team members (not toggled to
        // AI) count as "player controlled" for reactions; the policy prompts through the
        // scene-supplied handler unless the ally is toggled to auto-reactions.
        _allyAi = setup.AllyAi;
        _scope = new EngineEncounterScope(
            Grid, IsPlayerControlled, DecidePlayerReaction, ValidateStepDestination, ShapeAiProfile,
            movementGate: Tutorial != null ? TutorialMovementGate : null, knowledge: _knowledge);
        _runtime = _scope.Runtime;
        Hazards = PF2e.Hazards.EncounterHazards.Place(_runtime, Grid, setup.Hazards.Select(site => site.Hazard));
        _runtime.Choices.UtilityCastsInEncounter = hero => hero.TeamId == 1;
        using var binding = _runtime.Enter();
        if (setup.RngSeed.HasValue) _runtime.Random.Seed(setup.RngSeed.Value);
        _runner = new BattleRunner(_runtime);
        _turnManager = _scope.Turns;
        _runtime.Events.StrikeResolved += OnStrikeResolved;
        _runtime.Events.CombatantJoined += OnCombatantJoined;

        _ai = new AITurnExecutor(_runner, Grid) { ShouldStop = AiPlanStopped };
        PlayerActions = new PlayerActionExecutor(_runner, Grid, PresetSpells.Get);
        SubscribeChoices(_runtime.Choices);
        PlayerActions.ActionStarting = OnPlayerActionStarting;
        PlayerActions.ActionFinished = OnPlayerActionFinishedAsync;
        PlayerActions.HasRecallAttempted = HasRecallAttempted;
        _recallAfterSuccess = setup.RecallAfterSuccess;
        PlayerActions.NoRecallKnowledge = setup.NoRecallKnowledge;
        _fixedInitiative = setup.FixedInitiative;
        _playOutDownedRounds = setup.PlayOutDownedRounds;
        _runtime.DiseasesThatLastDays = setup.DiseasesThatLastDays;
        _runtime.LightsCanGoOut = setup.LightsCanGoOut;
        _runtime.TeamSparedWhenDown = 1;
        WireRecallKnowledge();

        foreach (var (unit, pos) in setup.Party)
        {
            Grid.PlaceCreature(unit, pos);
            _team1.Add(unit);
            if (setup.Control.CanCommand(unit.Id)) _commandable.Add(unit);
            else _aiControlled.Add(unit);
        }
        foreach (var (unit, pos) in setup.Allies)
        {
            Grid.PlaceCreature(unit, pos);
            _team1.Add(unit);
            _allies.Add(unit);
            _aiControlled.Add(unit);
        }
        foreach (var (unit, pos) in setup.Enemies)
        {
            Grid.PlaceCreature(unit, pos);
            _team2.Add(unit);
        }
        Letters.Assign(_team2);
        _artNames = setup.ArtNames;

        foreach (var summoner in _team1.OfType<PF2eCharacter>().Where(c => WayfarerFeature.Find(c)?.Class == "Summoner").ToArray())
        {
            var link = new EidolonLink(summoner, Grid, _runner);
            _scope.SharedHealth.Register(link);
            _eidolons.Add(link); _team1.Add(link.Eidolon); _allies.Add(link.Eidolon);
            link.Unmanifested += OnEidolonUnmanifested;
            link.Manifested += OnEidolonManifested;
        }
        PlaceFamiliars();
        SeatRiders(setup);
        if (setup.EnemiesLurk)
            foreach (var foe in _team2) LurkRules.Begin(foe, Grid);
        // Ordering trap: components must be subscribed to the TurnManager (which now exists) so
        // shield auto-lower and condition/cooldown ticking fire on turn boundaries.
        foreach (var c in _team1) if (!IsCompanionToken(c)) SubscribeCharacter(c);
        foreach (var c in _team2) SubscribeCharacter(c);
        // After the summoners, so the shared pool's events name the summoner.
        foreach (var link in _eidolons) _runner.Watch(link.Eidolon);
        FeatEncounter.Prepare(_team1);
        StartTutorialWatch();

        _lastRound = 1;
        _turnManager.OnRoundStart += NoteRound;
        _turnManager.OnTurnStart += HandleTurnStart;
        // Regaining actions is the last step of starting a turn: the turn shows once it is done.
        _turnManager.OnActionsRegained += HandleActionsRegained;
        // A delayer coming back resumes rather than starts, so the engine raises this instead.
        _turnManager.OnTurnResumed += HandleTurnResumed;

        // Future hook: round-scoped buff ticking (consumable elixirs) subscribed OnRoundEnd here in bulwark.
    }

    // ---------------------------------------------------------------- Recall Knowledge

    /// <summary>True when this actor has already spent their Recall Knowledge attempt on this
    /// species during this encounter (the executor filters those foes out of the target set).</summary>
    public bool HasRecallAttempted(int actorId, string creatureId)
        => !string.IsNullOrEmpty(creatureId) && _recallAttempts.Contains((actorId, creatureId));

    /// <summary>Record an actor's spent attempt against a species. Idempotent.</summary>
    private void MarkRecallAttempted(int actorId, string creatureId)
    {
        if (!string.IsNullOrEmpty(creatureId))
            _recallAttempts.Add((actorId, creatureId));
    }

    /// <summary>Subscribe the runtime's Recall Knowledge resolution event; <see cref="Teardown"/> undoes it.</summary>
    private void WireRecallKnowledge()
        => _runtime!.Events.KnowledgeResolved += OnKnowledgeResolved;

    /// <summary>
    /// One resolved Recall Knowledge. The ATTEMPT is spent on every degree — a failed check still
    /// burns this actor's shot at this species for the fight — while only Success / Critical Success
    /// teaches the party anything, which is what the journal event carries out.
    /// </summary>
    private void OnKnowledgeResolved(ICharacter actor, ICharacter target, DegreeOfSuccess degree)
    {
        // Only this session's combatants count.
        if (actor == null || (!_team1.Contains(actor) && !_team2.Contains(actor)))
            return;

        string? creatureId = target?.CreatureStats?.KnowledgeId;
        if (string.IsNullOrEmpty(creatureId))
            return;

        bool learned = degree is DegreeOfSuccess.Success or DegreeOfSuccess.CriticalSuccess;
        if (!learned || !_recallAfterSuccess) MarkRecallAttempted(actor.UniqueId, creatureId!);

        // The reveal waits until the check's roll has played (QueueReveal).
        if (actor.TeamId == 1 && learned)
            QueueReveal(actor, target!, degree);
    }

    public void SetPresenter(Func<BattleEvent, Task> presenter)
    {
        _presenter = presenter;
        _runner.SetPresenter(OnBattleEvent);
    }

    /// <summary>The engine's victory rule: allies outside the party do not count for the loss,
    /// and a combatant that left the fight counts for neither side. Sides come from each creature's
    /// current team, so a foe that changed sides (a Bind Undead minion) no longer holds the fight open.</summary>
    internal BattleResult EvaluateEncounter()
    {
        var everyone = _team1.Concat(_team2).ToList();
        var result = PF2e.Core.EncounterOutcome.Evaluate(
            everyone.Where(c => c.TeamId == 1), everyone.Where(c => c.TeamId != 1),
            IsPartyMember, IsRemovedCombatant);
        return _playOutDownedRounds ? PlayOutDowned(result, everyone) : result;
    }

    // ---------------------------------------------------------------- Turn loop

    /// <summary>
    /// Runs the encounter to completion or cancellation. The optional scene token cancels the
    /// encounter's owned lifetime; Teardown also cancels it before releasing engine services.
    /// Guarded presenter and tutorial waits stop even when a callback ignores cancellation.
    /// Cancellation exits without a result. Other loop faults are logged and finish as a loss
    /// only while this encounter still owns an active lifetime.
    /// </summary>
    public async Task RunAsync(CancellationToken cancellationToken = default)
    {
        try
        {
            var runtime = _runtime ?? throw new InvalidOperationException("Set up the encounter before running it.");
            using var binding = runtime.Enter();
            using var registration = cancellationToken.Register(runtime.Cancel);
            await runtime.Lifetime.RunAsync(() => RunCoreAsync(runtime.Cancellation));
        }
        catch (OperationCanceledException) { }
    }

    private async Task RunCoreAsync(CancellationToken cancellationToken)
    {
        _readyHostLoopActive = true;
        try
        {
            var all = new List<ICharacter>(_team1.Count + _team2.Count);
            all.AddRange(_team1);
            all.AddRange(_team2);
            all.RemoveAll(c => _removed.Contains(c) || IsCompanionToken(c));

            // Between fights there is time to reload.
            foreach (var hero in all.Where(actor => actor.CreatureStats == null)) hero.Equipment?.ResetAllWeaponLoadState();
            await _runner.Emit(BattleEventType.EncounterStarted);
            cancellationToken.ThrowIfCancellationRequested();
            foreach (var disguised in all.Where(actor => PF2e.Utilities.DisguiseRules.Current(actor) != null))
                foreach (var observer in all.Where(observer => observer.TeamId != disguised.TeamId))
                    await PF2e.Utilities.DisguiseRules.InteractAsync(disguised, observer);
            // Eidolons have no initiative entry; they are registered before the first turn starts,
            // so the turn-start reconcile does not take them off the board.
            var companions = _eidolons.Select(e => (ICharacter)e.Eidolon).ToList();
            companions.AddRange(JoinFamiliars());
            companions.AddRange(JoinMounts());
            if (_fixedInitiative) EncounterCompanions.StartEncounterWithFixedOrder(_turnManager, all, companions);
            else
            {
                await WayfarerFeature.WarnAsync(_runtime!, _team1);
                var warnings = await PF2e.Utilities.ScoutWarningRules.ChooseAsync(all);
                await PF2e.Utilities.RageEntryRules.PrepareQuickTemperedAsync(all);
                cancellationToken.ThrowIfCancellationRequested();
                EncounterCompanions.StartEncounter(_turnManager, all, companions, warnings);
            }
            // Spell effects, lasting spells and zones carried in from an earlier encounter join this turn order.
            PF2e.Spellcasting.Effects.SpellDurations.OnEncounterStart(_turnManager, _runtime, _mapKey);
            // Carried spell lights (Light on a creature) join this board's lighting; lights left on a square end.
            if (Lighting is { } lighting) PF2e.Spellcasting.Zones.Light.SpellLights.Rejoin(lighting, all.Concat(companions));
            // Held torches and lanterns shed from their holders; a creature that needs light lights its own.
            if (Lighting is { } carried) PF2e.Utilities.CarriedLights.Register(carried, all.Concat(companions), DrawsPackLights);

            Hazards?.Begin();

            while (_turnManager.IsEncounterActive && !_finished)
            {
                // Cooperative cancellation point between turns (scene exit). Throwing here unwinds to
                // the OperationCanceledException handler below — no victory flow, no freed-node touches.
                cancellationToken.ThrowIfCancellationRequested();

                var current = _turnManager.CurrentTurn?.Character;
                if (current == null) break;

                // A ridden mount with its own initiative entry acts on its rider's turn, so its entry passes.
                if (PF2e.Mounted.MountedRules.KeepsOwnTurn(current))
                {
                    if (await EndTurnAsync(cancellationToken)) return;
                    continue;
                }

                await _runner.Emit(BattleEventType.TurnStarted, source: current);

                // A dying character's recovery check ran at StartTurn (DyingSystem.OnTurnStart) and called
                // TurnManager.RequestEndTurn — dying creatures can't act. Skip the turn body (mirrors
                // BattleSimulator.RunEncounter). StartTurn clears the flag for the next character.
                // With PlayOutDownedRounds an unconscious creature's turn passes the same way, with no input.
                if (_turnManager.EndTurnRequested || PassesUnconsciousTurn(current))
                {
                    await RemovedTurnPause();
                    await _runner.Emit(BattleEventType.TurnEnded, source: current);
                    if (await EndIfDecided(cancellationToken) || await EndTurnAsync(cancellationToken))
                        return;
                    continue;
                }

                await TutorialTurnStarted(current, cancellationToken);

                if (Tutorial?.AutoPassLine(current) is { } passLine)
                {
                    NarrationLogged?.Invoke(current, passLine);
                }
                else if (CommandedByPlayer(current))
                {
                    var resolution = await RunHeroTurn(current, cancellationToken);
                    // A Delay hands the order to the engine, which starts the next turn itself.
                    if (resolution == PlayerTurnResolution.Delay
                        && _pendingResult == BattleResult.InProgress
                        && await TryDelay(current))
                        continue;
                }
                else if (Tutorial?.ScriptFor(current, RoundNumber) is { } script)
                {
                    await RunScriptedTurn(current, script, cancellationToken);
                }
                else if (IsAutobattling(current))
                {
                    await RunHeroTurn(current, cancellationToken);
                }
                else
                {
                    await RunAiTurn(current);
                }

                await RemovedTurnPause();
                await _runner.Emit(BattleEventType.TurnEnded, source: current);

                if (await EndIfDecided(cancellationToken))
                    return;

                // Ends a turn whose creature died mid-turn too: its end-of-turn effects run, then the
                // next initiative entry starts.
                if (await EndTurnAsync(cancellationToken))
                    return;
            }

            if (!_finished)
                Finish(EvaluateEncounter());
        }
        catch (OperationCanceledException)
        {
            // Scene torn down mid-encounter (pacing delay / tween wait / boundary check observed the
            // token). Teardown — run from _ExitTree alongside the cancel — owns cleanup; the loop just
            // stops. Deliberately NO Finish: the scene is gone, EncounterFinished must not fire.
        }
        catch (Exception e)
        {
            // Without this, a bug in AI planning or an Emit chain vanishes into this unobserved Task and
            // combat soft-locks with no result / no EncounterFinished / no log. Log through the engine
            // sink (plain C# — no GD.* here) and route to a defeat/abort finish so the encounter still
            // ends and the owning scene routes out. Guarded by _finished so a fault raised during the
            // end-of-encounter flow itself is a harmless no-op.
            Log.Error($"[CombatSession] Encounter loop faulted, aborting encounter: {e}");
            if (!_finished && !cancellationToken.IsCancellationRequested)
                Finish(BattleResult.Team2Wins);
        }
        finally { _readyHostLoopActive = false; }
    }

    /// <summary>The current actor died mid-turn: hold its turn for the scene's beat, unless the
    /// death decided the encounter.</summary>
    private async Task RemovedTurnPause()
    {
        if (!_turnManager.CurrentTurnRemoved || RemovedTurnBeat == null) return;
        if (_pendingResult != BattleResult.InProgress || EvaluateEncounter() != BattleResult.InProgress) return;
        await AwaitEncounter(RemovedTurnBeat);
    }

    /// <summary>
    /// The player Delayed as their turn began: announce it, then let the engine pull them out of
    /// the order and start the next turn. False when the engine refuses (the chosen anchor is no
    /// longer an anchor); the turn then ends normally.
    /// </summary>
    private async Task<bool> TryDelay(ICharacter current)
    {
        var anchor = _pendingDelayAnchor;
        _pendingDelayAnchor = null;
        if (anchor == null || DelayBlockedReason(current) != null) return false;
        if (!_turnManager.GetDelayAnchors().Contains(anchor)) return false;

        await _runner.Emit(BattleEventType.TurnDelayed, source: current, target: anchor);
        return _turnManager.DelayCurrentTurn(anchor);
    }

    private async Task<PlayerTurnResolution> RunPlayerTurn(ICharacter current, CancellationToken cancellationToken)
    {
        // Async continuations so a mid-turn CreatureDied (which completes this from inside an Emit
        // call) doesn't reentrantly unwind the turn loop within that Emit's call stack.
        _playerTurnTcs = new TaskCompletionSource<PlayerTurnResolution>(
            TaskCreationOptions.RunContinuationsAsynchronously);
        PlayerTurnActive = true;
        try
        {
            PlayerTurnStarted?.Invoke(current);
            var completion = _playerTurnTcs.Task;
            var resolution = await _runtime!.Lifetime.AwaitAsync(() => completion);
            cancellationToken.ThrowIfCancellationRequested();
            _playerTurnTcs = null;
            PlayerTurnActive = false;
            PlayerTurnEnded?.Invoke();
            cancellationToken.ThrowIfCancellationRequested();
            return resolution;
        }
        finally
        {
            _playerTurnTcs = null;
            PlayerTurnActive = false;
        }
    }

    private Task AwaitEncounter(Func<Task> callback)
        => _runtime != null ? _runtime.Lifetime.AwaitAsync(callback) : callback();

    // ---------------------------------------------------------------- Player intents

    /// <summary>True while the player chooses this creature's actions: a party member left to the player that
    /// is neither confused nor fleeing (<see cref="RunHeroTurn"/>).</summary>
    public bool IsPlayerControlled(ICharacter character)
        => CommandedByPlayer(character) && !EnginePlays(character);

    public bool IsAiToggled(ICharacter character) => _aiControlled.Contains(character);

    public bool CanCommand(ICharacter character) => _commandable.Contains(character);

    /// <summary>A team-1 combatant outside the party. Never handed to the player.</summary>
    public bool IsAlly(ICharacter character) => _allies.Contains(character);

    /// <summary>Guests use the cautious profile. Party members keep their class AI profiles.</summary>
    private AIProfile ShapeAiProfile(ICharacter character, AIProfile resolved)
        => _allies.Contains(character) ? _allyAi.Apply(resolved) : resolved;

    public void SetAiToggle(ICharacter character, bool aiControlled)
    {
        if (!aiControlled && !_commandable.Contains(character)) return;
        if (aiControlled) _aiControlled.Add(character);
        else _aiControlled.Remove(character);

        // The hero's own turn hands off now, or when the action under way ends.
        HandOffToAiIfDue();
        AutobattleChanged?.Invoke();
    }

    public void RequestEndPlayerTurn()
        => _playerTurnTcs?.TrySetResult(PlayerTurnResolution.EndTurn);

    /// <summary>
    /// Delay the parked player turn until after <paramref name="actAfter"/>'s turn. The choice is
    /// final. "Before any action" is the controller's rule.
    /// </summary>
    public void RequestDelay(ICharacter actAfter)
    {
        _pendingDelayAnchor = actAfter;
        _playerTurnTcs?.TrySetResult(PlayerTurnResolution.Delay);
    }

    public const string ResumedTurnReason = "A resumed turn cannot Delay again";
    public const string ActedThisTurnReason = "Delay must be the first thing you do this turn";

    /// <summary>Why the current actor cannot Delay right now, or null when they can.</summary>
    public string? DelayBlockedReason(ICharacter character)
    {
        if (_turnManager == null) return "Not this combatant's turn";
        if (ReferenceEquals(character, _resumedActor)) return ResumedTurnReason;
        if (ReferenceEquals(character, _aiActedTurn)) return ActedThisTurnReason;
        return _turnManager.CanDelay(character, out string reason) ? null : reason;
    }

    /// <summary>Living combatants a Delay may return after, in acting order: the rest of this round,
    /// then next round up to the actor's own slot.</summary>
    public IReadOnlyList<ICharacter> GetDelayAnchors()
        => _turnManager?.GetDelayAnchors() ?? new List<ICharacter>();

    public bool IsDelayed(ICharacter character) => _turnManager?.IsDelayed(character) == true;

    // ---------------------------------------------------------------- Reaction prompts

    /// <summary>True when this ally auto-uses reactions (no prompt). Default false = prompt.</summary>
    public bool IsAutoReactions(ICharacter character) => _autoReactions.Contains(character);

    public void SetAutoReactions(ICharacter character, bool autoUse)
    {
        if (autoUse) _autoReactions.Add(character);
        else _autoReactions.Remove(character);
    }

    /// <summary>
    /// The engine's PlayerReactionPolicy. Runs for player-controlled reactors only (AI-toggled
    /// allies and enemies use the feature's AI decision inside ReactionManager). Auto-toggled
    /// allies — or a session with no UI handler — auto-use, matching the pre-prompt behaviour.
    /// Otherwise the handler shows a modal prompt; combat stays suspended on this Task, even when
    /// the trigger is inside an ENEMY's turn (goblin strike → Shield Block offer).
    /// </summary>
    private Task<bool> DecidePlayerReaction(ReactionPromptContext ctx)
    {
        if (ReactionPromptHandler == null || _autoReactions.Contains(ctx.Reactor))
            return Task.FromResult(true);

        return ReactionPromptHandler(ReactionPromptBuilder.Build(ctx));
    }

    private async Task RunAiTurn(ICharacter actor)
    {
        // The engine's Confused and Fleeing plans keep to the actions those conditions allow; the class and feat scripts do not.
        if (!EnginePlays(actor)) await AwaitEncounter(() => ClassAi.Act(actor,PlayerActions,AiPlanStopped));
        _runtime?.Lifetime.ThrowIfCancellationRequested();
        if (!AiPlanStopped() && actor.Health.IsAlive && actor.Actions.TotalActionsRemaining>0 && !_turnManager.EndTurnRequested) await _ai.ExecuteTurn(actor);
    }

    // ---------------------------------------------------------------- Helpers

    /// <summary>The actor whose delayed turn resumed. The resumed turn is the same turn, so it cannot Delay again.</summary>
    private ICharacter? _resumedActor;

    private void HandleTurnStart(ICharacter character)
    {
        if (_readiedTurnEndOwner != character) _readiedTurnEndOwner = null;
        _resumedActor = null;
        _aiActedTurn = null;
        ReconcileOccupancy();
    }

    private void HandleActionsRegained(ICharacter character) => TurnChanged?.Invoke();

    private void HandleTurnResumed(ICharacter character)
    {
        ReconcileOccupancy();
        _resumedActor = character;
        TurnChanged?.Invoke();
    }

    /// <summary>Retire a despawned combatant from every encounter surface. Death calls this
    /// synchronously, before another action can query its former footprint.</summary>
    public void RemoveCombatant(ICharacter character)
    {
        if (!_team1.Contains(character) && !_team2.Contains(character)) return;
        if (!_removed.Add(character)) return;
        Grid.RemoveCreature(character);
        bool wasCurrent = ReferenceEquals(CurrentActor, character);
        _turnManager.RemoveCombatant(character);
        _scope?.Registry.Unregister(character);
        CombatantRemoved?.Invoke(character);
        if (wasCurrent) _playerTurnTcs?.TrySetResult(PlayerTurnResolution.EndTurn);
    }

    /// <summary>Catch silent deaths and removals made directly through the engine registry.
    /// Before initiative starts, the registry has not been populated yet.</summary>
    public void ReconcileOccupancy()
    {
        if (_scope == null) return;
        var registered = new HashSet<ICharacter>(_scope.Registry.All);
        foreach (var c in _team1) Reconcile(c);
        foreach (var c in _team2) Reconcile(c);
        void Reconcile(ICharacter c)
        {
            if (c.Health?.IsDead == true || (_turnManager.IsEncounterActive && !registered.Contains(c)))
                RemoveCombatant(c);
        }
    }

    private void NoteRound(int round) => _lastRound = round;

    private void Finish(BattleResult result)
    {
        if (_finished || _runtime?.Cancellation.IsCancellationRequested == true) return;
        _finished = true;
        _scope?.ReleaseDiceOverrides();
        // Each round is 6 seconds of burn time for the lights that stayed on.
        var burned = TimeSpan.FromSeconds(6 * Math.Max(1, RoundNumber));
        foreach (var c in _team1.Concat(_team2)) PF2e.Utilities.CarriedLights.Burn(c, burned);
        EncounterFinished?.Invoke(result);
    }

    /// <summary>Engine hook for StepAction. The rule itself lives on the executor, so the action bar's
    /// step tiles and the engine's own validation can never disagree.</summary>
    private string? ValidateStepDestination(ICharacter actor, PF2eVec dest)
        => PlayerActions.StepBlockedReason(actor, dest);

    private readonly Dictionary<ICharacter, IDisposable> _classBindings = new();

    private readonly Dictionary<ICharacter, IDisposable> _featBindings = new();

    private void SubscribeCharacter(ICharacter c)
    {
        _featBindings[c] = FeatEncounter.Bind(c,_turnManager);
        _classBindings[c] = Ungilded.Rules.WayfarerFeature.Bind(c, _turnManager);
        if (c.Health != null) c.Health.OnDeath += RemoveCombatant;
        _runner.Watch(c);
        c.Health?.SubscribeToTurnEvents(_turnManager);
        c.Equipment?.Shield?.SubscribeToTurnEvents(_turnManager);
        c.Conditions?.SubscribeToTurnEvents(_turnManager);
        c.CooldownTracker?.SubscribeToTurnEvents(_turnManager);
        // Dying PCs make their recovery check at turn start via the DyingSystem's OnTurnStart hook;
        // it then calls TurnManager.RequestEndTurn (dying creatures can't act) — RunAsync honors that.
        c.Health?.DyingSystem?.SubscribeToTurnEvents(_turnManager);
    }

    private Task<PF2eVec?> RequestFighterFeatDestination(ICharacter actor, ICharacter target,
        IReadOnlyList<PF2eVec> destinations)
    {
        if (destinations.Count == 0) return Task.FromResult<PF2eVec?>(null);
        if (!IsPlayerControlled(actor)) return Task.FromResult<PF2eVec?>(destinations[0]);
        var chooser = PlayerActions?.ForcedMovementDestinationChooser;
        return chooser != null ? NoteStrikeDestination(actor, target, chooser(actor, target, destinations)) : Task.FromResult<PF2eVec?>(null);
    }

    /// <summary>A destination picked toward the running command's target is the square its Strike comes from.</summary>
    private async Task<PF2eVec?> NoteStrikeDestination(ICharacter actor, ICharacter target, Task<PF2eVec?> choice)
    {
        var picked = await choice;
        if (PlayerActions?.Skills.Choosing is { } running && ReferenceEquals(running.Actor, actor)
            && target != null && ReferenceEquals(running.Target, target) && running.Destination == null)
            running.Destination = picked;
        return picked;
    }

    private Task<ICharacter> RequestFighterFeatTarget(ICharacter actor, IReadOnlyList<ICharacter> targets)
    {
        if (targets.Count == 0) return Task.FromResult<ICharacter>(null!);
        if (!IsPlayerControlled(actor)) return Task.FromResult(targets[0]);
        var chooser = PlayerActions?.FighterFeatTargetChooser;
        return chooser != null ? NoteStrikeTarget(actor, chooser(actor, targets)) : Task.FromResult<ICharacter>(null!);
    }

    /// <summary>A target picked during a self-targeted command (Barreling Charge) is its Strike's target.</summary>
    private async Task<ICharacter> NoteStrikeTarget(ICharacter actor, Task<ICharacter> choice)
    {
        var picked = await choice;
        if (PlayerActions?.Skills.Choosing is { Target: null } running && ReferenceEquals(running.Actor, actor))
            running.Target = picked;
        return picked;
    }

    private Task<bool> DecideBladeBrake(ICharacter owner, ICharacter source, int distanceFeet)
    {
        if (!IsPlayerControlled(owner) || _autoReactions.Contains(owner) || ReactionPromptHandler == null)
            return Task.FromResult(true);

        var prompt = new ReactionPromptView
        {
            ReactorName = owner.Name,
            ReactorId = owner.UniqueId,
            SourceId = source?.UniqueId,
            ReactionName = "Blade Brake",
            Title = "Use Blade Brake?",
            AcceptLabel = "Brace",
            Trigger = $"{source?.Name ?? "A creature"} would move you {distanceFeet} feet.",
            Description = distanceFeet >= 20
                ? "Move only 5 feet instead."
                : "Do not move.",
        };
        return ReactionPromptHandler(prompt);
    }

}
