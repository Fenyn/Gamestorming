using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// confused.json: "Your targets are determined randomly by the GM", so the engine AI plays a confused hero's
/// turn and the player gets no menu. When the confusion ends mid-turn, the player takes the actions left.
/// </summary>
[TestFixture, NonParallelizable]
public class ConfusedHeroTurnHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Enemy;
        public readonly List<BattleEvent> Presented = new();
        public readonly List<int> PlayerTurnActions = new();
        public readonly TaskCompletionSource<bool> EnemyTurn = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public Func<BattleEvent, Task>? OnPresent;
        public Action? OnPlayerTurn;
        public EncounterRuntime Runtime => Session.Runtime!;
        public ConditionDefinition Confused => ConditionDatabase.Instance.Confused;

        public Board(bool confused)
        {
            Hero = PresetCharacters.BuildPlayer(6);
            Enemy = PresetCharacters.BuildRecruit(1, teamId: 2); Enemy.Name = "Target enemy";
            Session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                RngSeed = 7, Party = { (Hero, new PF2eVec(2, 2)) }, Enemies = { (Enemy, new PF2eVec(3, 2)) } });
            Session.Run(() =>
            {
                Hero.Health.GrantTempHP(1000); Enemy.Health.GrantTempHP(1000);
                if (confused) Hero.Conditions.AddCondition(Confused);
            });
            // The enemy's turn start holds the loop until the test cancels it, so the checks read the hero's
            // first turn only.
            var hold = new TaskCompletionSource<bool>();
            Session.SetPresenter(async evt =>
            {
                Presented.Add(evt);
                if (OnPresent != null) await OnPresent(evt);
                if (evt.Type != BattleEventType.TurnStarted || evt.Source != Enemy) return;
                EnemyTurn.TrySetResult(true);
                await hold.Task;
            });
            Session.PlayerTurnStarted += actor =>
            {
                if (actor != Hero) return;
                PlayerTurnActions.Add(Hero.Actions.TotalActionsRemaining);
                OnPlayerTurn?.Invoke();
            };
        }

        public int HeroAttacks => Presented.Count(evt => evt.Type == BattleEventType.AttackRolled && evt.Source == Hero);

        public void Dispose() => Session.Teardown();
    }

    [Test]
    public async Task ConfusedHeroTurnIsPlayedByTheAiWithNoMenu()
    {
        using var board = new Board(confused: true);
        Assert.That(board.Session.Query(() => board.Session.IsPlayerControlled(board.Hero)), Is.False,
            "a confused hero is not under player control, so its actions pace like an enemy's");
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await board.EnemyTurn.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.PlayerTurnActions, Is.Empty, "no menu opens for the confused hero");
            Assert.That(board.HeroAttacks, Is.GreaterThan(0), "the AI Strikes for the hero and the roll is presented");
            Assert.That(board.Presented.Where(evt => evt.Type == BattleEventType.TurnStarted).Take(2).Select(evt => evt.Source),
                Is.EqualTo(new ICharacter[] { board.Hero, board.Enemy }));
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    [Test]
    public async Task ConfusionEndingMidTurnHandsTheActionsLeftToThePlayer()
    {
        using var board = new Board(confused: true);
        board.OnPresent = evt =>
        {
            if (evt.Type == BattleEventType.AttackRolled && evt.Source == board.Hero && ConfusedRules.IsConfused(board.Hero))
                board.Hero.Conditions.RemoveCondition(board.Confused);
            return Task.CompletedTask;
        };
        string? delayReason = null;
        bool controlled = false;
        board.OnPlayerTurn = () =>
        {
            delayReason = board.Session.DelayBlockedReason(board.Hero);
            controlled = board.Session.IsPlayerControlled(board.Hero);
            board.Session.RequestEndPlayerTurn();
        };
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await board.EnemyTurn.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.HeroAttacks, Is.EqualTo(1), "the AI stops once the hero is no longer confused");
            Assert.That(board.PlayerTurnActions, Has.Count.EqualTo(1), "the player gets the rest of the turn");
            Assert.That(board.PlayerTurnActions[0], Is.InRange(1, 2), "only the actions the AI did not spend");
            Assert.That(controlled, Is.True);
            Assert.That(delayReason, Is.EqualTo(CombatSession.ActedThisTurnReason), "the turn already acted, so it cannot Delay");
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    [Test]
    public async Task HeroConfusedDuringItsOwnTurnHandsTheActionsLeftToTheAi()
    {
        using var board = new Board(confused: false);
        board.OnPresent = evt =>
        {
            if (evt.Type == BattleEventType.AttackRolled && evt.Source == board.Hero && !ConfusedRules.IsConfused(board.Hero))
                board.Hero.Conditions.AddCondition(board.Confused);
            return Task.CompletedTask;
        };
        var strike = new TaskCompletionSource<ActionExecutionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
        board.OnPlayerTurn = () => _ = Strike();
        async Task Strike()
        {
            try { strike.TrySetResult(await board.Session.PlayerActions.ExecuteStrike(board.Hero, board.Enemy)); }
            catch (Exception error) { strike.TrySetException(error); }
        }
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await strike.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.EqualTo(ActionExecutionResult.Completed));
            Assert.That(await board.EnemyTurn.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            Assert.That(board.PlayerTurnActions, Is.EqualTo(new[] { 3 }), "the menu opened once, before the confusion");
            Assert.That(board.HeroAttacks, Is.GreaterThan(1), "the AI spent the actions left");
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }
}
