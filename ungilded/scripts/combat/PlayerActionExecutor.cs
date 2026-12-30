using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Compulsion;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Executes and previews the player actions: the core four (Stride, Step, Strike, Raise a Shield)
/// plus spells, skill/maneuver/feat actions, and consumables.
///
/// This type is a facade. It builds the collaborators once and forwards every call:
/// <see cref="Movement"/> (Stride/Step + pathfinding), <see cref="Strikes"/> (Strike, Raise a
/// Shield), <see cref="Spells"/> (the preset spell layer) and <see cref="Skills"/> (the
/// catalog-driven skill chips). New code may depend on one collaborator instead of the whole
/// surface; the facade stays for the controller, the session and the spikes.
///
/// Plain C#: the only Godot-free dependency is the engine. Consumes actions from
/// <c>ICharacter.Actions</c> so the action bar stays in sync.
/// </summary>
public sealed partial class PlayerActionExecutor
{
    private readonly MovementActions _movement;
    private readonly LayeredMovementActions _layered;
    private readonly MovementPlanner _planner;
    private readonly StrikeActions _strikes;
    private readonly SpellActions _spells;
    private readonly SkillActions _skills;
    private readonly BombActions _bombs;
    private readonly GrantedActions _granted;
    private readonly BattleGrid _grid;
    private readonly BattleRunner _runner;
    private readonly EncounterRuntime _runtime;

    /// <summary>Uses the runner's runtime.</summary>
    public PlayerActionExecutor(
        BattleRunner runner, BattleGrid grid, Func<string, SpellCastAction?> resolveSpell)
        : this(runner.Runtime, runner, grid, resolveSpell) { }

    /// <param name="runtime">The encounter this executor queries and commands. It must be the
    /// runner's runtime when the runner has one.</param>
    /// <param name="resolveSpell">Spell lookup by id, injected so this type never names a content
    /// source. Null ids and unknown ids return null.</param>
    public PlayerActionExecutor(EncounterRuntime runtime,
        BattleRunner runner, BattleGrid grid, Func<string, SpellCastAction?> resolveSpell)
    {
        ArgumentNullException.ThrowIfNull(runner);
        ArgumentNullException.ThrowIfNull(runtime);
        if (runner.Runtime != null && !ReferenceEquals(runtime, runner.Runtime))
            throw new ArgumentException("The runner belongs to another encounter runtime.", nameof(runtime));
        _grid = grid;
        _runner = runner;
        _runtime = runtime;
        Shared = new SharedSquares(grid);
        var events = new BattleEventEmitter(runner);
        _movement = new MovementActions(grid, events);
        _layered = new LayeredMovementActions(grid, events);
        _planner = new MovementPlanner(grid, _movement, _layered);
        _strikes = new StrikeActions(events, runtime, runner);
        _spells = new SpellActions(grid, events, resolveSpell) { Shared = Shared };
        _skills = new SkillActions(grid, events, _movement) { Runtime = runtime, Runner = runner, Shared = Shared };
        _bombs = new BombActions(events);
        _granted = new GrantedActions(grid, events) { Shared = Shared, ControlChanged = creature => CompanionControlChanged?.Invoke(creature) };
    }

    /// <summary>A command handed the menu to a commanded creature, or back to the turn's owner (null).</summary>
    public event Action<ICharacter?>? CompanionControlChanged;

    /// <summary>Which creature a square means when a swarm shares it.</summary>
    public SharedSquares Shared { get; }

    /// <summary>The encounter this executor belongs to.</summary>
    public EncounterRuntime Runtime => _runtime;

    /// <summary>Called before each action starts. The session marks where the action's HP delta begins.</summary>
    public Action? ActionStarting { get; set; }

