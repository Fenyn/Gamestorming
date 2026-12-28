using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Spellcasting.Compulsion;
using PF2e.Utilities;
using Ungilded.Rules;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// The skill / maneuver / feat-action half of the player action surface. Every chip it offers comes
/// from <see cref="SkillActionCatalog"/>, so the bar, the targeting, the gating text and the
/// dispatch all read one table. Core movement commands receive this host's grid and presenter.
/// </summary>
internal sealed partial class SkillActions
{
    private readonly BattleGrid _grid;
    private readonly BattleEventEmitter _events;
    private readonly MovementActions _movement;

    internal SkillActions(BattleGrid grid, BattleEventEmitter events, MovementActions movement)
    {
        _grid = grid;
        _events = events;
        _movement = movement;
    }

    /// <summary>
    /// Injected per-encounter gate: has (actor, creature slug) already spent its Recall Knowledge
    /// attempt this fight? Owned by <see cref="CombatSession"/> (whose instance state dies with the
    /// encounter, which is the rule's lifetime); null = unwired, nothing filtered.
    /// </summary>
    internal Func<int, string, bool>? HasRecallAttempted { get; set; }

    // ---------------------------------------------------------------- Queries

    /// <summary>
    /// Every basic + feat-granted action chip for the action bar, with UI text and gating. Basic
    /// actions are gated by CanPerform + a legal target/exit; feat actions (Lunge, Sudden Charge,
    /// Shielded Stride) appear only when a feature grants them (FeatureHolder.GetAllGrantedActions).
    /// </summary>
    internal List<SkillEntryView> GetSkillEntries(ICharacter character)
    {
        var list = new List<SkillEntryView>();
        int actions = character.Actions?.TotalActionsRemaining ?? 0;
        var granted = character.Features?.GetAllGrantedActions();

        foreach (var def in SkillActionCatalog.Basic)
        {
            bool situational = def.ShowWhen != null;
            if (situational && !def.ShowWhen!(character)) continue;
            bool hasTargets = def.Mode == SkillExecutionMode.Self
                              || GetSkillTargets(character, def.Id).Tiles.Count > 0;
            var action = def.CreateAction();
            bool owned = granted?.Any(a => SkillActionCatalog.IdForGrantedAction(a) == def.Id) == true;
            var entry = BuildSkillEntry(character, action, def.Id, hasTargets, actions, owned);
            list.Add(situational ? entry with { SignaturePriority = def.SignaturePriority } : entry);
        }

        // Feat-granted actions (Lunge / Sudden Charge / Shielded Stride) surface only when a feature
        // grants them. GetAllGrantedActions returns non-reaction actions from the character's active
        // features; we map each by stable identity to its chip id and targeting.
        if (granted != null)
        {
            foreach (var action in granted)
            {
                string? id = SkillActionCatalog.IdForGrantedAction(action);
                if (id == null) continue;
                // A situational chip keeps its own gate (Battle Medicine's toolkit) when a feat grants it.
                if (SkillActionCatalog.Get(id)?.ShowWhen is { } show && !show(character)) continue;

                bool hasTargets = SkillActionCatalog.Get(id)?.Mode == SkillExecutionMode.Self || (SkillActionCatalog.Get(id)?.Mode == SkillExecutionMode.MoveTile
                    ? GetMoveTiles(character, id).Count > 0
                    : GetSkillTargets(character, id).Tiles.Count > 0);
                if (list.Any(e => e.ActionId == id)) continue;
                var options = (action as IOptionedAction)?.Options(character);
                if (options is not { Count: > 1 }) list.Add(BuildSkillEntry(character, action, id, hasTargets, actions, true));
                else AddOptionEntries(list, character, action, id, options, actions);
            }
        }

        return list;
    }

