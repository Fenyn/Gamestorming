using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2e.Conditions;
using PF2e.Actions;
using PF2e.ActionSystem;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Events;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Player actions obey Core commitment failures and preserve grid occupancy.</summary>
public partial class ActionExecutionSpike : SpikeBase
{
    protected override async Task RunSpikeAsync(DataManager data)
    {
        foreach (string kind in new[] { "strike", "stride", "step", "crawl", "charge", "shield" })
            await CheckFailedAction(kind);
        await CheckSuccessfulStrike();
        await CheckSuccessfulStep();
        await CheckRestrictedStrikePool();
        await CheckStepPreview();
        await CheckSuccessfulShield();
        await CheckInterruptedMovement();
        await CheckCancellation();
        await CheckDisruptedChargeStrike();
        await CheckSlotRankPicker();
        await CheckCompulsionBlock();
    }

    private async Task CheckFailedAction(string kind)
    {
        using var arena = new Arena(kind == "strike" ? 2 : 4);
        if (kind == "crawl") arena.Actor.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
        arena.Actor.Conditions.AddCondition(new ConditionDefinition
        {
            Condition = Condition.Frightened, DisplayName = "Action check", ActionFlatCheckDC = 5,
        });
        int sequence = arena.Actor.Combat.ActionSequence;
        int hp = arena.Target.Health.CurrentHP;
        arena.Runtime.Random.EnqueueD20(1);
        var result = kind switch
        {
            "strike" => await arena.Executor.ExecuteStrike(arena.Actor, arena.Target),
            "stride" => await arena.Executor.ExecuteStride(arena.Actor, new PF2eVec(3, 1)),
            "step" => await arena.Executor.ExecuteStep(arena.Actor, new PF2eVec(2, 1)),
            "crawl" => await arena.Executor.ExecuteCrawl(arena.Actor, new PF2eVec(2, 1)),
            "shield" => await arena.Executor.ExecuteRaiseShield(arena.Actor),
            _ => await arena.Executor.ExecuteSkillAction(arena.Actor, "sudden-charge", arena.Target.GridPosition),
        };
        Check($"{kind}: a failed check reports disruption", result == ActionExecutionResult.Disrupted);
        Check($"{kind}: cost spent once", arena.Actor.Actions.TotalActionsRemaining == (kind == "charge" ? 1 : 2));
        Check($"{kind}: action sequence advanced once", arena.Actor.Combat.ActionSequence == sequence + 1);
        Check($"{kind}: actor position unchanged", arena.Actor.GridPosition == new PF2eVec(1, 1));
        Check($"{kind}: origin remains occupied", arena.Grid.GetGroundOccupant(new PF2eVec(1, 1)) == arena.Actor);
        Check($"{kind}: target HP unchanged", arena.Target.Health.CurrentHP == hp);
        Check($"{kind}: no success presentation", !arena.Events.Any(e => e.Type is
            BattleEventType.AttackRolled or BattleEventType.MovementStarted or BattleEventType.MovementStep
            or BattleEventType.ShieldRaised));
        Check($"{kind}: flat-check die consumed", !arena.Runtime.Random.HasD20Overrides);
        if (kind == "shield") Check("Failed shield check leaves shield lowered", !arena.Actor.Equipment.IsShieldRaised);
    }

    private async Task CheckRestrictedStrikePool()
    {
        using var arena = new Arena(2);
        arena.Actor.Actions.TryConsumeActions(3);
        arena.Actor.Actions.AddActionPool(new ActionPool("attack-only", "Attack only", 1)
        {
            CustomRestriction = traits => traits.HasTraitById(TraitIds.Attack),
        });
        Check("Attack-only pool cannot highlight Step", arena.Executor.GetStepTiles(arena.Actor).Count == 0);
        arena.Runtime.Random.EnqueueD20(1);
        Check("Strike uses Attack-only pool", await arena.Executor.ExecuteStrike(arena.Actor, arena.Target) == ActionExecutionResult.Completed);
        Check("Strike consumes bonus pool", arena.Actor.Actions.TotalActionsRemaining == 0);
        Check("Bonus Strike presents once", arena.Events.Count(e => e.Type == BattleEventType.AttackRolled) == 1);
    }

