using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// <see cref="CombatSetup.PlayOutDownedRounds"/> (freeplay): when every hero and every foe is down, the fight goes on
/// while a hero is dying or has persistent damage. Each dying hero rolls its recovery check at the start of its turn, no
/// turn waits for input, and then the fight is a win when a hero survived and a loss when every hero is dead.
/// </summary>
[TestFixture, NonParallelizable]
public class DownedRoundsHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter First = PresetCharacters.BuildPlayer(1);
        public readonly PF2eCharacter Second = PresetCharacters.BuildRecruit(1);
        public readonly PF2eCharacter Foe = PresetCharacters.BuildTharr(1, teamId: 2);
        public readonly TaskCompletionSource<BattleResult> Finished = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public int PlayerTurns;
        public int RecoveryChecks;

        public Board(bool playOut, Action<Board> down)
        {
            Session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                RngSeed = 7, PlayOutDownedRounds = playOut,
                Party = { (First, new PF2eVec(2, 2)), (Second, new PF2eVec(2, 4)) }, Enemies = { (Foe, new PF2eVec(6, 3)) } });
            Session.Run(() =>
            {
                foreach (var hero in new[] { First, Second })
                    hero.Health.DyingSystem.OnRecoveryCheck += _ => RecoveryChecks++;
                Foe.Health.TakeDamage(new DamageResult { TotalDamage = 10 * Foe.Health.MaxHP, DamageType = DamageType.Slashing });
                down(this);
            });
            Session.SetPresenter(_ => Task.CompletedTask);
            Session.PlayerTurnStarted += _ => { PlayerTurns++; Session.RequestEndPlayerTurn(); };
            Session.EncounterFinished += result => Finished.TrySetResult(result);
        }

        public void D20(params int[] rolls) => Session.Run(() => Session.Runtime!.Random.EnqueueD20(rolls));

        public async Task<BattleResult> RunAsync()
        {
            var loop = Session.RunAsync();
            try { return await Finished.Task.WaitAsync(TimeSpan.FromSeconds(20)); }
            finally { Session.Runtime?.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
        }

        public void Dispose() => Session.Teardown();
    }

    private static void Drop(PF2eCharacter hero)
        => hero.Health.TakeDamage(new DamageResult { TotalDamage = hero.Health.CurrentHP, DamageType = DamageType.Bludgeoning });

    private static void Stable(PF2eCharacter hero) { Drop(hero); hero.Health.DyingSystem.Stabilize(); }

    [Test]
    public async Task EveryHeroDownAfterTheLastFoeFallsRollsRecoveryChecksThenWins()
    {
        using var board = new Board(playOut: true, b => { Drop(b.First); Stable(b.Second); });
        // A 5 fails (dying 2), then a natural 20 is a critical success (dying 0).
        board.D20(5, 20);

        var result = await board.RunAsync();

        Assert.That(result, Is.EqualTo(BattleResult.Team1Wins), "a hero survived");
        Assert.That(board.RecoveryChecks, Is.EqualTo(2));
        Assert.That(board.First.Conditions.HasCondition(Condition.Dying), Is.False);
        Assert.That(board.First.Health.CurrentHP, Is.Zero, "stable at 0 HP; freeplay gets the survivors up");
        Assert.That(board.PlayerTurns, Is.Zero, "no turn waited for input from an unconscious hero");
    }

    [Test]
    public async Task EveryHeroDyingInTheEndIsALoss()
    {
        using var board = new Board(playOut: true, b => { Drop(b.First); Drop(b.Second); });
        board.D20(1, 1, 1, 1);

        var result = await board.RunAsync();

        Assert.That(result, Is.EqualTo(BattleResult.Team2Wins));
        Assert.That(board.First.Health.IsDead && board.Second.Health.IsDead, Is.True);
        Assert.That(board.PlayerTurns, Is.Zero);
    }

    [Test]
    public async Task AStableHeroWithPersistentDamageGoesDyingAgain()
    {
        using var board = new Board(playOut: true, b =>
        {
            Stable(b.First);
            Stable(b.Second);
            b.Second.Conditions.ApplyPersistentDamage(new DiceFormula(0, 0, 1), DamageType.Bleed);
        });
        // The bleed's turn-end tick makes the Second hero dying 2 (1 + wounded 1); its flat check (20) ends the bleed.
        // Next round the Second hero's recovery check (20) stabilizes it.
        board.D20(20, 20);

        var result = await board.RunAsync();

        Assert.That(result, Is.EqualTo(BattleResult.Team1Wins));
        Assert.That(board.RecoveryChecks, Is.EqualTo(1));
        Assert.That(board.Second.Conditions.GetConditionValue(ConditionDatabase.Instance.Wounded), Is.EqualTo(2),
            "it went dying again and lost it again");
        Assert.That(board.PlayerTurns, Is.Zero);
    }

    [Test]
    public async Task WithoutTheOptionTheFightEndsAsADraw()
    {
        using var board = new Board(playOut: false, b => { Drop(b.First); Stable(b.Second); });
        board.D20(5);

        var result = await board.RunAsync();

        Assert.That(result, Is.EqualTo(BattleResult.Draw));
        Assert.That(board.First.Conditions.HasCondition(Condition.Dying), Is.True);
    }
}
