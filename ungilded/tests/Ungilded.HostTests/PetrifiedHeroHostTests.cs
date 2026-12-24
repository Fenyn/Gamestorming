using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>Heroes turned to stone: a party that is all statues loses the fight, a statue's turn passes, and an expedition goes
/// on while someone is still flesh.</summary>
[TestFixture, NonParallelizable]
public class PetrifiedHeroHostTests
{
    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static ConditionDefinition Stone => ConditionDatabase.Instance.GetCondition(Condition.Petrified);

    private static void Petrify(ICharacter creature, int? rounds = null)
        => creature.Conditions.AddCondition(Stone, duration: rounds ?? 0, durationTypeOverride: rounds.HasValue ? DurationType.Rounds : DurationType.Permanent);

    private static bool IsStone(ICharacter creature) => creature.Conditions.HasCondition(Condition.Petrified);

    /// <summary>Two heroes against a foe. Returns the result, whose turns asked for input and the fight's rounds.</summary>
    private static async Task<(BattleResult Result, List<string> Turns, int Rounds)> FightAsync(PF2eCharacter first, PF2eCharacter second,
        ICharacter foe, Action start, Action<int, CombatSession>? onTurn = null)
    {
        var session = new CombatSession();
        var finished = new TaskCompletionSource<BattleResult>(TaskCreationOptions.RunContinuationsAsynchronously);
        var turns = new List<string>();
        int rounds = 0;
        try
        {
            session.Setup(new() { GridWidth = 14, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true, RngSeed = 7,
                PlayOutDownedRounds = true, Party = { (first, new PF2eVec(2, 2)), (second, new PF2eVec(2, 4)) }, Enemies = { (foe, new PF2eVec(11, 3)) } });
            session.Run(start);
            session.SetPresenter(_ => Task.CompletedTask);
            session.PlayerTurnStarted += hero => { turns.Add(hero.Name); onTurn?.Invoke(turns.Count, session); session.RequestEndPlayerTurn(); };
            session.EncounterFinished += result => { rounds = session.RoundNumber; finished.TrySetResult(result); };
            var loop = session.RunAsync();
            try { return (await finished.Task.WaitAsync(TimeSpan.FromSeconds(30)), turns, rounds); }
            finally { session.Runtime?.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
        }
        finally { session.Teardown(); }
    }

    private static void Kill(ICharacter creature)
        => creature.Health.TakeDamage(new DamageResult { TotalDamage = 10 * creature.Health.MaxHP, DamageType = DamageType.Slashing });

    private static ICharacter Monster(string slug) => CreatureFactory.Create(PF2e.Import.CreatureImporter.Import(Path.Combine(HostData.PacksRoot, "pathfinder-monster-core", $"{slug}.json")), 2);

    [TestCase(false), TestCase(true)]
    public async Task APartyWithNoOneLeftButStatuesLosesTheFight(bool oneIsDead)
    {
        PF2eCharacter first = PresetCharacters.BuildPlayer(1), second = PresetCharacters.BuildRecruit(1);
        var foe = PresetCharacters.BuildTharr(1, teamId: 2);
        var (result, turns, rounds) = await FightAsync(first, second, foe, () => { Petrify(first); if (oneIsDead) Kill(second); else Petrify(second); });
        Assert.That((result, turns.Count, rounds), Is.EqualTo((BattleResult.Team2Wins, 0, 1)));
    }

    [Test]
    public async Task AStatuesTurnPassesAndStoneThatEndsSoonDoesNotLoseTheFight()
    {
        PF2eCharacter first = PresetCharacters.BuildPlayer(1), second = PresetCharacters.BuildRecruit(1);
        var foe = PresetCharacters.BuildTharr(1, teamId: 2);
        var (result, turns, _) = await FightAsync(first, second, foe, () => { Petrify(first); Petrify(second, rounds: 1); }, (_, _) => Kill(foe));
        Assert.That((result, turns.Single()), Is.EqualTo((BattleResult.Team1Wins, second.Name)));
    }

    [TestCase("basilisk", true, false), TestCase("medusa", true, true), TestCase("basilisk", false, true)]
    public async Task AFallenBasilisksBloodRestoresItsVictims(string slug, bool byItsGaze, bool stone)
    {
        PF2eCharacter first = PresetCharacters.BuildPlayer(1), second = PresetCharacters.BuildRecruit(1);
        var foe = Monster(slug);
        var gaze = foe.Features.ActiveFeatures.SelectMany(f => f.GrantedActions).OfType<PF2e.Actions.StoneGazeAction>().Single();
        var (result, _, _) = await FightAsync(first, second, foe, () =>
        {
            foe.GridPosition = new PF2eVec(6, 2);
            foreach (var _ in Enumerable.Range(0, byItsGaze ? 2 : 0))
            {
                PF2e.Utilities.DiceRoller.EnqueueD20(1);
                foe.Actions.RefillActions();
                gaze.UseAsync(foe, new() { Target = first, Targets = { first } }).GetAwaiter().GetResult();
            }
            if (!byItsGaze) Petrify(first);
            Assert.That(IsStone(first), Is.True, "the gaze turned the hero to stone");
            Kill(foe);
        });
        Assert.That((result, IsStone(first)), Is.EqualTo((BattleResult.Team1Wins, stone)));
    }

    private static FreeplaySession Won(params string[] statues)
    {
        var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 6,
            Party = [new() { HeroId = "tharr" }, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
        session.Run.Current = new(99, FreeplayNodeKind.Battle, 1, "forest", "");
        using (session.Exploration.Enter())
            foreach (var hero in session.Heroes.Where(hero => statues.Contains(hero.Id))) { Petrify(hero); hero.Health.SetCurrentHP(9); }
        session.ReleasePartyForCombat();
        session.ResolveCombat(true);
        return session;
    }

    private static PF2eCharacter Hero(FreeplaySession session, string id) => session.Heroes.Single(hero => hero.Id == id);

    [Test]
    public void AStatueStaysOneThroughRestAndSaveAndTheRunGoesOn()
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-stone-{Guid.NewGuid():N}.json");
        try
        {
            using var session = Won("fenwick");
            Assert.That(session.Run.Defeated, Is.False);
            Assert.That(ConditionMarks.For(Hero(session, "fenwick"))[0].IconKey, Is.EqualTo("Petrified"));
            session.Run.Potions = 1;
            Assert.That(session.Drink("fenwick"), Is.False);
            Assert.That(session.TreatWounds("tharr", "fenwick", 15), Is.False);
            Assert.That(session.Rest(false), Is.True);
            new FreeplaySave(path).Write(session.Progress);
            using var resumed = new FreeplaySession(new FreeplaySave(path).Load(), Rules);
            foreach (var run in new[] { session, resumed })
            {
                Assert.That(IsStone(Hero(run, "fenwick")), Is.True);
                Assert.That(Hero(run, "fenwick").Health.CurrentHP, Is.EqualTo(9), "a statue neither heals nor rests");
                Assert.That(PF2e.Utilities.PetrifiedRules.IsPermanent(Hero(run, "fenwick")), Is.True);
                Assert.That(run.Run.Defeated, Is.False);
            }
            Assert.That(resumed.Continue(), Is.True);
        }
        finally { File.Delete(path); }
    }

    [Test]
    public void AMerchantSellsTheSalveWhileAHeroIsStoneAndItSurvivesASave()
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-salve-{Guid.NewGuid():N}.json");
        try
        {
            using var session = Won("fenwick");
            session.Run.Gold = 700;
            Assert.That(session.BuySalve("tharr"), Is.False, "no merchant here");
            session.Run.Current = new(99, FreeplayNodeKind.Merchant, 1, "forest", ""); session.Run.CurrentResolved = true;
            Assert.That((session.OffersSalve("tharr"), session.OffersSalve("fenwick")), Is.EqualTo((true, false)), "a statue buys nothing");
            Assert.That((session.BuySalve("tharr"), session.Run.Gold), Is.EqualTo((true, 375)));
            Assert.That((session.BuySalve("player"), session.BuySalve("player"), session.Run.Gold), Is.EqualTo((true, false, 50)), "325 gold each");
            new FreeplaySave(path).Write(session.Progress);

            using var resumed = new FreeplaySession(new FreeplaySave(path).Load(), Rules);
            Assert.That(resumed.SalvePatients("tharr").Select(hero => hero.Id), Is.EqualTo(new[] { "fenwick" }));
            Assert.That(resumed.UseSalve("tharr", "player"), Is.False, "not petrified");
            Assert.That(resumed.UseSalve("tharr", "fenwick"), Is.True);
            Assert.That((IsStone(Hero(resumed, "fenwick")), Hero(resumed, "fenwick").Health.CurrentHP), Is.EqualTo((false, 9)));
            Assert.That((resumed.OffersSalve("tharr"), resumed.SalvePatients("tharr").Count, resumed.SalvePatients("player").Count), Is.EqualTo((false, 0, 0)));
            new FreeplaySave(path).Write(resumed.Progress);
            using var later = new FreeplaySession(new FreeplaySave(path).Load(), Rules);
            Assert.That((IsStone(Hero(later, "fenwick")), PF2e.Utilities.AntiparalysisSalve.Carried(Hero(later, "tharr")),
                PF2e.Utilities.AntiparalysisSalve.Carried(Hero(later, "player"))), Is.EqualTo((false, 0, 1)));
        }
        finally { File.Delete(path); }
    }

    [Test]
    public async Task TheNextFightStartsAndEndsWithTheStatueOnTheBoard()
    {
        using var run = Won("fenwick");
        run.ReleasePartyForCombat();
        var foe = PresetCharacters.BuildTharr(1, teamId: 2);
        PF2eCharacter statue = Hero(run, "fenwick"), hero = Hero(run, "player");
        var (result, turns, _) = await FightAsync(statue, hero, foe, () => { }, (turn, _) => { if (turn == 2) Kill(foe); });
        Assert.That((result, turns.Distinct().Single(), IsStone(statue)), Is.EqualTo((BattleResult.Team1Wins, hero.Name, true)));
    }

    [Test]
    public void ARunWithOnlyStatuesLeftIsLost()
    {
        using var session = Won("tharr", "player", "fenwick");
        Assert.That(session.Run.Defeated, Is.True);
    }
}