    /// <summary>Awaited after each action and its flush. The session plays what the action left queued.</summary>
    public Func<Task>? ActionFinished { get; set; }
    /// <summary>The board's square pick. Feats ask it for a destination; staged casts (walls, summons,
    /// Phantasmal Treasure) ask it for their squares.</summary>
    internal Func<ICharacter, ICharacter, IReadOnlyList<PF2eVec>, Task<PF2eVec?>>? ForcedMovementDestinationChooser
    {
        get => _destinationChooser;
        set
        {
            _destinationChooser = value;
            _spells.TileChooser = value == null ? null : (actor, target, tiles) => value(actor, target!, tiles);
        }
    }
    private Func<ICharacter, ICharacter, IReadOnlyList<PF2eVec>, Task<PF2eVec?>>? _destinationChooser;
    internal Func<ICharacter, IReadOnlyList<ICharacter>, Task<ICharacter>>? FighterFeatTargetChooser { get; set; }

    /// <summary>Run an action, then play the HP changes and deaths its own events did not present
    /// (a Trip's damage, a fall, a crit-spec splash) before the next order.</summary>
    private Task<ActionExecutionResult> Flushed(Func<Task<ActionExecutionResult>> action)
    {
        using var binding = _runtime.Enter();
        return _runtime.Lifetime.RunAsync(() => FlushedCore(action));
    }

    private async Task<ActionExecutionResult> FlushedCore(Func<Task<ActionExecutionResult>> action)
    {
        _runtime.Lifetime.ThrowIfCancellationRequested();
        ActionStarting?.Invoke();
        try
        {
            _runtime.Lifetime.ThrowIfCancellationRequested();
            var result = await action();
            // A synchronous rule inside the action (a Jump's fall) leaves its damage prompt (Ferocity) as pending
            // work; the damage lands once the player answers, and plays with this action.
            await _runtime.Lifetime.DrainAsync();
            await _runner.FlushAsync();
            return result;
        }
        finally
        {
            if (ActionFinished != null && !_runtime.Cancellation.IsCancellationRequested)
                await _runtime.Lifetime.AwaitAsync(ActionFinished);
        }
    }

    /// <summary>Read-only queries select this executor's runtime, also after it was cancelled, so a
    /// stale query reads its own encounter and never a newer one. Selecting does not throw. The
    /// player-turn controller runs its intents through this and <see cref="Run"/>.</summary>
    public T Query<T>(Func<T> query)
    {
        using var binding = _runtime.EnterForCleanup();
        return query();
    }

    /// <summary>Synchronous work inside this executor's runtime, selected as <see cref="Query{T}"/> selects it.
    /// An action the work starts keeps the runtime through its awaits.</summary>
    public void Run(Action work)
    {
        using var binding = _runtime.EnterForCleanup();
        work();
    }

    /// <summary>The journal that masks this encounter's creatures, or null when every field shows.</summary>
    public PF2e.Data.ICreatureKnowledgeProvider? Knowledge => _runtime.World.Knowledge;

    /// <summary>Stride, Step and the pathfinding queries the UI highlights them with.</summary>
    internal MovementActions Movement => _movement;

    /// <summary>Strike, Raise a Shield and their previews.</summary>
    internal StrikeActions Strikes => _strikes;

    /// <summary>The preset spell layer: entries, targeting and casting.</summary>
    internal SpellActions Spells => _spells;

    /// <summary>The skill / maneuver / feat-action chips, driven by SkillActionCatalog.</summary>
    internal SkillActions Skills => _skills;

    public Forecast? GetSpellTargetPreview(ICharacter actor, string id, int variant, PF2eVec tile, PF2e.Vector2? point = null)
        => Query(() => _spells.GetTargetPreview(actor, id, variant, tile, point));

    /// <summary>The forecasts for the chosen creatures of a cast at several, led by <paramref name="shown"/>'s.</summary>
    public Forecast? GetSpellCreaturesPreview(ICharacter actor, string id, int variant, IReadOnlyList<ICharacter> creatures, ICharacter? shown)
        => Query(() => _spells.GetCreaturesPreview(actor, id, variant, creatures, shown));

    /// <summary>Forecasts are reused while one aim lasts; the controller drops them as the aim ends.</summary>
    internal void ForgetPreviews() => _spells.ForgetPreviews();