    private async Task CheckStepPreview()
    {
        using var arena = new Arena(5);
        var destination = new PF2eVec(2, 1);
        arena.Actor.Stats.BaseSpeedInFeet = 5;
        Check("Low Speed has no Step highlights", arena.Executor.GetStepTiles(arena.Actor).Count == 0);
        Check("Low Speed Step rejected", await arena.Executor.ExecuteStep(arena.Actor, destination) == ActionExecutionResult.Rejected);
        arena.Actor.Stats.BaseSpeedInFeet = 25;
        arena.Grid.RemoveCreature(arena.Actor);
        arena.Actor.Stats.Ancestry = new AncestryDefinition { Size = CreatureSize.Large };
        arena.Actor.InvalidateSizeCache();
        arena.Grid.PlaceCreature(arena.Actor, new PF2eVec(1, 1));
        arena.Grid.GetTile(new PF2eVec(3, 2)).BaseMovementCost = 2;
        Check("Step preview checks full footprint", !arena.Executor.GetStepTiles(arena.Actor).Contains(destination));
        Check("Full footprint terrain Step rejected", await arena.Executor.ExecuteStep(arena.Actor, destination) == ActionExecutionResult.Rejected);
        Check("Rejected Steps spend nothing", arena.Actor.Actions.TotalActionsRemaining == 3);
    }

    private async Task CheckSuccessfulShield()
    {
        using var arena = new Arena(4);
        Check("Raise Shield completes", await arena.Executor.ExecuteRaiseShield(arena.Actor) == ActionExecutionResult.Completed);
        Check("Raise Shield raises the shield", arena.Actor.Equipment.IsShieldRaised);
        Check("Raise Shield presents once", arena.Events.Count(e => e.Type == BattleEventType.ShieldRaised) == 1);
        Check("Raise Shield spends once", arena.Actor.Actions.TotalActionsRemaining == 2);
    }

    private async Task CheckSuccessfulStrike()
    {
        using var arena = new Arena(2);
        int sequence = arena.Actor.Combat.ActionSequence;
        arena.Runtime.Random.EnqueueD20(12);
        arena.Runtime.Random.EnqueueDie(1);
        Check("Strike completes", await arena.Executor.ExecuteStrike(arena.Actor, arena.Target) == ActionExecutionResult.Completed);
        Check("Strike advances sequence once", arena.Actor.Combat.ActionSequence == sequence + 1);
        Check("Strike spends one action", arena.Actor.Actions.TotalActionsRemaining == 2);
        Check("Strike presents one attack", arena.Events.Count(e => e.Type == BattleEventType.AttackRolled) == 1);
    }

    private async Task CheckSuccessfulStep()
    {
        using var arena = new Arena(4);
        int sequence = arena.Actor.Combat.ActionSequence;
        Check("Step completes", await arena.Executor.ExecuteStep(arena.Actor, new PF2eVec(2, 1)) == ActionExecutionResult.Completed);
        Check("Step clears old occupancy", arena.Grid.GetGroundOccupant(new PF2eVec(1, 1)) == null);
        Check("Step fills destination", arena.Grid.GetGroundOccupant(new PF2eVec(2, 1)) == arena.Actor);
        Check("Step advances sequence once", arena.Actor.Combat.ActionSequence == sequence + 1);
        Check("Step spends one action", arena.Actor.Actions.TotalActionsRemaining == 2);
    }

