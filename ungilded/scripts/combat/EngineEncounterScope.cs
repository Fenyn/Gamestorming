using System;
using System.Threading;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.AI;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.TurnManagement;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Owns the encounter runtime, spatial providers, reaction subscriptions, world references,
/// planning services, spell zones and the runtime's movement policy (forced-movement grid,
/// push-rider routing and Step validation). The constructor remembers each service it wired.
///
/// Code that drives a scope enters its runtime, and code outside never sees it, so any number of
/// scopes can run at once. Construction rolls back partial setup on failure.
/// Disposal cancels this scope's awaited reaction policies and movement gates before it releases
/// the services. The runtime also owns session execution and guarded presenter waits. Callbacks
/// that start other work must observe Cancellation themselves; disposal cannot forcibly stop
/// arbitrary callback code.
/// </summary>
public sealed class EngineEncounterScope : IDisposable
{
    /// <summary>This encounter's turn manager.</summary>
    public TurnManager Turns { get; }

    /// <summary>This encounter's combatant registry.</summary>
    public CombatantRegistry Registry { get; }

    /// <summary>This encounter's reaction manager, already subscribed to the reaction events.</summary>
    public ReactionManager Reactions { get; }
    public SpellExposure SpellExposure { get; }
    public SharedHealthEffects SharedHealth { get; }
    public EncounterRuntime Runtime { get; } = new();
    public CancellationToken Cancellation => _cancellation;

    /// <summary>This encounter's spell zones. The board draws them.</summary>
    public SpellZoneBridge SpellZones { get; }

    private readonly BattleGrid _grid;
    private readonly IDisposable? _spatial;
    private readonly IDisposable? _counteractRiders;
    private readonly CancellationToken _cancellation;
    private readonly Func<ICharacter, bool> _isPlayerControlled;
    private readonly Func<ReactionPromptContext, Task<bool>> _reactionPolicy;
    private readonly Func<ICharacter, PF2eVec, string?> _validateStep;
    private readonly Func<ICharacter, AIProfile, AIProfile>? _aiProfile;
    private readonly ReactionEvents.MovementReactionHandler? _movementGate;
    private readonly ICreatureKnowledgeProvider? _knowledge;

    /// <summary>The spatial query object this scope installed for the planner.</summary>
    public ICombatQueries CombatQueries { get; }

    // Grid delegates: BattleGrid.WireDelegates builds closures over the grid internally, so the scope
    // reads back what it installed instead of building them itself.
    private readonly Func<PF2eVec, int> _tileElevation;
    private readonly Func<ICharacter, int> _characterAltitude;
    private readonly Func<PF2eVec, int> _movementCost;
    private readonly Func<PF2eVec, bool> _blockedByZone;
    private readonly Func<PF2eVec, int> _concealmentDc;
    private readonly Func<PF2eVec, int> _balanceDc;

    private bool _disposed;
    private readonly IDisposable _detection;

    /// <param name="grid">The encounter's grid. The runtime's tile, spatial and forced-movement services point at it.</param>
    /// <param name="isPlayerControlled">Reaction ownership test (ReactionManager.IsPlayerControlled).</param>
    /// <param name="reactionPolicy">Player reaction decision (ReactionManager.PlayerReactionPolicy).</param>
    /// <param name="validateStep">Step destination legality (StepAction.ValidateDestination).</param>
    /// <param name="aiProfile">Per-actor AI profile shaping (AIContextBuilder.ProfileOverride).</param>
    /// <param name="movementGate">Awaited at every tile exit of a Stride BEFORE the movement
    /// reactions, so a tutorial can hold an enemy mid-stride ahead of the Reactive Strike prompt.</param>
    /// <param name="knowledge">The journal that masks unrevealed creature fields
    /// (the runtime's World.Knowledge). Null leaves every field known.</param>
    public EngineEncounterScope(
        BattleGrid grid,
        Func<ICharacter, bool> isPlayerControlled,
        Func<ReactionPromptContext, Task<bool>> reactionPolicy,
        Func<ICharacter, PF2eVec, string?> validateStep,
        Func<ICharacter, AIProfile, AIProfile>? aiProfile = null,
        Func<BeforeMoveEventArgs, Task>? movementGate = null,
        ICreatureKnowledgeProvider? knowledge = null)
        : this(grid, isPlayerControlled, reactionPolicy, validateStep, aiProfile, movementGate,
            knowledge, SpatialDelegates.Wire) { }

