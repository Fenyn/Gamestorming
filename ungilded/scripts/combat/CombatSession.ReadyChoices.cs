using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public sealed partial class CombatSession
{
    private sealed class ReadyAim
    {
        public bool Cancelled;
        public PF2eVec? Origin;
        public List<ICharacter>? Targets;
        public List<PF2eVec>? Squares;
    }
    private ReadyChoices? _readyChoices;
    private bool _readyHostLoopActive;
    private ICharacter? _readiedTurnEndOwner;
    private readonly ConditionalWeakTable<BaseAction, ReadyAim> _readyAims = new();
    private void SubscribeReadyChoices()
    {
        var choices = _readyChoices = ReadyRules.Choices(_runtime!);
        choices.Options = GetReadyOptions; choices.SelectAction = SelectReadyAction;
        choices.SelectTrigger = SelectReadyTrigger; choices.SelectTarget = SelectReadyTarget;
        choices.ConfirmReaction = ConfirmReadyReaction; choices.QualifiesForEdict = QualifyReadiedEdict;
        choices.ExecuteAction = ExecuteReadiedAction; choices.ActionResolved = PresentReadiedAction;
        choices.EndTurn = EndReadiedTurn;
    }
    private void UnsubscribeReadyChoices()
    {
        if (_readyChoices is not { } choices) return;
        if (choices.Options == GetReadyOptions) choices.Options = null!;
        if (choices.SelectAction == SelectReadyAction) choices.SelectAction = null!;
        if (choices.SelectTrigger == SelectReadyTrigger) choices.SelectTrigger = null!;
        if (choices.SelectTarget == SelectReadyTarget) choices.SelectTarget = null!;
        if (choices.ConfirmReaction == ConfirmReadyReaction) choices.ConfirmReaction = null!;
        if (choices.QualifiesForEdict == QualifyReadiedEdict) choices.QualifiesForEdict = null!;
        if (choices.ExecuteAction == ExecuteReadiedAction) choices.ExecuteAction = null!;
        if (choices.ActionResolved == PresentReadiedAction) choices.ActionResolved = null!;
        if (choices.EndTurn == EndReadiedTurn) choices.EndTurn = null!;
        _readyChoices = null; _readyAims.Clear();
        _readiedTurnEndOwner = null;
    }
    private void EndReadiedTurn(ICharacter actor)
    {
        if (!_readyHostLoopActive) { _turnManager.EndTurn(); return; }
        _readiedTurnEndOwner = PlayerTurnActive && actor == CurrentActor ? actor : null;
        _turnManager.RequestEndTurn();
        if (PlayerTurnActive && _playerActionDepth == 0) RequestEndPlayerTurn();
    }
    private void CompleteReadiedTurnRequest()
    {
        if (_playerActionDepth != 0 || !PlayerTurnActive || _readiedTurnEndOwner != CurrentActor) return;
        _readiedTurnEndOwner = null; RequestEndPlayerTurn();
    }
    private IReadOnlyList<ReadyActionOption> GetReadyOptions(ICharacter actor)
    {
        var result = new List<ReadyActionOption>(); var seen = new HashSet<string>();
        void Add(string id, string name, Func<BaseAction> factory)
        {
            var action = factory();
            if (!action.SupportsExplicitExecutionResults || action.IsReaction || action is IRequiresOwnTurnAction
                || action.Traits?.HasTraitById("press") == true || action.ActionId == "ready"
                || !action.IsFreeAction && action.Cost.ActionCount != 1 || !seen.Add(id)) return;
            result.Add(new(id, name, factory));
        }
        Add("strike", "Strike", () => new StrikeAction());
        Add("stride", "Stride", () => new ReadiedStrideAction(PlayerActions.Movement, Grid));
        Add("step", "Step", () => new ReadiedStepAction(Grid, new BattleEventEmitter(_runner)));
        foreach (var definition in SkillActionCatalog.Basic)
            if (definition.ShowWhen?.Invoke(actor) != false)
                Add(definition.Id, definition.DisplayName ?? definition.CreateAction().ActionName, definition.CreateAction);
        foreach (var granted in actor.Features?.GetAllGrantedActions() ?? new List<BaseAction>())
        {
            string? id = SkillActionCatalog.IdForGrantedAction(granted);
            if (id != null && SkillActionCatalog.Get(id) is { } definition && definition.ShowWhen?.Invoke(actor) != false)
                Add(id, granted.ActionName, definition.CreateAction);
        }
        if (actor.Spellcasting != null)
            foreach (var spell in actor.Spellcasting.GetUniqueCantrips().Concat(actor.Spellcasting.GetCastableLeveledSpells()).OfType<SpellCastAction>())
            {
                if (!spell.SupportsIsolatedExecution || spell.IsReaction) continue;
                void AddSpell(string id, string name, SpellCostVariant? variant)
                {
                    bool fixedRank = spell.Spell.IsCantrip || spell.Spell.IsFocusSpell || actor.Spellcasting.IsPreparedCaster
                        || actor.Spellcasting.DivineFont?.HasSlotsFor(spell.Spell.Identity) == true;
                    var ranks = fixedRank ? new int?[] { null }
                        : actor.Spellcasting.GetCastableSlotRanks(spell).Select(rank => (int?)rank.SlotRank).ToArray();
                    foreach (int? rank in ranks)
                        Add(id + (rank.HasValue ? ":" + rank : ""), name + (rank.HasValue ? $" · slot {rank}" : ""), () =>
                        { var cast = spell.CreateExecution(variant); cast.RequestedSlotRank = rank; return cast; });
                }
                var variants = SpellVariantRules.Available(spell, actor);
                if (spell.Spell.HasCostVariants)
                {
                    for (int index = 0; index < variants.Count; index++)
                    {
                        var variant = variants[index];
                        if (variant.ActionCost == 1) AddSpell($"spell:{spell.SpellId}:{index}", $"{spell.ActionName} ({variant.Label})", variant);
                    }
                }
                else AddSpell("spell:" + spell.SpellId, spell.ActionName, null);
            }
        return result;
    }
    private async Task<ReadyActionOption> SelectReadyAction(ICharacter actor, IReadOnlyList<ReadyActionOption> options)
    {
        if (!IsPlayerControlled(actor) || ReactionPromptHandler == null) return options[0];
        var runtime = _runtime!;
        int index = await ChooseFromList(actor, null, "Ready action", options.Select(option => option.Name).ToArray());
        runtime.ThrowIfCancellationRequested(); return index >= 0 ? options[index] : null!;
    }
    private async Task<ReadyTriggerKind?> SelectReadyTrigger(ICharacter actor)
    {
        if (!IsPlayerControlled(actor) || ReactionPromptHandler == null) return ReadyTriggerKind.EnemyEntersReach;
        var runtime = _runtime!;
        int index = await ChooseFromList(actor, null, "Ready trigger", ["Enemy enters reach", "An ally takes damage", "An enemy acts"]);
        runtime.ThrowIfCancellationRequested();
        return index switch { 0 => ReadyTriggerKind.EnemyEntersReach, 1 => ReadyTriggerKind.AllyDamaged, 2 => ReadyTriggerKind.EnemyActs, _ => null };
    }
    private Task<bool> ConfirmReadyReaction(ICharacter actor, BaseAction action, ReadyTriggerEvent trigger)
    {
        if (!IsPlayerControlled(actor) || _autoReactions.Contains(actor) || ReactionPromptHandler == null) return Task.FromResult(true);
        return ReactionPromptHandler(new ReactionPromptView { ReactorName = actor.Name, ReactorId = actor.UniqueId,
            SourceId = trigger.Source?.UniqueId ?? trigger.Subject?.UniqueId, ReactionName = "Readied action", Title = action.ActionName + "?",
            AcceptLabel = "Use", Description = "Use the readied action." });
    }
    private Task<bool> QualifyReadiedEdict(ICharacter actor, BaseAction action)
    {
        if (!IsPlayerControlled(actor) || ReactionPromptHandler == null) return Task.FromResult(false);
        return ReactionPromptHandler(new ReactionPromptView { ReactorName = actor.Name, ReactorId = actor.UniqueId,
            ReactionName = "Swear Oath", Title = "Does this action follow an edict?", AcceptLabel = "Follows an edict",
            Description = string.Join("\n", DeityFaithRules.Edicts(actor)) });
    }
    private async Task<ICharacter> SelectReadyTarget(ICharacter actor, BaseAction action, ReadyTriggerEvent trigger)
    {
        var runtime = _runtime!; var aim = _readyAims.GetOrCreateValue(action);
        if (action is IReadiedDestinationAction movement)
        {
            var destinations = ReadyRules.WithReadiedContext(actor, () => movement.Destinations(actor));
            movement.Destination = await RequestFighterFeatDestination(actor, trigger.Source ?? actor, destinations);
            runtime.ThrowIfCancellationRequested(); aim.Cancelled = !movement.Destination.HasValue; return actor;
        }
        if (SkillActionCatalog.Get(action.ActionId) is { Mode: SkillExecutionMode.MoveTile, MoveTiles: { } moveTiles })
        {
            var destinations = ReadyRules.WithReadiedContext(actor, () => moveTiles(PlayerActions.Skills, actor, action).ToArray());
            aim.Origin = await RequestFighterFeatDestination(actor, trigger.Source ?? actor, destinations);
            runtime.ThrowIfCancellationRequested(); aim.Cancelled = !aim.Origin.HasValue; return actor;
        }
        if (action is SpellCastAction spell)
        {
            var plan = ReadyRules.WithReadiedContext(actor, () => PlayerActions.Spells.GetExecutionTargets(actor, spell));
            if (plan.Kind == TargetingKind.SelfArea) return actor;
            if (plan.Kind is TargetingKind.AreaAim or TargetingKind.SquaresAim)
            {
                if (plan.Kind == TargetingKind.SquaresAim) aim.Squares = new();
                do
                {
                    var tiles = plan.Tiles.Where(tile => aim.Squares == null || ContiguousSquares.CanAdd(aim.Squares, tile, plan.SquareCount)).ToArray();
                    var picked = await RequestFighterFeatDestination(actor, trigger.Source ?? actor, tiles);
                    runtime.ThrowIfCancellationRequested();
                    if (!picked.HasValue) { aim.Cancelled = true; return null!; }
                    if (aim.Squares == null) { aim.Origin = picked; break; }
                    aim.Squares.Add(picked.Value);
                } while (aim.Squares.Count < plan.SquareCount);
                return actor;
            }
            aim.Targets = new();
            var candidates = runtime.World.Registry.All.Where(target => target.Health?.IsAlive == true
                && CreatureTargetTiles.For(target).Any(plan.Tiles.Contains)).ToArray();
            int max = plan.Kind is TargetingKind.MultiAny or TargetingKind.MultiAlly or TargetingKind.MultiEnemy ? plan.MaxTargets : 1;
            while (aim.Targets.Count < max)
            {
                var available = candidates.Where(target => spell.EffectiveAllowDuplicateTargets || !aim.Targets.Contains(target)).ToArray();
                var target = await PickReadyTarget(actor, trigger.Source, available, aim.Targets.Count > 0);
                runtime.ThrowIfCancellationRequested(); if (target == null) break;
                aim.Targets.Add(target);
            }
            aim.Cancelled = aim.Targets.Count == 0; return aim.Targets.FirstOrDefault()!;
        }
        if (!action.EffectiveRequiresTarget) return actor;
        var definition = SkillActionCatalog.Get(action.ActionId);
        var targets = ReadyRules.WithReadiedContext(actor, () => runtime.World.Registry.All.Where(target => target.Health?.IsAlive == true
            && (target != actor || action.EffectiveCanTargetSelf)
            && (action.EffectiveTargetMode == TargetMode.Any || (target.TeamId == actor.TeamId) == (action.EffectiveTargetMode == TargetMode.Allies))
            && (definition?.RangeTiles == null || ReachRules.IsWithinReach(actor, target, definition.RangeTiles(actor)))
            && action.CanPerform(actor, target)).ToArray());
        return await PickReadyTarget(actor, trigger.Source, targets, false);
    }
    private async Task<ICharacter> PickReadyTarget(ICharacter actor, ICharacter? source, IReadOnlyList<ICharacter> targets, bool mayFinish)
    {
        if (targets.Count == 0) return null!;
        if (!IsPlayerControlled(actor) || ReactionPromptHandler == null) return mayFinish ? null! : targets[0];
        var runtime = _runtime!;
        var labels = targets.Select(target => target.Name).ToList(); if (mayFinish) labels.Add("Finish selection");
        int index = await ChooseFromList(actor, source, "Readied target", labels);
        runtime.ThrowIfCancellationRequested(); return index >= 0 && index < targets.Count ? targets[index] : null!;
    }
    private async Task<ActionExecutionResult> ExecuteReadiedAction(ICharacter actor, BaseAction action, ICharacter target)
    {
        _readyAims.TryGetValue(action, out var aim);
        if (aim?.Cancelled == true || Ungilded.Rules.ClassAction.Restriction(actor, action) != null
            || PF2e.Spellcasting.Compulsion.CompulsionRules.Restriction(actor, action, target) != null) return ActionExecutionResult.Rejected;
        if (action is SpellCastAction spell) return await PlayerActions.Spells.ExecuteExecution(actor, spell,
            aim?.Origin ?? target?.GridPosition, aim?.Targets, spell.RequestedSlotRank, aim?.Squares);
        if (action is IReadiedDestinationAction) return await action.ExecuteWithResultAsync(actor, target);
        if (SkillActionCatalog.Get(action.ActionId) is { Mode: SkillExecutionMode.MoveTile, MoveTo: { } moveTo } && aim?.Origin is { } destination)
            return await moveTo(PlayerActions.Skills, actor, action, destination);
        return action.EffectiveRequiresTarget ? await PlayerActions.Skills.ExecuteSkillExecution(actor, action, target)
            : await PlayerActions.Skills.ExecuteSelfExecution(actor, action);
    }
    private async Task PresentReadiedAction(ICharacter actor, BaseAction action, ICharacter target, ActionExecutionResult result)
    {
        _readyAims.Remove(action);
        if (result == ActionExecutionResult.Rejected) return;
        if (action is IReadiedDestinationAction || SkillActionCatalog.Get(action.ActionId)?.Mode == SkillExecutionMode.MoveTile)
            await _runner.Emit(new BattleEvent { Type = BattleEventType.ActionUsed, Source = actor, Target = target,
                Description = $"{actor.Name} uses readied {action.ActionName}" });
        await _runner.FlushAsync();
    }
}
