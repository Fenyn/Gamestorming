using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// Plain C# ports of action_execution_spike checks. They run Ungilded's PlayerActionExecutor
/// against Core with the Prologue pregens and no Godot engine.
/// </summary>
[TestFixture]
public class PlayerActionParityTests
{
    [OneTimeSetUp]
    public void LoadPacks() => HostData.EnsureLoaded();

    [Test]
    public async Task Strike_Completes_SpendsOneAction_PresentsOneAttack()
    {
        using var arena = new Arena(2);
        int sequence = arena.Actor.Combat.ActionSequence;
        DiceRoller.EnqueueD20(12);
        DiceRoller.EnqueueDie(1);

        var result = await arena.Executor.ExecuteStrike(arena.Actor, arena.Target);

        Assert.That(result, Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(arena.Actor.Combat.ActionSequence, Is.EqualTo(sequence + 1));
        Assert.That(arena.Actor.Actions.TotalActionsRemaining, Is.EqualTo(2));
        var roll = arena.Events.Single(e => e.Type == BattleEventType.AttackRolled);
        Assert.That(roll.Get<string>(BattleEventKeys.Strike), Is.Not.Null.And.Not.Empty);
        Assert.That(roll.Extra![BattleEventKeys.RangedStrike], Is.False);
    }

    [Test]
    public async Task Step_Completes_AndMovesOccupancy()
    {
        using var arena = new Arena(4);
        int sequence = arena.Actor.Combat.ActionSequence;

        var result = await arena.Executor.ExecuteStep(arena.Actor, new PF2eVec(2, 1));

        Assert.That(result, Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(arena.Grid.GetGroundOccupant(new PF2eVec(1, 1)), Is.Null);
        Assert.That(arena.Grid.GetGroundOccupant(new PF2eVec(2, 1)), Is.SameAs(arena.Actor));
        Assert.That(arena.Actor.Combat.ActionSequence, Is.EqualTo(sequence + 1));
        Assert.That(arena.Actor.Actions.TotalActionsRemaining, Is.EqualTo(2));
    }

    [TestCase("strike")]
    [TestCase("stride")]
    [TestCase("step")]
    [TestCase("shield")]
    public async Task FailedFlatCheck_ReportsDisruption_AndSpendsOnce(string kind)
    {
        using var arena = new Arena(kind == "strike" ? 2 : 4);
        arena.Actor.Conditions.AddCondition(new ConditionDefinition
        {
            Condition = Condition.Frightened, DisplayName = "Action check", ActionFlatCheckDC = 5,
        });
        int sequence = arena.Actor.Combat.ActionSequence;
        int hp = arena.Target.Health.CurrentHP;
        DiceRoller.EnqueueD20(1);

        var result = kind switch
        {
            "strike" => await arena.Executor.ExecuteStrike(arena.Actor, arena.Target),
            "stride" => await arena.Executor.ExecuteStride(arena.Actor, new PF2eVec(3, 1)),
            "step" => await arena.Executor.ExecuteStep(arena.Actor, new PF2eVec(2, 1)),
            _ => await arena.Executor.ExecuteRaiseShield(arena.Actor),
        };

        Assert.That(result, Is.EqualTo(ActionExecutionResult.Disrupted));
        Assert.That(arena.Actor.Actions.TotalActionsRemaining, Is.EqualTo(2));
        Assert.That(arena.Actor.Combat.ActionSequence, Is.EqualTo(sequence + 1));
        Assert.That(arena.Actor.GridPosition, Is.EqualTo(new PF2eVec(1, 1)));
        Assert.That(arena.Grid.GetGroundOccupant(new PF2eVec(1, 1)), Is.SameAs(arena.Actor));
        Assert.That(arena.Target.Health.CurrentHP, Is.EqualTo(hp));
        Assert.That(arena.Events.Any(e => e.Type is BattleEventType.AttackRolled or BattleEventType.MovementStarted
            or BattleEventType.MovementStep or BattleEventType.ShieldRaised), Is.False);
        Assert.That(DiceRoller.HasD20Overrides, Is.False);
    }

    [Test]
    public async Task LowSpeedStep_IsRejected_AndSpendsNothing()
    {
        using var arena = new Arena(5);
        arena.Actor.Stats.BaseSpeedInFeet = 5;

        Assert.That(arena.Executor.GetStepTiles(arena.Actor), Is.Empty);
        Assert.That(await arena.Executor.ExecuteStep(arena.Actor, new PF2eVec(2, 1)),
            Is.EqualTo(ActionExecutionResult.Rejected));
        Assert.That(arena.Actor.Actions.TotalActionsRemaining, Is.EqualTo(3));
    }

    /// <summary>One encounter whose runtime stays entered for the test until disposal.</summary>
    private sealed class Arena : IDisposable
    {
        public BattleGrid Grid { get; } = BattleGrid.CreateFlat(10, 8);
        public PF2eCharacter Actor { get; } = PrologueCast.BuildPlayer();
        public PF2eCharacter Target { get; } = PrologueCast.BuildFriend(teamId: 2);
        public List<BattleEvent> Events { get; } = new();
        public PlayerActionExecutor Executor { get; }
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