    // The adapter seam also lets lifecycle checks fail after grid wiring and verify rollback.
    internal EngineEncounterScope(BattleGrid grid, Func<ICharacter, bool> isPlayerControlled,
        Func<ReactionPromptContext, Task<bool>> reactionPolicy,
        Func<ICharacter, PF2eVec, string?> validateStep,
        Func<ICharacter, AIProfile, AIProfile>? aiProfile, Func<BeforeMoveEventArgs, Task>? movementGate,
        ICreatureKnowledgeProvider? knowledge, Func<BattleGrid, EncounterSpatial, CombatantRegistry, IDisposable> wireSpatial)
    {
        ArgumentNullException.ThrowIfNull(grid);
        ArgumentNullException.ThrowIfNull(isPlayerControlled);
        ArgumentNullException.ThrowIfNull(reactionPolicy);
        ArgumentNullException.ThrowIfNull(validateStep);
        ArgumentNullException.ThrowIfNull(wireSpatial);
        _grid = grid;
        _cancellation = Runtime.Cancellation;
        _detection = PerObserverDetection.Claim();

        try
        {
            using var binding = Runtime.Enter();
            // Delve rulings (user, 2026-09-27): combatants may react before their first turn, and a
            // Delay may return after a combatant who acts next round.
            Registry = new CombatantRegistry();
            Runtime.World.Registry = Registry;
            Turns = new TurnManager(Runtime, Registry) { ReactionsBeforeFirstTurn = true, DelayAcrossRounds = true };
            Runtime.World.Turns = Turns;

            var spatial = Runtime.Spatial;
            grid.WireDelegates(spatial);
            _tileElevation = spatial.GetTileElevation;
            _characterAltitude = spatial.GetCharacterAltitudeFeet;
            _movementCost = spatial.TileMovementCostModifier;
            _blockedByZone = spatial.TileBlockedByZone;
            _concealmentDc = spatial.TileConcealmentDC;
            _balanceDc = spatial.TileBalanceDC;

            // Reactions: a subscribed ReactionManager OWNS damage delivery (its damage handler runs
            // reactions then calls the applyDamage continuation). It replaces the old pass-through — never
            // both, or the multicast event would deliver damage twice.
            SpellExposure = new SpellExposure(Runtime);
            SharedHealth = new SharedHealthEffects(Runtime);
            // Movement reaction handlers run in subscription order, so the gate goes in first.
            if (movementGate != null)
            {
                _movementGate = args => AwaitOwned(() => movementGate(args));
                Runtime.Reactions.OnMovementReactionCheck += _movementGate;
            }
            Reactions = new ReactionManager(Runtime, Registry);
            Reactions.Subscribe();
            _isPlayerControlled = isPlayerControlled;
            Runtime.Reactions.IsPlayerControlled = _isPlayerControlled;
            _reactionPolicy = context => AwaitOwned(() => reactionPolicy(context));
            Runtime.Reactions.PlayerReactionPolicy = _reactionPolicy;

            // Forced movement (Shove push/follow, Tumble Through exit-move, push-strike riders) resolves
            // against this grid, and this runtime's policy routes push riders.
            Runtime.MovementPolicy.Grid = grid;
            Runtime.MovementPolicy.InstallForcedMovement();

            _validateStep = validateStep;
            // The engine delegate is un-annotated; the delegate legally returns null for "legal step".
            Runtime.MovementPolicy.ValidateStep = _validateStep!;

            // Who plans with which AI profile. Null leaves every actor on the engine's own resolution.
            _aiProfile = aiProfile;
            Runtime.Planning.ProfileOverride = _aiProfile;

            // Flanking and reactive-strike exposure for the planner. Without it the AI cannot tell a
            // flanking tile from any other, and walks through free swings.
            CombatQueries = new RegistryCombatQueries(Runtime, Registry);
            Runtime.Planning.CombatQueries = CombatQueries;

            _knowledge = knowledge;
            Runtime.World.Knowledge = _knowledge;
            _spatial = wireSpatial(grid, Runtime.Spatial, Registry);
            SpellZones = SpellZoneBridge.Attach(Runtime, grid);
            _counteractRiders = PF2e.Spellcasting.Counteract.CounteractRiders.Install(Runtime);
        }
        catch
        {
            Dispose();
            throw;
        }
    }