    private async Task CheckInterruptedMovement()
    {
        foreach (bool charge in new[] { false, true })
        {
            using var arena = new Arena(5);
            string kind = charge ? "Charge" : "Stride";
            int sequence = arena.Actor.Combat.ActionSequence;
            void Interrupt(BeforeMoveEventArgs args)
            {
                if (ReferenceEquals(args.Actor, arena.Actor)) args.Cancelled = true;
            }
            arena.Runtime.Movement.OnBeforeMove += Interrupt;
            ActionExecutionResult result;
            try
            {
                result = charge
                    ? await arena.Executor.ExecuteSuddenCharge(arena.Actor, arena.Target)
                    : await arena.Executor.ExecuteStride(arena.Actor, new PF2eVec(3, 1));
            }
            finally { arena.Runtime.Movement.OnBeforeMove -= Interrupt; }
            Check($"{kind}: movement interruption propagates through facade", result == ActionExecutionResult.Disrupted);
            Check($"{kind}: interruption spends cost once", arena.Actor.Actions.TotalActionsRemaining == (charge ? 1 : 2));
            Check($"{kind}: interruption advances sequence once", arena.Actor.Combat.ActionSequence == sequence + 1);
            Check($"{kind}: interruption preserves origin occupancy", arena.Actor.GridPosition == new PF2eVec(1, 1)
                && arena.Grid.GetGroundOccupant(arena.Actor.GridPosition) == arena.Actor);
            Check($"{kind}: interruption emits no attack or movement step", !arena.Events.Any(e => e.Type is
                BattleEventType.AttackRolled or BattleEventType.MovementStep));
        }
    }

    private async Task CheckCancellation()
    {
        using var arena = new Arena(5);
        void Cancel(BeforeMoveEventArgs args) => throw new OperationCanceledException();
        arena.Runtime.Movement.OnBeforeMove += Cancel;
        bool cancelled = false;
        try { await arena.Executor.ExecuteStride(arena.Actor, new PF2eVec(3, 1)); }
        catch (OperationCanceledException) { cancelled = true; }
        finally { arena.Runtime.Movement.OnBeforeMove -= Cancel; }
        Check("Cancellation remains an exception through the facade", cancelled);
        Check("Cancellation after commitment preserves spent action", arena.Actor.Actions.TotalActionsRemaining == 2);
    }

    private async Task CheckDisruptedChargeStrike()
    {
        using var arena = new Arena(2);
        arena.Target.Conditions.AddCondition(new ConditionDefinition { Condition = Condition.Unnoticed });
        var result = await arena.Executor.ExecuteSuddenCharge(arena.Actor, arena.Target);
        Check("Charge strike interruption returns Disrupted", result == ActionExecutionResult.Disrupted);
        Check("Charge strike interruption preserves committed cost", arena.Actor.Actions.TotalActionsRemaining == 1);
        Check("Charge strike interruption has no completion presentation", !arena.Events.Any(e => e.Type is
            BattleEventType.ActionUsed or BattleEventType.AttackRolled));
    }

    private sealed class Arena : IDisposable
    {
        public BattleGrid Grid { get; } = BattleGrid.CreateFlat(10, 8);
        public PF2eCharacter Actor { get; } = PrologueCast.BuildPlayer();
        public PF2eCharacter Target { get; } = PrologueCast.BuildFriend(teamId: 2);
        public List<BattleEvent> Events { get; } = new();
        public PlayerActionExecutor Executor { get; }

        /// <summary>The encounter's runtime. It stays entered for the check until disposal.</summary>
        public EncounterRuntime Runtime => _scope.Runtime;
        private readonly EngineEncounterScope _scope;
        private readonly IDisposable _entered;

        public Arena(int targetX)
        {
            _scope = new EngineEncounterScope(Grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
            _entered = _scope.Runtime.Enter();
            Grid.PlaceCreature(Actor, new PF2eVec(1, 1));
            Grid.PlaceCreature(Target, new PF2eVec(targetX, 1));
            _scope.Registry.Register(Actor);
            _scope.Registry.Register(Target);
            var runner = new BattleRunner(_scope.Runtime);
            runner.SetPresenter(e => { Events.Add(e); return Task.CompletedTask; });
            Executor = new PlayerActionExecutor(runner, Grid, PresetSpells.Get);
            Actor.Actions.RefillActions();
        }

        public void Dispose()
        {
            _entered.Dispose();
            _scope.Dispose();
        }
    }
}