    public Forecast? GetAbilityTargetPreview(ICharacter actor, string id, PF2eVec tile) => Query<Forecast?>(() =>
    {
        var plan = _skills.GetSkillTargets(actor, id);
        if (!plan.Tiles.Contains(tile)) return null;
        var target = Shared.At(tile, plan.Creatures.Contains);
        var action = SkillActions.ResolveOwnedAction(actor, id);
        return target == null || action == null ? null
            : ForecastBuilder.Ability(actor, target, action, _skills.StrikeOrigin(actor, action, target));
    });

    /// <summary>The Strike forecast against <paramref name="target"/> with <paramref name="weapon"/> (null: the held one).</summary>
    public Forecast? GetStrikeForecast(ICharacter actor, ICharacter target, PF2e.Equipment.WeaponInstance? weapon = null)
        => Query(() => ForecastBuilder.Strike(this, actor, target, weapon));

    /// <summary>
    /// The forecast of the running command's Strike while a picker is open before it: from
    /// <paramref name="square"/> in a destination picker (Skirmish Strike, Stella's Stab and Snag, Underhanded
    /// Assault), or against <paramref name="target"/> in a target picker (Barreling Charge after its charge).
    /// Null when no Strike of <paramref name="actor"/>'s command is still to come.
    /// </summary>
    public Forecast? GetFeatChoicePreview(ICharacter actor, PF2eVec? square, ICharacter? target) => Query<Forecast?>(() =>
    {
        if (_skills.Choosing is not { Struck: false } choice || !ReferenceEquals(choice.Actor, actor)
            || choice.Action is not IOpeningStrike) return null;
        if (square.HasValue && (choice.Target == null || choice.Destination != null)) return null;
        if (target != null && choice.Target != null) return null;
        var foe = target ?? choice.Target;
        return foe == null ? null : ForecastBuilder.OpeningStrike(actor, foe, choice.Action, square);
    });

    // ---------------------------------------------------------------- Movement

    /// <summary>
    /// The banded smart-move plan the board shows while no action is selected: every tile the
    /// character can end on with its remaining actions, Step tiles included. See <see cref="MovePlan"/>.
    /// </summary>
    public MovePlan GetMovePlan(ICharacter character)
        => Query(() => _planner.Plan(character));

    /// <summary>Tiles reachable with a single Stride (unoccupied, creature fits).</summary>
    public HashSet<PF2eVec> GetReachableTiles(ICharacter character)
        => Query(() => _movement.GetReachableTiles(character));

    /// <summary>Adjacent tiles a Step can legally land on (unoccupied, fits).</summary>
    public HashSet<PF2eVec> GetStepTiles(ICharacter character)
        => Query(() => _movement.GetStepTiles(character));

    /// <summary>Why a Step to <paramref name="dest"/> is illegal, or null when it is legal.</summary>
    public string? StepBlockedReason(ICharacter actor, PF2eVec dest)
        => Query(() => _movement.StepBlockedReason(actor, dest));

    /// <summary>Walking on into <paramref name="to"/> costs as difficult terrain for its height or its width.</summary>
    public bool WalksAsDifficult(ICharacter actor, PF2eVec from, PF2eVec to)
        => LedgeRules.IsStepUp(_grid, from, to) || NarrowPlaces.IsNarrow(_grid, to, actor.TileWidth);

    public List<PF2eVec>? GetPathTo(ICharacter character, PF2eVec dest)
        => Query(() => _movement.GetPathTo(character, dest));

    /// <summary>Stride to <paramref name="dest"/> (1 action).</summary>
    public Task<ActionExecutionResult> ExecuteStride(ICharacter character, PF2eVec dest, bool triggersReactions = true)
        => MoveCompulsion(character) != null ? RejectedTask
            : Flushed(() => _movement.ExecuteStride(character, dest, triggersReactions));

    /// <summary>Step to an adjacent tile (1 action, no reactions).</summary>
    public Task<ActionExecutionResult> ExecuteStep(ICharacter character, PF2eVec dest)
        => MoveCompulsion(character) != null ? RejectedTask : Flushed(() => _movement.ExecuteStep(character, dest));

    /// <summary>Crawl to an adjacent tile while prone (1 action).</summary>
    public Task<ActionExecutionResult> ExecuteCrawl(ICharacter character, PF2eVec dest)
        => MoveCompulsion(character) != null ? RejectedTask : Flushed(() => _movement.ExecuteCrawl(character, dest));