    /// <summary>The action's own row, usable while one of its options is, and a row for each option.</summary>
    private void AddOptionEntries(List<SkillEntryView> list, ICharacter character, BaseAction action, string id,
        IReadOnlyList<ActionOption> options, int actions)
    {
        var rows = new List<SkillEntryView>();
        foreach (var option in options)
        {
            string optionId = ActionOptionIds.Join(id, option.Key);
            bool hasTargets = SkillActionCatalog.Get(id)?.RangeTiles == null || GetSkillTargets(character, optionId).Tiles.Count > 0;
            rows.Add(BuildSkillEntry(character, ((IOptionedAction)action).With(option.Key), optionId, hasTargets, actions, true) with
            {
                Name = option.Name, Description = option.Description, OptionOf = id, SignaturePriority = 0, BadgeText = "",
                SpellId = option.Spell?.SpellId ?? "",
                Card = option.Spell == null ? null : Ungilded.Data.ActionDetails.ForSpell(option.Spell, effectiveRank: option.Spell.GetPlannedCastRank(character)),
            });
        }
        list.Add(BuildSkillEntry(character, action, id, rows.Any(row => row.Castable), actions, true) with { HasOptions = true });
        list.AddRange(rows);
    }

    /// <summary>One action-bar chip for a skill / maneuver / feat action, with its gating text.</summary>
    private SkillEntryView BuildSkillEntry(
        ICharacter character, BaseAction action, string id, bool hasTargets, int actions, bool owned)
    {
        var def = SkillActionCatalog.Get(id);
        // A move chip's action takes its destination at execution, so its own tiles stand in for CanPerform.
        bool performable = def?.Mode == SkillExecutionMode.MoveTile || action.CanPerform(character);
        bool castable = Ungilded.Rules.ClassAction.Restriction(character,action)==null && performable && hasTargets
                        && CompulsionRules.Restriction(character, action) == null
                        && actions >= action.CostNow(character).ActionCount;

        return new SkillEntryView
        {
            ActionId = id,
            IsCharacterAbility = owned,
            Group = ActionMenuGroups.For(ActionOptionIds.ActionId(id), action, owned),
            Pinned = ActionMenuGroups.IsPinned(id),
            SignaturePriority = owned ? def?.SignaturePriority ?? 0 : 0,
            BadgeText = AbilityBadges.For(character, id),
            Name = def?.DisplayName ?? action.ActionName,
            ActionCost = action.CostNow(character).ActionCount,
            CostText = $"{action.CostNow(character).ActionCount}a",
            Targeting = SkillActionCatalog.Get(id)?.Kind ?? TargetingKind.SingleEnemy,
            Castable = castable,
            Description = def?.HoverFacts?.Invoke(character) is { Length: > 0 } facts
                ? string.IsNullOrEmpty(action.Description) ? facts : $"{action.Description}\n{facts}"
                : action.Description ?? "",
            UnavailableReason = castable ? ""
                : SkillUnavailableReason(character, action, id, hasTargets, actions),
        };
    }

    /// <summary>
    /// Player-facing reason a skill chip is greyed out, mirroring the exact gates that computed
    /// Castable=false: action economy, then the action's own CanPerform (per-encounter use limits,
    /// condition restrictions, requirements — via the engine's validation message), then an empty
    /// legal-target set. Empty when the cause isn't determinable. Derived from the actor's own
    /// state only; never from bestiary-masked knowledge.
    /// </summary>
    private static string SkillUnavailableReason(
        ICharacter c, BaseAction action, string id, bool hasTargets, int actions)
    {
        if (Ungilded.Rules.ClassAction.Restriction(c,action) is { } restriction) return restriction;
        if (CompulsionRules.Restriction(c, action) is { } compelled) return compelled;
        if (actions < action.CostNow(c).ActionCount)
            return CombatantQuery.NeedsActionsReason(action.CostNow(c).ActionCount, actions);

        if (SkillActionCatalog.Get(id)?.Mode != SkillExecutionMode.MoveTile && !action.CanPerform(c))
        {
            // CanPerform's use-limit gate has no message in GetValidationErrorMessage — cover it.
            if (action.HasUseLimits && c.CooldownTracker?.HasUsesRemaining(
                    action.CooldownKey, action.UsesPerEncounter, action.UsesPerDay) == false)
                return "No uses left this encounter";
            string msg = action.GetValidationErrorMessage(c);
            // The engine's generic fallback explains nothing — show no reason instead.
            return msg == "Action cannot be performed" ? "" : msg ?? "";
        }

        if (!hasTargets)
        {
            var def = SkillActionCatalog.Get(id);
            return def == null ? "No valid targets in range" : def.NoTargetReason(c);
        }

        return "";
    }

