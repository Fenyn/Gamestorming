using PF2e.Core;
using PF2e.Data;
using PF2e.Import;
using PF2e.TurnManagement;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// Two complete <see cref="CombatSession"/>s set up and run at once, as two scenes would. No
/// session installs its runtime, so nothing rejects the second one, and each session's seam
/// enters its own runtime. Interleaved, each plays exactly its sequential run.
/// </summary>
[TestFixture, NonParallelizable]
public class TwoSessionHostTests
{
    private EnemyDefinition _soldier = null!;

    [OneTimeSetUp]
    public void LoadCreature()
    {
        HostData.EnsureLoaded();
        _soldier = GameDataLoader.LoadCreature(Path.Combine(HostData.PacksRoot, "pathfinder-monster-core", "hobgoblin-soldier.json"));
    }

    [Test]
    public void TwoSessions_SetUpTogether_EachSeamEntersItsOwnRuntime()
    {
        using var first = new SessionRun(_soldier, 101, "first", new List<string>());
        using var second = new SessionRun(_soldier, 202, "second", new List<string>());

        Assert.That(first.Session.Runtime, Is.Not.SameAs(second.Session.Runtime));
        Assert.That(EncounterRuntime.Current, Is.Null, "setup leaves no runtime entered");
        Assert.That(first.Session.Query(() => TurnManager.Instance), Is.SameAs(first.Session.Runtime!.World.Turns));
        Assert.That(second.Session.Query(() => TurnManager.Instance), Is.SameAs(second.Session.Runtime!.World.Turns));
        first.Session.Run(() => Assert.That(EncounterRuntime.Current, Is.SameAs(first.Session.Runtime)));
        second.Session.Run(() => Assert.That(EncounterRuntime.Current, Is.SameAs(second.Session.Runtime)));
        Assert.That(first.Session.SpellZones, Is.Not.SameAs(second.Session.SpellZones), "each session owns its spell zones");
    }

    [Test]
    public void TwoSessions_RunAtOnce_PlayTheirSequentialRuns()
    {
        var sequential = new List<string>();
        using var firstAlone = new SessionRun(_soldier, 101, "first", sequential);
        var firstAloneResult = Pump.Run(firstAlone.Run);
        using var secondAlone = new SessionRun(_soldier, 202, "second", sequential);
        var secondAloneResult = Pump.Run(secondAlone.Run);

        var order = new List<string>();
        using var first = new SessionRun(_soldier, 101, "first", order);
        using var second = new SessionRun(_soldier, 202, "second", order);
        var results = Pump.Run(() => Task.WhenAll(first.Run(), second.Run()));

        Assert.That(results, Is.EqualTo(new[] { firstAloneResult, secondAloneResult }));
        Assert.That(results, Has.None.EqualTo(BattleResult.InProgress), "both fights reached a result");
        Assert.That(first.Log, Is.EqualTo(firstAlone.Log), "the first session does not depend on the second");
        Assert.That(second.Log, Is.EqualTo(secondAlone.Log), "the second session does not depend on the first");
        Assert.That(order.Zip(order.Skip(1)).Count(pair => pair.First != pair.Second), Is.GreaterThan(10), "the sessions alternated");
        foreach (var run in new[] { first, second })
        {
            Assert.That(run.Log.Any(line => line.StartsWith(nameof(BattleEventType.AttackRolled))), Is.True);
            Assert.That(run.ForeignEvents, Is.Zero, "events name only this session's combatants");
        }
    }

    [Test]
    public void TearingDownOneSession_LeavesTheOtherWired()
    {
        using var first = new SessionRun(_soldier, 101, "first", new List<string>());
        using var second = new SessionRun(_soldier, 202, "second", new List<string>());
        var turns = second.Session.Runtime!.World.Turns;

        first.Dispose();

        Assert.That(first.Session.Runtime!.Cancellation.IsCancellationRequested, Is.True);
        Assert.That(second.Session.Runtime!.Cancellation.IsCancellationRequested, Is.False);
        Assert.That(second.Session.Query(() => TurnManager.Instance), Is.SameAs(turns));
        Assert.That(second.Session.SpellZones?.Released, Is.False);
    }

    /// <summary>One session with an AI hobgoblin on each side, presented to a log.</summary>
    private sealed class SessionRun : IDisposable
    {
        public CombatSession Session { get; } = new();
        public List<string> Log { get; } = new();
        public int ForeignEvents { get; private set; }

        private readonly PF2eCharacter _a;
        private readonly PF2eCharacter _b;
        private readonly List<string> _order;
        private readonly string _tag;
        private BattleResult _result = BattleResult.InProgress;

        public SessionRun(EnemyDefinition creature, int seed, string tag, List<string> order)
        {
            _order = order;
            _tag = tag;
            _a = CreatureFactory.Create(creature, teamId: 1);
            _a.Name = tag + " A";
            _b = CreatureFactory.Create(creature, teamId: 2);
            _b.Name = tag + " B";
            Session.Setup(new CombatSetup
            {
                GridWidth = 10,
                GridHeight = 10,
                RngSeed = seed,
                Party = { (_a, new PF2eVec(2, 5)) },
                Enemies = { (_b, new PF2eVec(7, 5)) },
            });
            Session.SetAiToggle(_a, true);
            Session.SetPresenter(Present);
            Session.EncounterFinished += result => _result = result;
        }

        private async Task Present(BattleEvent evt)
        {
            Log.Add($"{evt.Type}|{evt.Source?.Name}|{evt.Target?.Name}|{evt.Description}|{evt.IntValue}|{evt.Degree}");
            _order.Add(_tag);
            if (!Owns(evt.Source) || !Owns(evt.Target)) ForeignEvents++;
            await Task.Yield();
        }

        private bool Owns(ICharacter? character) => character == null || character == _a || character == _b;

        public async Task<BattleResult> Run()
        {
            await Session.RunAsync();
            return _result;
        }

        public void Dispose() => Session.Teardown();
    }
}