    /// <summary>Why the move bands are limited ("Immobilized: cannot move", "Prone: Crawl 5 ft or
    /// Stand"), or null when the character may Stride.</summary>
    public string? MoveRestriction(ICharacter character)
        => Query(() => _movement.MoveRestriction(character));

    // ---------------------------------------------------------------- Strikes

    /// <summary>Living enemies within the character's weapon reach that no compulsion protects.</summary>
    /// <param name="weapon">The held weapon to Strike with; null for the equipped one.</param>
    public List<ICharacter> GetStrikeTargets(ICharacter character, PF2e.Equipment.WeaponInstance? weapon = null) => Query(() =>
    {
        var strike = new StrikeAction();
        return _strikes.GetStrikeTargets(character, weapon).Where(t => CompulsionRules.Restriction(character, strike, t) == null).ToList();
    });

    public AttackPreviewData? GetAttackPreview(ICharacter attacker, ICharacter target, PF2e.Equipment.WeaponInstance? weapon = null)
        => Query(() => _strikes.GetAttackPreview(attacker, target, weapon));

    /// <summary>True for an Attack entry id that Strikes with another held weapon.</summary>
    public static bool IsWeaponStrike(string id) => StrikeActions.IsWeaponStrikeId(id);

    /// <summary>The held weapon a Strike entry id names, or null.</summary>
    public PF2e.Equipment.WeaponInstance? GetStrikeWeapon(ICharacter character, string id)
        => Query(() => StrikeActions.ResolveWeapon(character, id));

    /// <summary>Current MAP the character would suffer on their next Strike (0 / -4/-5 / -8/-10).</summary>
    public int GetCurrentMap(ICharacter character)
        => Query(() => _strikes.GetCurrentMap(character));

    /// <summary>Why Raise a Shield is disabled right now, or null when it can be performed.</summary>
    public string? GetRaiseShieldDisabledReason(ICharacter character)
        => Query(() => _strikes.GetRaiseShieldDisabledReason(character));

    /// <summary>Strike a target (1 action).</summary>
    /// <param name="weapon">The held weapon to Strike with; null for the equipped one.</param>
    public Task<ActionExecutionResult> ExecuteStrike(ICharacter character, ICharacter target, PF2e.Equipment.WeaponInstance? weapon = null)
        => Query(() => CompulsionRules.Restriction(character, new StrikeAction(), target)) != null ? RejectedTask
            : Flushed(() => _strikes.ExecuteStrike(character, target, weapon));

    /// <summary>Raise a Shield (1 action). Emits a ShieldRaised battle event on success.</summary>
    public Task<ActionExecutionResult> ExecuteRaiseShield(ICharacter character)
        => ShieldCompulsion(character) != null ? RejectedTask : Flushed(() => _strikes.ExecuteRaiseShield(character));

    // ---------------------------------------------------------------- Spells

    /// <summary>Every castable spell / cost-variant for the action bar, with UI-facing text + gating.</summary>
    public List<SpellEntryView> GetSpellEntries(ICharacter character)
        => Query(() => _spells.GetSpellEntries(character));

    /// <summary>The tiles a spell (variant) may be aimed at, plus how the interaction should behave.</summary>
    public TargetingPlan GetSpellTargets(ICharacter caster, string spellId, int variantIndex)
        => Query(() => _spells.GetSpellTargets(caster, spellId, variantIndex));

    /// <summary>Candidate origin tiles the player can aim an area template at.</summary>
    public List<PF2eVec> GetAreaOriginTiles(ICharacter caster, string spellId, int variantIndex = -1)
        => Query(() => _spells.GetAreaOriginTiles(caster, spellId, variantIndex));

    /// <summary>The tiles an area template covers when aimed at <paramref name="origin"/>.</summary>
    public List<PF2eVec> GetAreaTemplateTiles(ICharacter caster, string spellId, PF2eVec origin, int variantIndex = -1,
        PF2e.Vector2? point = null)
        => Query(() => _spells.GetAreaTemplateTiles(caster, spellId, origin, variantIndex, point));