    /// <summary>Legal target tiles for a skill / maneuver / feat action.</summary>
    internal TargetingPlan GetSkillTargets(ICharacter actor, string actionId)
    {
        var def = SkillActionCatalog.Get(actionId);
        var plan = new TargetingPlan { Kind = def?.Kind ?? TargetingKind.SingleEnemy };
        if (def?.RangeTiles == null) return plan;

        var acceptsTarget = def.TargetFilter?.Invoke(this, actor);
        // A creature the action would refuse is not offered (a fascinated actor's concentrate action at a creature that is
        // not the subject). Sudden Charge's own executor moves before it judges the target, so it keeps its range rule.
        var action = def.Mode == SkillExecutionMode.ChargeTile ? null : ResolveOwnedAction(actor, actionId);
        var registry = Encounter?.World.Registry;
        var candidates = CombatantQuery.TargetsInRange(registry, actor, def.RangeTiles(actor), def.TargetsEnemies);
        if (def.TargetsAny) candidates = candidates.Concat(CombatantQuery.TargetsInRange(registry, actor, def.RangeTiles(actor), !def.TargetsEnemies));
        foreach (var t in candidates)
        {
            if ((acceptsTarget == null || acceptsTarget(t)) && action?.CanPerform(actor, t) != false)
                plan.Add(t);
        }
        return plan;
    }

    internal BattleGrid Grid => _grid;

    /// <summary>Which creature a shared square means.</summary>
    internal SharedSquares Shared { get => _shared ??= new SharedSquares(_grid); init => _shared = value; }
    private SharedSquares? _shared;
    internal BattleEventEmitter Events => _events;

    /// <summary>Squares a move chip (Shielded Stride, Tap into Blood's Step) can take the actor to.</summary>
    internal HashSet<PF2eVec> GetMoveTiles(ICharacter actor, string id)
    {
        var def = SkillActionCatalog.Get(id);
        var action = ResolveOwnedAction(actor, id);
        if (def?.MoveTiles == null || action == null || CompulsionRules.Restriction(actor, action) != null) return new();
        return def.MoveTiles(this, actor, action);
    }

    /// <summary>Move the actor to <paramref name="dest"/> with the move chip's owned action.</summary>
    internal Task<ActionExecutionResult> ExecuteMoveSkill(ICharacter actor, string id, PF2eVec dest)
    {
        var def = SkillActionCatalog.Get(id);
        var action = ResolveOwnedAction(actor, id);
        if (def?.MoveTo == null || action == null || Ungilded.Rules.ClassAction.Restriction(actor, action) != null
            || CompulsionRules.Restriction(actor, action) != null || !GetMoveTiles(actor, id).Contains(dest))
            return Task.FromResult(ActionExecutionResult.Rejected);
        return def.MoveTo(this, actor, action, dest);
    }

    /// <summary>Tap into Blood's Step: Core moves the actor, the board follows.</summary>
    internal async Task<ActionExecutionResult> ExecuteBloodStep(ICharacter actor, TapIntoBloodStepAction action, PF2eVec dest)
    {
        var from = actor.GridPosition;
        action.Destination = dest;
        var result = action.ExecuteWithResult(actor, grid: _grid);
        if (result == ActionExecutionResult.Completed) await _events.EmitPositionSync(actor, from, $"{actor.Name} Steps");
        return result;
    }

    /// <summary>Core owns the shield gate, locomotion, effective Speed and reachable destinations.</summary>
    internal HashSet<PF2eVec> GetShieldedStrideTiles(ICharacter character, PF2e.Data.MovementMode? mode = null)
    {
        var action = ResolveOwnedAction(character, "shielded-stride") as ShieldedStrideAction;
        return action?.GetReachableTiles(character, _grid, mode ?? ShieldedStrideAction.GetDefaultMode(character, _grid))
            ?? new HashSet<PF2eVec>();
    }

    /// <summary>
    /// Whether Tumble Through has a legal exit tile past <paramref name="target"/>: the tile that
    /// continues the actor-to-foe straight line, one full footprint beyond.
    /// </summary>
    internal bool HasValidTumbleExit(ICharacter actor, ICharacter target)
    {
        var dir = target.GridPosition - actor.GridPosition;
        var unit = new PF2eVec(System.Math.Sign(dir.x), System.Math.Sign(dir.y));
        if (unit == PF2eVec.zero) return false;
        var exit = target.GridPosition + unit * target.TileWidth;
        var tile = _grid.GetTile(exit);
        if (tile == null || tile.IsBlocked) return false;
        return _grid.OccupantsAt(exit).All(occ => occ.Health?.IsDead == true);
    }