    private async Task AwaitOwned(Func<Task> start)
    {
        using var binding = Runtime.Enter();
        await Runtime.Lifetime.AwaitAsync(start);
    }

    private async Task<T> AwaitOwned<T>(Func<Task<T>> start)
    {
        using var binding = Runtime.Enter();
        return await Runtime.Lifetime.AwaitAsync(start);
    }

    /// <summary>Empty the runtime's forced-dice queues: the encounter ended and its forced rolls
    /// must not reach a later check.</summary>
    public void ReleaseDiceOverrides() => Runtime.Random.ClearAllOverrides();

    /// <summary>Release every service this scope wired. Idempotent.</summary>
    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        try { Runtime.Cancel(); }
        finally
        {
            try { ReleaseServices(); }
            finally
            {
                try { Runtime.Dispose(); }
                finally { _detection.Dispose(); }
            }
        }
    }

    private void ReleaseServices()
    {
        using var binding = Runtime.EnterForCleanup();

        SpellExposure?.Dispose();
        SharedHealth?.Dispose();
        _counteractRiders?.Dispose();
        if (_movementGate != null)
            Runtime.Reactions.OnMovementReactionCheck -= _movementGate;
        Reactions?.Unsubscribe();
        if (Turns != null) TurnEndCountdown.ClearAll(Turns);
        Runtime.MovementPolicy.UninstallForcedMovement();
        if (ReferenceEquals(Runtime.MovementPolicy.Grid, _grid))
            Runtime.MovementPolicy.Grid = null!;
        if (ReferenceEquals(Runtime.MovementPolicy.ValidateStep, _validateStep))
            Runtime.MovementPolicy.ValidateStep = null!;
        if (ReferenceEquals(Runtime.World.Turns, Turns))
            Runtime.World.Turns = null!;
        if (ReferenceEquals(Runtime.World.Registry, Registry))
            Runtime.World.Registry = null!;

        // A forced roll left over from this fight must not decide the next one.
        Runtime.Random.ClearAllOverrides();

        // A cancelled scene can leave a reaction task tracked or a strike claim open; the next
        // encounter must not await the one or match the other.
        Runtime.Cancel();
        Runtime.Events.ClearStrikeClaims();

        if (ReferenceEquals(Runtime.World.Knowledge, _knowledge))
            Runtime.World.Knowledge = null!;

        if (ReferenceEquals(Runtime.Reactions.IsPlayerControlled, _isPlayerControlled))
            Runtime.Reactions.IsPlayerControlled = null;
        if (ReferenceEquals(Runtime.Reactions.PlayerReactionPolicy, _reactionPolicy))
            Runtime.Reactions.PlayerReactionPolicy = null;

        if (ReferenceEquals(Runtime.Planning.ProfileOverride, _aiProfile))
            Runtime.Planning.ProfileOverride = null!;

        if (ReferenceEquals(Runtime.Planning.CombatQueries, CombatQueries))
            Runtime.Planning.CombatQueries = null!;

        _spatial?.Dispose();

        var spatial = Runtime.Spatial;
        if (ReferenceEquals(spatial.GetTileElevation, _tileElevation))
            spatial.GetTileElevation = null;
        if (ReferenceEquals(spatial.GetCharacterAltitudeFeet, _characterAltitude))
            spatial.GetCharacterAltitudeFeet = null;
        if (ReferenceEquals(spatial.TileMovementCostModifier, _movementCost))
            spatial.TileMovementCostModifier = null;
        if (ReferenceEquals(spatial.TileBlockedByZone, _blockedByZone))
            spatial.TileBlockedByZone = null;
        if (ReferenceEquals(spatial.TileConcealmentDC, _concealmentDc))
            spatial.TileConcealmentDC = null;
        if (ReferenceEquals(spatial.TileBalanceDC, _balanceDc))
            spatial.TileBalanceDC = null;
    }
}