    /// <summary>True when the spell's area is a burst, aimed at a grid intersection.</summary>
    public bool SpellAimsAtCorner(ICharacter caster, string spellId, int variantIndex = -1)
        => Query(() => _spells.AimsAtCorner(caster, spellId, variantIndex));

    /// <summary>True when the spell's area is a cone or line, aimed at the pointer's exact point.</summary>
    public bool SpellAimsAtPoint(ICharacter caster, string spellId, int variantIndex = -1)
        => Query(() => _spells.AimsAtPoint(caster, spellId, variantIndex));

    /// <summary>The creature a square means to an action that can target <paramref name="legal"/>.</summary>
    public ICharacter? GetSpellTargetAt(PF2eVec tile, IReadOnlySet<ICharacter>? legal = null)
        => Shared.At(tile, legal is { Count: > 0 } ? legal.Contains : null);

    /// <param name="slotRank">The spontaneous slot rank to spend; null spends the lowest free one.</param>
    public Task<ActionExecutionResult> ExecuteCastTargets(ICharacter caster, string spellId, int variantIndex,
        IReadOnlyList<ICharacter> targets, int? slotRank = null)
        => Flushed(() => _spells.ExecuteCast(caster, spellId, variantIndex, null, targets, slotRank));

    /// <param name="slotRank">The spontaneous slot rank to spend; null spends the lowest free one.</param>
    /// <param name="point">The exact point a cone or line aims at; null aims at the centre of <paramref name="aim"/>.</param>
    public Task<ActionExecutionResult> ExecuteCast(ICharacter caster, string spellId, int variantIndex, PF2eVec? aim,
        int? slotRank = null, PF2e.Vector2? point = null)
        => Flushed(() => _spells.ExecuteCast(caster, spellId, variantIndex, aim, slotRank: slotRank, point: point));

    /// <summary>The forecast for the creatures on the chosen squares of a SquaresAim spell.</summary>
    public Forecast? GetSpellSquaresPreview(ICharacter caster, string spellId, int variantIndex, IReadOnlyCollection<PF2eVec> squares)
        => Query(() => _spells.GetSquaresPreview(caster, spellId, variantIndex, squares));

    /// <summary>Cast a SquaresAim spell at the chosen squares.</summary>
    /// <param name="slotRank">The spontaneous slot rank to spend; null spends the lowest free one.</param>
    public Task<ActionExecutionResult> ExecuteCastSquares(ICharacter caster, string spellId, int variantIndex,
        IReadOnlyList<PF2eVec> squares, int? slotRank = null)
        => Flushed(() => _spells.ExecuteCast(caster, spellId, variantIndex, null, slotRank: slotRank, squares: squares));

    // ---------------------------------------------------------------- Compulsions

    /// <summary>Why a compulsion forbids the actor's Strike, or every Strike target in reach. Null
    /// when a Strike is allowed.</summary>
    public string? StrikeCompulsion(ICharacter actor) => Query(() =>
    {
        var strike = new StrikeAction();
        if (CompulsionRules.Restriction(actor, strike) is { } reason) return reason;
        string? first = null;
        foreach (var target in _strikes.GetStrikeTargets(actor))
        {
            var barred = CompulsionRules.Restriction(actor, strike, target);
            if (barred == null) return null;
            first ??= barred;
        }
        return first;
    });

    /// <summary>Why a compulsion forbids the actor to move, or null.</summary>
    public string? MoveCompulsion(ICharacter actor) => Query(() => CompulsionRules.Restriction(actor, new StrideAction()));

    /// <summary>Why a compulsion forbids Raise a Shield, or null.</summary>
    public string? ShieldCompulsion(ICharacter actor) => Query(() => CompulsionRules.Restriction(actor, new RaiseShieldAction()));

    private static readonly Task<ActionExecutionResult> RejectedTask = Task.FromResult(ActionExecutionResult.Rejected);

    // ---------------------------------------------------------------- Skill actions