    // ---------------------------------------------------------------- Commands

    /// <summary>
    /// Perform a skill action against the target on <paramref name="tile"/>. SkillActionBase resolves
    /// synchronously and applies its own damage/healing/conditions (Prone, Frightened flow to the log
    /// via CombatLog). We emit an ActionUsed event plus HP-delta-derived Damage/Heal/Died events so the
    /// board animates without re-implementing any rules.
    /// </summary>
    internal async Task<ActionExecutionResult> ExecuteSkillAction(ICharacter actor, string actionId, PF2eVec tile)
    {
        var action = ResolveOwnedAction(actor, actionId);
        if (action == null) return ActionExecutionResult.Rejected;
        var plan = GetSkillTargets(actor, actionId);
        if (!plan.Tiles.Contains(tile)) return ActionExecutionResult.Rejected;

        var target = Shared.At(tile, plan.Creatures.Contains);
        if (target == null || target.Health == null || target.Health.IsDead) return ActionExecutionResult.Rejected;
        return await ExecuteSkillExecution(actor, action, target);
    }

    internal async Task<ActionExecutionResult> ExecuteSkillExecution(ICharacter actor, BaseAction action, ICharacter target)
    {
        if (action is PF2e.Actions.SkillActions.DisarmAction disarm)
        {
            var weapons = new[] { target.Equipment?.MainHandWeapon, target.Equipment?.OffHandWeapon }
                .OfType<PF2e.Equipment.WeaponInstance>().Distinct().ToArray();
            var prompts = (Encounter ?? disarm.RequireRuntime(actor)).Choices;
            disarm.TargetWeapon = await prompts.RequestWeapon(actor, "Disarm", weapons);
            Encounter?.ThrowIfCancellationRequested();
            if (disarm.TargetWeapon == null || !weapons.Contains(disarm.TargetWeapon)) return ActionExecutionResult.Rejected;
        }
        if (Ungilded.Rules.ClassAction.Restriction(actor,action)!=null || !action.CanPerform(actor, target)
            || CompulsionRules.Restriction(actor, action, target) != null) return ActionExecutionResult.Rejected;

        int preHp = target.Health.CurrentHP;
        bool tracksSecondary = action is SwipeAction or DoubleShotAction or QuickReversalAction;
        var startingHp = tracksSecondary
            ? Encounter?.World.Registry?.All.Where(c => c.Health != null).ToDictionary(c => c, c => c.Health.CurrentHP)
            : null;
        var additionalHp = new Dictionary<ICharacter, int>();
        void ObserveSecondary(ResolvedStrikeEvent strike)
        {
            if (strike.Context?.SourceAction == action && strike.Target != target && strike.Target?.Health != null)
                additionalHp.TryAdd(strike.Target, startingHp?.GetValueOrDefault(strike.Target, strike.Target.Health.CurrentHP)
                    ?? strike.Target.Health.CurrentHP);
        }
        // Capture positions so board-moving maneuvers (Shove pushes the target + follow; Tumble
        // Through moves the actor) re-sync the 3D presenter after the rules resolve.
        var eidolon = Ungilded.Rules.EidolonLink.For(actor)?.Eidolon;
        var eidolonFrom = eidolon?.GridPosition ?? default;
        var actorFrom = actor.GridPosition;
        var targetFrom = target.GridPosition;

        // Awaited: manipulate-trait maneuvers can provoke a (promptable) Reactive Strike, and Trip
        // crit damage can offer the target a Shield Block.
        ActionExecutionResult result;
        var channel = Channel;
        if (tracksSecondary) channel.StrikeResolved += ObserveSecondary;
        var choosing = BeginChoosing(channel, actor, action, target);
        try
        {
            if (action is SneakAction sneak) (result, actorFrom) = await ExecuteSneak(sneak, actor, target);
            else result = await ExecuteReported(action, actor, target);
        }
        finally
        {
            if (tracksSecondary) channel.StrikeResolved -= ObserveSecondary;
            EndChoosing(channel, choosing);
        }
        if (result == ActionExecutionResult.Rejected) return result;

        if (action is FeatActionBase { ActivityEvents.Count: > 0 } activity)
        {
            await PresentFeatActivity(activity);
            foreach (var movement in activity.ActivityEvents.Where(entry => entry.Mover != null && entry.Path?.Count > 1))
            {
                if (movement.Mover == actor) actorFrom = movement.Path[^1];
                if (movement.Mover == target) targetFrom = movement.Path[^1];
            }
            preHp = target.Health.CurrentHP;
        }
        if (result == ActionExecutionResult.Completed) await _events.Emit(new BattleEvent
        {
            Type = BattleEventType.ActionUsed,
            Extra = SpellCastKeys.For(action),
            Source = actor,
            Target = target,
            Description = $"{actor.Name} uses {action.ActionName} on {target.Name}"
        });

        await _events.EmitPositionSync(target, targetFrom);
        await _events.EmitPositionSync(actor, actorFrom);
        if (eidolon != null) await _events.EmitPositionSync(eidolon, eidolonFrom);

        await _events.EmitHpDelta(actor, target, preHp);
        foreach (var entry in additionalHp)
            if (entry.Key.Health.CurrentHP != entry.Value) await _events.EmitHpDelta(actor, entry.Key, entry.Value);
        return result;
    }

