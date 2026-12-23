using System.Reflection;
using System.Runtime.CompilerServices;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>The Dwarf Stonecaster is kept out of boss fights at threat 3 and nowhere else.</summary>
[TestFixture, NonParallelizable]
public class FreeplayBossPickHostTests
{
    private const string Stonecaster = "Dwarf Stonecaster";
    private const int BarredThreat = 3;
    private const int Seeds = 150;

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

    private static FreeplayRun Run(int seed, int threat, FreeplayNodeKind kind, string boss) => new()
    {
        Seed = seed, StartingLevel = threat, Level = threat, Current = new FreeplayNode(0, kind, 3, "forest", boss),
    };

    private static string[] Foes(FreeplayRun run)
        => FreeplayEncounters.Build(_data, run, Array.Empty<PF2eCharacter>()).Enemies.Select(e => e.Item1.Name).ToArray();

    private static HashSet<string> Picks(int threat, FreeplayNodeKind kind, string boss)
        => Enumerable.Range(0, Seeds).SelectMany(seed => Foes(Run(seed, threat, kind, boss))).ToHashSet();

    [TestCase("iron")]
    [TestCase("wild")]
    public void EveryLevelThreeBossFightHasAMonsterThatIsNotTheStonecaster(string boss)
    {
        for (int seed = 0; seed < Seeds; seed++)
        {
            var foes = Foes(Run(seed, BarredThreat, FreeplayNodeKind.Boss, boss));
            Assert.That(foes, Has.Length.EqualTo(1), $"seed {seed}");
            Assert.That(foes[0], Does.Not.Contain(Stonecaster), $"seed {seed}");
        }
    }

    [Test]
    public void LevelThreeBossesStillComeFromTheOtherLevelFourHumanoids()
        => Assert.That(Picks(BarredThreat, FreeplayNodeKind.Boss, "iron"), Has.Count.GreaterThan(5));

    [Test]
    public void TheStonecasterStillComesUpInNormalFights()
        => Assert.That(Picks(6, FreeplayNodeKind.Battle, "iron"), Has.Some.Contains(Stonecaster));

    [Test]
    public void ASavedRunStandingAtALevelThreeBossLoadsAndBuildsItsFight()
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-boss-{Guid.NewGuid():N}.json");
        try
        {
            new FreeplaySave(path).Write(new FreeplayProgress { Run = Run(5, BarredThreat, FreeplayNodeKind.Boss, "iron") });
            var loaded = new FreeplaySave(path).Load().Run!;
            Assert.That(loaded.Current!.Kind, Is.EqualTo(FreeplayNodeKind.Boss));
            Assert.That(Foes(loaded), Is.EqualTo(Foes(Run(5, BarredThreat, FreeplayNodeKind.Boss, "iron"))).And.Length.EqualTo(1));
        }
        finally { File.Delete(path); }
    }
}