    /// <summary>
    /// Injected per-encounter gate: has (actor, creature slug) already spent its Recall Knowledge
    /// attempt this fight? Owned by <see cref="CombatSession"/>; null = unwired, nothing filtered.
    /// </summary>
    public Func<int, string, bool>? HasRecallAttempted
    {
        get => _skills.HasRecallAttempted;
        set => _skills.HasRecallAttempted = value;
    }

    /// <summary>From <see cref="CombatSetup.NoRecallKnowledge"/>: the command is not offered.</summary>
    public bool NoRecallKnowledge { get; set; }

    /// <summary>Self-actions (no target) that execute immediately when their chip is pressed.</summary>
    public static bool IsSelfSkill(string id)
        => ElixirActions.IsElixirId(id) || SkillActionCatalog.Get(id)?.Mode == SkillExecutionMode.Self;

    /// <summary>True when the self chip <paramref name="id"/> asks <paramref name="actor"/> to pick a creature
    /// first: Escape while two or more creatures hold the actor.</summary>
    public bool SelfSkillPicksTarget(ICharacter actor, string id)
        => Query(() => SkillActionCatalog.Get(id)?.PickTargetWhen?.Invoke(actor) == true);

    /// <summary>Move-mode chips (enter tile selection, not a target-a-creature flow).</summary>
    public static bool IsMoveSkill(string id)
        => SkillActionCatalog.Get(id)?.Mode == SkillExecutionMode.MoveTile;

    /// <summary>Every basic + feat-granted action chip for the action bar, with UI text and gating,
    /// then one Strike entry per other held weapon and one Throw entry per carried bomb.</summary>
    public List<SkillEntryView> GetSkillEntries(ICharacter character) => Query(() =>
    {
        var entries = _skills.GetSkillEntries(character);
        if (NoRecallKnowledge) entries.RemoveAll(e => e.ActionId == "recall-knowledge");
        entries.AddRange(_strikes.GetWeaponEntries(character));
        entries.AddRange(_bombs.GetEntries(character));
        entries.AddRange(ElixirActions.GetEntries(character));
        entries.AddRange(_granted.GetEntries(character));
        return entries;
    });

    // ---------------------------------------------------------------- Spell-granted commands

    /// <summary>True for an Abilities entry id that a spell or compulsion grants (Sustain, Dismiss,
    /// Lashing Rope, Drop Prone, Air Bubble).</summary>
    public static bool IsGrantedAction(string id) => GrantedActions.IsGranted(id);

    /// <summary>The squares a granted area action covers when aimed at <paramref name="origin"/>.</summary>
    public List<PF2eVec> GetGrantedAreaTiles(ICharacter actor, string id, PF2eVec origin)
        => Query(() => _granted.GetAreaTiles(actor, id, origin));

    /// <summary>True when a granted action's area is a burst, aimed at a grid intersection.</summary>
    public bool GrantedAimsAtCorner(ICharacter actor, string id)
        => Query(() => _granted.AimsAtCorner(actor, id));

    /// <summary>Use a granted action: at once (<paramref name="tile"/> null), at a creature, or aimed at a square.</summary>
    public Task<ActionExecutionResult> ExecuteGrantedAction(ICharacter actor, string id, PF2eVec? tile)
        => Flushed(() => _granted.Execute(actor, id, tile));

    // ---------------------------------------------------------------- Move chips

    /// <summary>Squares a move chip (Shielded Stride, Tap into Blood's Step) can reach.</summary>
    public HashSet<PF2eVec> GetMoveSkillTiles(ICharacter actor, string id)
        => Query(() => _skills.GetMoveTiles(actor, id));

    /// <summary>Move the actor to <paramref name="dest"/> with the move chip <paramref name="id"/>.</summary>
    public Task<ActionExecutionResult> ExecuteMoveSkill(ICharacter actor, string id, PF2eVec dest)
        => Flushed(() => _skills.ExecuteMoveSkill(actor, id, dest));

    // ---------------------------------------------------------------- Bombs

    /// <summary>True for an Abilities entry id that throws a carried bomb.</summary>
    public static bool IsBombAction(string id) => BombActions.IsBombId(id);

    /// <summary>Living foes within range of the bomb the entry id names.</summary>
    public List<ICharacter> GetBombTargets(ICharacter actor, string id)
        => Query(() => BombActions.Resolve(actor, id) is { } action ? BombActions.GetTargets(actor, action) : new());

