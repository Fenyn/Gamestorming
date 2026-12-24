using System.Reflection;
using System.Runtime.CompilerServices;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>The nine swarms come up in Freeplay without a Strike; no other monster without one does.</summary>
[TestFixture, NonParallelizable]
public class FreeplaySwarmHostTests
{
    private const string Swarm = "Rat Swarm";
    /// <summary>A normal fight picks monsters two levels under its threat, and the swarm is level 1.</summary>
    private const int Threat = 3;

    private static DataManager _data = null!;

    [OneTimeSetUp]
    public void LoadPacks()
    {
        HostData.EnsureLoaded();
        var loader = new PackLoader(HostData.PacksRoot);
        loader.LoadAll();
        _data = (DataManager)RuntimeHelpers.GetUninitializedObject(typeof(DataManager));
        GC.SuppressFinalize(_data);
        typeof(DataManager).GetField("_loader", BindingFlags.Instance | BindingFlags.NonPublic)!.SetValue(_data, loader);
    }

    private static FreeplayRun Run(int seed, int threat, FreeplayNodeKind kind = FreeplayNodeKind.Battle) => new()
    {
        Seed = seed, StartingLevel = threat, Level = threat, Current = new FreeplayNode(0, kind, 3, "sewer", "wild"),
    };

    private static List<PF2eCharacter> Foes(FreeplayRun run)
        => FreeplayEncounters.Build(_data, run, Array.Empty<PF2eCharacter>()).Enemies.Select(e => (PF2eCharacter)e.Item1).ToList();

    private static int SeedWithASwarm(int threat = Threat)
        => Enumerable.Range(0, 300).First(seed => Foes(Run(seed, threat)).Any(f => f.Name.Contains(Swarm)));

    [Test]
    public void TheSwarmsAreTheOnlyMonstersWithoutAStrike()
    {
        Assert.That(_data.Creatures.Count(e => e.StatBlock.Strikes is not { Length: > 0 }), Is.GreaterThan(1), "there are others to keep out");
        Assert.That(FreeplayEncounters.EligibleCreatures(_data).Where(e => e.StatBlock.Strikes is not { Length: > 0 }).Select(e => e.CreatureName),
            Is.EqualTo(new[] { "Army Ant Swarm", "Centipede Swarm", Swarm, "Scorpion Swarm", "Spider Swarm", "Tooth Fairy Swarm", "Vampire Bat Swarm",
                "Vescavor Swarm", "Wasp Swarm" }));
    }

    /// <summary>One let in without an attack that works would stand still for the whole fight.</summary>
    [Test]
    public void EverySwarmHasAnAreaToUse()
    {
        foreach (var definition in FreeplayEncounters.EligibleCreatures(_data).Where(e => e.StatBlock.Strikes is not { Length: > 0 }))
            Assert.That(CreatureFactory.Create(definition, 2).Features!.ActiveFeatures.SelectMany(f => f.GrantedActions)
                .Any(a => a is PF2e.Actions.MonsterAreaAction), Is.True, definition.CreatureName);
    }

    [Test]
    public void ItsCardNamesTheAreaWeakness()
    {
        var ants = _data.Creatures.First(e => e.CreatureName == "Army Ant Swarm");
        Assert.That(ants.Weaknesses.Select(w => w.Subject), Does.Contain("area damage").And.Contain("splash damage"));
    }

    [Test]
    public void AFightWithOneBuildsAndGivesItItsBites()
    {
        var swarm = Foes(Run(SeedWithASwarm(), Threat)).First(f => f.Name.Contains(Swarm));
        Assert.That(swarm.CreatureStats!.StrikeCount, Is.Zero);
        Assert.That(swarm.Features!.ActiveFeatures.SelectMany(f => f.GrantedActions).Any(a => a.ActionId == "swarming-bites"), Is.True);
        Assert.That(MovementShares(swarm), Is.True);
    }

    private static bool MovementShares(ICharacter creature) => PF2e.Grid.MovementRules.SharesSpaces(creature);

    [TestCase(FreeplayNodeKind.Battle, Threat, true)]
    [TestCase(FreeplayNodeKind.Battle, 2, false)]
    [TestCase(FreeplayNodeKind.Battle, 4, false)]
    [TestCase(FreeplayNodeKind.Boss, 1, false)]
    [TestCase(FreeplayNodeKind.Boss, Threat, false)]
    public void ItComesUpOnlyWhereItsLevelFits(FreeplayNodeKind kind, int threat, bool comes)
        => Assert.That(Enumerable.Range(0, 150).SelectMany(seed => Foes(Run(seed, threat, kind))).Any(f => f.Name.Contains(Swarm)), Is.EqualTo(comes));

    [Test]
    public void ASavedRunStandingAtASwarmFightLoadsAndBuildsIt()
    {
        int seed = SeedWithASwarm();
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-swarm-{Guid.NewGuid():N}.json");
        try
        {
            new FreeplaySave(path).Write(new FreeplayProgress { Run = Run(seed, Threat) });
            var loaded = new FreeplaySave(path).Load().Run!;
            Assert.That(Foes(loaded).Select(f => f.Name), Is.EqualTo(Foes(Run(seed, Threat)).Select(f => f.Name)));
        }
        finally { File.Delete(path); }
    }
}