    /// <summary>
    /// Execute a self-targeted action that fires immediately (Parry, Reload, Stand, Escape). The
    /// engine action owns its cost + state (parry AC bonus, reload progress); we emit an ActionUsed
    /// event for the board, and a position sync when a critical Escape's 5-foot Stride moved the actor.
    /// </summary>
    internal async Task<ActionExecutionResult> ExecuteSelfSkill(ICharacter actor, string actionId)
    {
        var action = ResolveOwnedAction(actor, actionId);
        if (action == null || Ungilded.Rules.ClassAction.Restriction(actor, action) != null || !action.CanPerform(actor)
            || CompulsionRules.Restriction(actor, action) != null) return ActionExecutionResult.Rejected;
        return await ExecuteSelfExecution(actor, action);
    }

    internal async Task<ActionExecutionResult> ExecuteSelfExecution(ICharacter actor, BaseAction action)
    {
        if (Ungilded.Rules.ClassAction.Restriction(actor, action) != null || !action.CanPerform(actor)
            || CompulsionRules.Restriction(actor, action) != null) return ActionExecutionResult.Rejected;

        int preHp = actor.Health?.CurrentHP ?? 0;
        var from = actor.GridPosition;
        var secondary = action is BarrelingChargeAction or DragonsRageBreathAction or RageAction or SecondWindRageAction ? Encounter?.World.Registry?.All.Where(c => c != actor && c.Health != null)
            .ToDictionary(c => c, c => c.Health.CurrentHP) : null;
        ActionExecutionResult result;
        var channel = Channel;
        var choosing = BeginChoosing(channel, actor, action, null);
        try
        {
            (result, var moved) = await ExecuteSelfDispatch(action, actor);
            from = moved ?? from;
        }
        finally { EndChoosing(channel, choosing); }
        if (result == ActionExecutionResult.Rejected) return result;
        if (result == ActionExecutionResult.Completed) await _events.Emit(new BattleEvent
        {
            Type = BattleEventType.ActionUsed,
            Extra = SpellCastKeys.For(action),
            Source = actor,
            Description = $"{actor.Name} uses {action.ActionName}"
        });
        if (action is not BarrelingChargeAction and not BashingChargeAction and not JumpAction and not SpeedMovementAction) await _events.EmitPositionSync(actor, from);
        if (action is JumpAction && result == ActionExecutionResult.Completed && actor.GridPosition != from)
            await StrideEnd.CheckAsync(actor, from, _events);
        await _events.EmitHpDelta(actor, actor, preHp);
        if (secondary != null) foreach (var entry in secondary) await _events.EmitHpDelta(actor, entry.Key, entry.Value);
        return result;
    }