    /// <summary>Tiles of every creature a bomb landing on <paramref name="primary"/> would splash.</summary>
    public HashSet<PF2eVec> GetSplashTiles(ICharacter primary) => Query(() => BombActions.SplashTiles(primary));

    /// <summary>The bomb's attack forecast against the target.</summary>
    public Forecast? GetBombPreview(ICharacter actor, string id, ICharacter target)
        => Query(() => BombActions.Resolve(actor, id) is { } action ? BombActions.GetPreview(actor, action, target) : null);

    /// <summary>Throw the bomb the entry id names at the target (1 action).</summary>
    public Task<ActionExecutionResult> ExecuteBombThrow(ICharacter actor, string id, ICharacter target)
        => Query(() => BombActions.Resolve(actor, id) is { } bomb ? CompulsionRules.Restriction(actor, bomb, target) : null) != null
            ? RejectedTask : Flushed(() => _bombs.ExecuteThrow(actor, id, target));

    /// <summary>Legal target tiles for a skill / maneuver / feat action.</summary>
    public TargetingPlan GetSkillTargets(ICharacter actor, string actionId)
        => Query(() => GrantedActions.IsGranted(actionId) ? _granted.GetTargets(actor, actionId) : _skills.GetSkillTargets(actor, actionId));

    /// <summary>Tiles a Shielded Stride may reach: a normal Stride capped at half Speed.</summary>
    public HashSet<PF2eVec> GetShieldedStrideTiles(ICharacter character, MovementMode? mode = null)
        => Query(() => _skills.GetShieldedStrideTiles(character, mode));

    /// <summary>Perform a skill action against the target on <paramref name="tile"/>.</summary>
    public Task<ActionExecutionResult> ExecuteSkillAction(ICharacter actor, string actionId, PF2eVec tile)
        => GrantedActions.IsGranted(actionId) ? ExecuteGrantedAction(actor, actionId, tile)
            : Flushed(() => _skills.ExecuteSkillAction(actor, actionId, tile));

    /// <summary>Execute a self-targeted action that fires immediately (Parry, Reload, drinking a carried elixir).</summary>
    public Task<ActionExecutionResult> ExecuteSelfSkill(ICharacter actor, string actionId)
        => GrantedActions.IsGranted(actionId) ? ExecuteGrantedAction(actor, actionId, null)
            : ElixirActions.IsElixirId(actionId)
                ? Query(() => ElixirActions.Resolve(actor, actionId)) is { } elixir
                    ? Flushed(() => _skills.ExecuteSelfExecution(actor, elixir)) : RejectedTask
                : Flushed(() => _skills.ExecuteSelfSkill(actor, actionId));

    /// <summary>Shielded Stride (feat move token, reaction-free, half-Speed cap).</summary>
    public Task<ActionExecutionResult> ExecuteShieldedStride(ICharacter actor, PF2eVec dest, MovementMode? mode = null)
        => Flushed(() => _skills.ExecuteShieldedStride(actor, dest, mode));

    /// <summary>Sudden Charge against the foe occupying <paramref name="tile"/>.</summary>
    public Task<ActionExecutionResult> ExecuteSuddenChargeTile(ICharacter actor, PF2eVec tile)
        => Flushed(() => _skills.ExecuteSuddenChargeTile(actor, tile));

    /// <summary>Sudden Charge (2 actions, Flourish): Stride twice, then Strike a foe in reach.</summary>
    public Task<ActionExecutionResult> ExecuteSuddenCharge(ICharacter actor, ICharacter target)
        => Flushed(() => _skills.ExecuteSuddenCharge(actor, target));

    // ---------------------------------------------------------------- Inspect

    /// <summary>
    /// Compact inspection snapshot of the unit occupying <paramref name="tile"/>, or null when the
    /// tile is empty. Read-only — feeds the hover-inspect panel.
    /// </summary>
    public UnitInspectView? GetUnitInspect(PF2eVec tile)
        => Query(() => UnitInspectFactory.GetUnitInspect(_grid, tile, Knowledge));
}
