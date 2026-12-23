using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;
using Ungilded.Tutorial;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>Autobattle hands one hero's turns to the AI. The player can start and stop it during that hero's turn.</summary>
[TestFixture, NonParallelizable]
public class AutobattleHostTests
{
    private static readonly TimeSpan Limit = TimeSpan.FromSeconds(10);

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero = PresetCharacters.BuildPlayer(6);
        public readonly PF2eCharacter Friend = PresetCharacters.BuildRecruit(1, teamId: 1);
        public readonly PF2eCharacter Enemy = PresetCharacters.BuildRecruit(1, teamId: 2);
        public readonly List<BattleEvent> Presented = new();
        public readonly List<(ICharacter Actor, int Actions)> PlayerTurns = new();
        public readonly TaskCompletionSource<bool> Stop = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public Action<BattleEvent>? OnPresent;
        public Action<ICharacter>? OnPlayerTurn;
        public Func<BattleEvent, bool> StopAt;

        public Board()
        {
            Friend.Name = "Friend"; Enemy.Name = "Enemy";
            Session.Setup(new() { GridWidth = 12, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                RngSeed = 11, Party = { (Hero, new PF2eVec(3, 4)), (Friend, new PF2eVec(3, 6)) }, Enemies = { (Enemy, new PF2eVec(8, 4)) } });
            Session.Run(() => { foreach (var c in new[] { Hero, Friend, Enemy }) c.Health.GrantTempHP(1000); });
            StopAt = evt => evt.Type == BattleEventType.TurnStarted && evt.Source == Enemy;
            // The stop event holds the loop until the test cancels it.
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
                PlayerTurns.Add((actor, actor.Actions.TotalActionsRemaining));
                if (OnPlayerTurn != null) OnPlayerTurn(actor);
                else Session.RequestEndPlayerTurn();
            };
        }

        public bool Acted(ICharacter who) => Presented.Any(evt => evt.Source == who
            && evt.Type is BattleEventType.MovementStarted or BattleEventType.AttackRolled);

        public async Task Play()
        {
            var loop = Session.RunAsync();
            try { await Stop.Task.WaitAsync(Limit); }
            finally { Session.Runtime!.Cancel(); await loop.WaitAsync(Limit); }
        }

        public void Dispose() => Session.Teardown();
    }

    [Test]
    public async Task TheAiPlaysOnlyTheHeroOnAutobattle()
    {
        using var board = new Board();
        board.Session.SetAiToggle(board.Hero, true);
        ICharacter? during = null;
        board.OnPresent = evt => { if (evt.Type == BattleEventType.MovementStarted && evt.Source == board.Hero) during = board.Session.AutobattleActor; };
        await board.Play();
        Assert.That(board.PlayerTurns.Select(t => t.Actor), Is.EqualTo(new[] { board.Friend }), "only the friend gets a menu");
        Assert.That(board.Acted(board.Hero), Is.True);
        Assert.That(during, Is.SameAs(board.Hero));
        Assert.That(board.Session.AutobattleActor, Is.Null, "cleared once the turn ends");
    }

    [Test]
    public async Task StoppingMidTurnGivesThePlayerTheActionsLeft()
    {
        using var board = new Board();
        board.Session.SetAiToggle(board.Hero, true);
        string? delay = null;
        board.OnPresent = evt =>
        {
            if (evt.Type == BattleEventType.MovementStarted && evt.Source == board.Hero) board.Session.SetAiToggle(board.Hero, false);
        };
        board.OnPlayerTurn = actor =>
        {
            if (actor == board.Hero) delay = board.Session.DelayBlockedReason(actor);
            board.Session.RequestEndPlayerTurn();
        };
        await board.Play();
        Assert.That(board.PlayerTurns.Count(t => t.Actor == board.Hero), Is.EqualTo(1));
        Assert.That(board.PlayerTurns.First(t => t.Actor == board.Hero).Actions, Is.InRange(1, 2), "the AI spent its current action only");
        Assert.That(delay, Is.EqualTo(CombatSession.ActedThisTurnReason));
    }

    [Test]
    public async Task StartingMidTurnHandsTheTurnOver()
    {
        using var board = new Board();
        board.OnPlayerTurn = actor =>
        {
            if (actor == board.Hero) board.Session.SetAiToggle(actor, true);
            else board.Session.RequestEndPlayerTurn();
        };
        await board.Play();
        Assert.That(board.PlayerTurns.Count(t => t.Actor == board.Hero), Is.EqualTo(1), "the menu does not come back");
        Assert.That(board.Acted(board.Hero), Is.True);
    }

    [Test]
    public async Task StartingDuringAnActionWaitsForItToEnd()
    {
        using var board = new Board();
        bool activeAfterToggle = false, aiDuringStride = false, strideEnded = false;
        board.OnPresent = evt =>
        {
            if (evt.Type != BattleEventType.MovementStarted || evt.Source != board.Hero || strideEnded || activeAfterToggle) return;
            board.Session.SetAiToggle(board.Hero, true);
            activeAfterToggle = board.Session.PlayerTurnActive;
            aiDuringStride = board.Session.AutobattleActor != null;
        };
        var stride = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        board.OnPlayerTurn = actor =>
        {
            if (actor == board.Hero) _ = Stride();
            else board.Session.RequestEndPlayerTurn();
        };
        async Task Stride()
        {
            try
            {
                await board.Session.PlayerActions.ExecuteStride(board.Hero, new PF2eVec(4, 4));
                strideEnded = true;
                stride.TrySetResult(true);
            }
            catch (Exception error) { stride.TrySetException(error); }
        }
        await board.Play();
        await stride.Task.WaitAsync(Limit);
        Assert.That(activeAfterToggle, Is.True, "the player's Stride is still the turn's action");
        Assert.That(aiDuringStride, Is.False);
        Assert.That(board.PlayerTurns.Count(t => t.Actor == board.Hero), Is.EqualTo(1));
        Assert.That(board.Presented.Count(e => e.Source == board.Hero
            && e.Type is BattleEventType.MovementStarted or BattleEventType.AttackRolled), Is.GreaterThan(1), "the AI used the actions left");
    }

    [Test]
    public async Task StoppingAConfusedHeroLeavesTheTurnToTheEngine()
    {
        using var board = new Board();
        board.Session.Run(() => board.Hero.Conditions.AddCondition(ConditionDatabase.Instance.Confused));
        board.Session.SetAiToggle(board.Hero, true);
        board.OnPresent = evt =>
        {
            if (evt.Type == BattleEventType.MovementStarted && evt.Source == board.Hero) board.Session.SetAiToggle(board.Hero, false);
        };
        await board.Play();
        Assert.That(board.PlayerTurns.Any(t => t.Actor == board.Hero), Is.False, "confusion still picks the actions");
    }

    [Test]
    public void AScriptedFightRefusesAutobattle()
    {
        var hooks = new TutorialHooks();
        Assert.That(hooks.IsCommandAllowed(TutorialHooks.AutobattleCommand), Is.True);
        hooks.ControlLocked = true;
        Assert.That(hooks.IsCommandAllowed(TutorialHooks.AutobattleCommand), Is.False);
        Assert.That(hooks.IsCommandAllowed("Move"), Is.True);
    }
}