    /// <summary>Run a self-targeted action. The second value is the start square a Sneak reports for its position sync.</summary>
    private async Task<(ActionExecutionResult Result, PF2eVec? From)> ExecuteSelfDispatch(BaseAction action, ICharacter actor)
    {
        if (action is BarrelingChargeAction charge) return (await charge.ExecuteSelectionAsync(actor, _grid, _events.Emit), null);
        if (action is BashingChargeAction bash) return (await bash.ExecuteSelectionAsync(actor, _grid, _events.Emit), null);
        if (action is JumpAction jump) return (await jump.ExecuteSelectionAsync(actor, _grid, _events.Emit), null);
        if (action is SpeedMovementAction alternate) return (await alternate.ExecuteSelectionAsync(actor, _events.Emit), null);
        if (action is SneakAction sneak) { var (result, from) = await ExecuteSneak(sneak, actor, null!); return (result, from); }
        if (action is AdministerElixirAction elixir) return (await ExecuteElixir(elixir, actor), null);
        return (await ExecuteReported(action, actor), null);
    }

    /// <summary>Drink a carried elixir. The engine action reports no explicit outcome, so the spent
    /// elixir is the sign it completed; the heal it applied reaches the board through the HP delta.</summary>
    private static async Task<ActionExecutionResult> ExecuteElixir(AdministerElixirAction elixir, ICharacter actor)
    {
        int before = elixir.GetRemaining(actor);
        await elixir.ExecuteAsync(actor);
        return elixir.GetRemaining(actor) < before ? ActionExecutionResult.Completed : ActionExecutionResult.Rejected;
    }

    /// <summary>The Strike-making action a player command is running, with its target and the square the player
    /// picked to Strike from, for the weapon prompt's forecast. Null between commands.</summary>
    internal StrikeChoice? Choosing { get; private set; }

    private Action<ResolvedStrikeEvent>? _choosingStruck;

    /// <summary>Start <see cref="Choosing"/> for a command. It records when the action's own Strike resolves.</summary>
    private StrikeChoice BeginChoosing(EncounterEvents channel, ICharacter actor, BaseAction action, ICharacter? target)
    {
        var choosing = Choosing = new StrikeChoice(actor, action) { Target = target };
        if (_choosingStruck != null) channel.StrikeResolved -= _choosingStruck;
        // A rogue activity Strikes through a stand-in source that carries the activity's id.
        _choosingStruck = strike =>
        {
            if (ReferenceEquals(strike.Attacker, actor) && strike.Context?.SourceAction is { } source
                && (ReferenceEquals(source, action) || source.ActionId == action.ActionId)) choosing.Struck = true;
        };
        channel.StrikeResolved += _choosingStruck;
        return choosing;
    }

    private void EndChoosing(EncounterEvents channel, StrikeChoice choosing)
    {
        if (!ReferenceEquals(Choosing, choosing)) return;
        Choosing = null;
        if (_choosingStruck != null) channel.StrikeResolved -= _choosingStruck;
        _choosingStruck = null;
    }

    internal static BaseAction? ResolveOwnedAction(ICharacter actor, string id)
    {
        var def = SkillActionCatalog.Get(id);
        if (def == null) return null;
        var action = !def.GrantedOnly ? def.CreateAction()
            : actor.Features?.GetAllGrantedActions().FirstOrDefault(a => SkillActionCatalog.IdForGrantedAction(a) == def.Id);
        return ActionOptionIds.Key(id) is { } key ? (action as IOptionedAction)?.With(key) : action;
    }

    private static Task<ActionExecutionResult> ExecuteReported(BaseAction action, ICharacter actor, ICharacter? target = null)
    {
        if (!action.SupportsExplicitExecutionResults)
            throw new System.NotSupportedException($"{action.GetType().Name} does not support explicit execution outcomes.");
        return action.ExecuteWithResultAsync(actor, target);
    }

    /// <summary>
    /// Runs the owned Core Shielded Stride command. Core validates the path, pays its cost, and
    /// suppresses movement reactions; the host supplies the grid and presentation events.
    /// </summary>
    internal Task<ActionExecutionResult> ExecuteShieldedStride(ICharacter actor, PF2eVec dest, PF2e.Data.MovementMode? mode = null)
    {
        var action = ResolveOwnedAction(actor, "shielded-stride") as ShieldedStrideAction;
        if (action == null || Ungilded.Rules.ClassAction.Restriction(actor, action) != null)
            return Task.FromResult(ActionExecutionResult.Rejected);
        return action.ExecuteToAsync(actor, _grid, dest, mode ?? ShieldedStrideAction.GetDefaultMode(actor, _grid), _events.Emit);
    }
}
