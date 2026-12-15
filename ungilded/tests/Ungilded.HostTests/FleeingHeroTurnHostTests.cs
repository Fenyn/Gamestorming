using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// fleeing.json: "you must spend each of your actions trying to escape the source of the fleeing condition as
/// expediently as possible", and "You can't Delay or Ready while fleeing". The engine AI plays a fleeing hero's turn,
/// as it plays a confused one's; when fleeing ends mid-turn, the player takes the actions left.
/// </summary>
[TestFixture, NonParallelizable]
public class FleeingHeroTurnHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Enemy;
        public readonly List<BattleEvent> Presented = new();
        public readonly List<int> PlayerTurnActions = new();
        public readonly TaskCompletionSource<bool> Stop = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public Func<BattleEvent, bool> StopAt;
        public Action<BattleEvent>? OnPresent;
        public Action? OnPlayerTurn;
        public EncounterRuntime Runtime => Session.Runtime!;

        public Board(PF2eCharacter hero, PF2eVec enemyAt)
        {
            Hero = hero;
            Enemy = PresetCharacters.BuildRecruit(1, teamId: 2); Enemy.Name = "Feared enemy";
            Session.Setup(new() { GridWidth = 12, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                RngSeed = 11, Party = { (Hero, new PF2eVec(5, 4)) }, Enemies = { (Enemy, enemyAt) } });
            Session.Run(() => { Hero.Health.GrantTempHP(1000); Enemy.Health.GrantTempHP(1000); });
            StopAt = evt => evt.Type == BattleEventType.TurnStarted && evt.Source == Enemy;
            // The stop event holds the loop until the test cancels it, so the checks read one stretch of the fight.
            var hold = new TaskCompletionSource<bool>();
            Session.SetPresenter(async evt =>
            {
                Presented.Add(evt);
                OnPresent?.Invoke(evt);
                if (!StopAt(evt)) return;
                Stop.TrySetResult(true);
                await hold.Task;
            });
            Session.PlayerTurnStarted += actor =>
            {
                if (actor != Hero) return;
                PlayerTurnActions.Add(Hero.Actions.TotalActionsRemaining);
                OnPlayerTurn?.Invoke();
            };
        }

        public void Flee(ICharacter creature, ICharacter source)
            => Session.Run(() => creature.Conditions.AddCondition(ConditionDatabase.Instance.Fleeing, source: source));

        /// <summary>Squares between two Medium creatures on the flat board.</summary>
        public static int Distance(ICharacter a, ICharacter b)
            => Math.Max(Math.Abs(a.GridPosition.x - b.GridPosition.x), Math.Abs(a.GridPosition.y - b.GridPosition.y));

        public int Moves(ICharacter mover) => Presented.Count(evt => evt.Type == BattleEventType.MovementStarted && evt.Source == mover);

        public void Dispose() => Session.Teardown();
    }

    [Test]
    public async Task AFleeingHeroMovesAwayWithNoMenu()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6), new PF2eVec(6, 4));
        board.Flee(board.Hero, board.Enemy);
        int before = Board.Distance(board.Hero, board.Enemy);
        Assert.That(board.Session.Query(() => board.Session.IsPlayerControlled(board.Hero)), Is.False);
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await board.Stop.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.PlayerTurnActions, Is.Empty, "no menu opens for the fleeing hero");
            Assert.That(board.Moves(board.Hero), Is.GreaterThan(0));
            Assert.That(Board.Distance(board.Hero, board.Enemy), Is.GreaterThan(before), "the hero ran from the source");
            Assert.That(board.Presented.Any(evt => evt.Type == BattleEventType.AttackRolled && evt.Source == board.Hero), Is.False);
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    [Test]
    public void AFleeingHeroCannotDelayOrReady()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6), new PF2eVec(6, 4));
        using var entered = board.Runtime.Enter();
        board.Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { board.Hero, board.Enemy });
        board.Flee(board.Hero, board.Enemy);
        string? core = board.Hero.Conditions.GetDelayRestriction();
        Assert.That(core, Is.Not.Null);
        Assert.That(board.Session.DelayBlockedReason(board.Hero), Is.EqualTo(core), "Core's own reason");
        var ready = board.Session.PlayerActions.GetSkillEntries(board.Hero).Single(entry => entry.ActionId == "ready");
        Assert.That(ready.Castable, Is.False);
        Assert.That(ready.UnavailableReason, Is.EqualTo(core));
    }

    [Test]
    public async Task FleeingEndingMidTurnHandsTheActionsLeftToThePlayer()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6), new PF2eVec(6, 4));
        board.Flee(board.Hero, board.Enemy);
        board.OnPresent = evt =>
        {
            if (evt.Type == BattleEventType.MovementStarted && evt.Source == board.Hero && FleeingRules.IsFleeing(board.Hero))
                board.Hero.Conditions.RemoveCondition(ConditionDatabase.Instance.Fleeing);
        };
        string? delay = null;
        board.OnPlayerTurn = () => { delay = board.Session.DelayBlockedReason(board.Hero); board.Session.RequestEndPlayerTurn(); };
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await board.Stop.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.Moves(board.Hero), Is.EqualTo(1), "the AI stops once the hero no longer flees");
            Assert.That(board.PlayerTurnActions, Has.Count.EqualTo(1));
            Assert.That(board.PlayerTurnActions[0], Is.InRange(1, 2), "only the actions the AI did not spend");
            Assert.That(delay, Is.EqualTo(CombatSession.ActedThisTurnReason));
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    private static int Attacks(Board board) => board.Presented.Count(evt => evt.Type == BattleEventType.AttackRolled && evt.Source == board.Hero);

    [Test]
    public async Task FleeingEndingWhileConfusedGetsAConfusedPlan()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6), new PF2eVec(6, 4));
        board.Flee(board.Hero, board.Enemy);
        board.Session.Run(() => board.Hero.Conditions.AddCondition(ConditionDatabase.Instance.Confused));
        int attacksWhileFleeing = -1;
        board.OnPresent = evt =>
        {
            if (evt.Type != BattleEventType.MovementStarted || evt.Source != board.Hero || !FleeingRules.IsFleeing(board.Hero)) return;
            attacksWhileFleeing = Attacks(board);
            board.Hero.Conditions.RemoveCondition(ConditionDatabase.Instance.Fleeing);
        };
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await board.Stop.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.PlayerTurnActions, Is.Empty, "still confused, so no menu");
            Assert.That(attacksWhileFleeing, Is.Zero, "the fleeing plan moved first");
            Assert.That(Attacks(board), Is.GreaterThan(0), "the new Confused plan Strikes with the actions left");
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    [Test]
    public async Task AConfusedHeroThatStartsFleeingGetsAFleeingPlan()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6), new PF2eVec(6, 4));
        board.Session.Run(() => board.Hero.Conditions.AddCondition(ConditionDatabase.Instance.Confused));
        int distanceAtSwitch = -1, movesAtSwitch = -1;
        board.OnPresent = evt =>
        {
            if (evt.Type != BattleEventType.AttackRolled || evt.Source != board.Hero || FleeingRules.IsFleeing(board.Hero)) return;
            distanceAtSwitch = Board.Distance(board.Hero, board.Enemy);
            movesAtSwitch = board.Moves(board.Hero);
            board.Hero.Conditions.AddCondition(ConditionDatabase.Instance.Fleeing, source: board.Enemy);
        };
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await board.Stop.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.PlayerTurnActions, Is.Empty);
            Assert.That(Attacks(board), Is.EqualTo(1), "the Confused plan's Strikes stop once the hero flees");
            Assert.That(board.Moves(board.Hero), Is.GreaterThan(movesAtSwitch), "the new Fleeing plan moves");
            Assert.That(Board.Distance(board.Hero, board.Enemy), Is.GreaterThan(distanceAtSwitch), "away from the source");
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    [Test]
    public async Task FearsCriticalFailureMakesTheEnemyRunOnItsTurn()
    {
        var caster = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find("vasska")!, 3);
        using var board = new Board(caster, new PF2eVec(7, 4));
        var cast = new TaskCompletionSource<ActionExecutionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
        board.OnPlayerTurn = () => _ = Cast();
        async Task Cast()
        {
            try
            {
                board.Runtime.Random.EnqueueD20(1);
                cast.TrySetResult(await board.Session.PlayerActions.ExecuteCast(caster, PresetSpells.FearId, -1, board.Enemy.GridPosition));
                board.Session.RequestEndPlayerTurn();
            }
            catch (Exception error) { cast.TrySetException(error); }
        }
        int before = Board.Distance(caster, board.Enemy);
        board.StopAt = evt => evt.Type == BattleEventType.TurnEnded && evt.Source == board.Enemy;
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await cast.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.EqualTo(ActionExecutionResult.Completed));
            Assert.That(await board.Stop.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.Enemy.Conditions.GetConditionValue(ConditionDatabase.Instance.Frightened), Is.GreaterThan(0));
            Assert.That(board.Moves(board.Enemy), Is.GreaterThan(0), "the feared enemy moves on its turn");
            Assert.That(Board.Distance(caster, board.Enemy), Is.GreaterThan(before), "away from the caster");
            Assert.That(board.Presented.Any(evt => evt.Type == BattleEventType.AttackRolled && evt.Source == board.Enemy), Is.False);
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }
}
