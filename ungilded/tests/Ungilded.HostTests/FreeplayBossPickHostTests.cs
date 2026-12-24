using System.Reflection;
using System.Runtime.CompilerServices;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>A boss fight picks one monster of its theme, a level above its threat.</summary>
[TestFixture, NonParallelizable]
public class FreeplayBossPickHostTests
{
    private const string Stonecaster = "Dwarf Stonecaster";
    private const int Threat = 3;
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
    public void ABossFightHasOneMonster(string boss)
    {
        for (int seed = 0; seed < Seeds; seed++)
            Assert.That(Foes(Run(seed, Threat, FreeplayNodeKind.Boss, boss)), Has.Length.EqualTo(1), $"seed {seed}");
    }

    [Test]
    public void EveryLevelFourHumanoidCanBeALevelThreeBoss()
        => Assert.That(Picks(Threat, FreeplayNodeKind.Boss, "iron"), Has.Count.GreaterThan(5).And.Some.Contains(Stonecaster));

    [Test]
    public void ASwarmCanBeAWildBoss()
        => Assert.That(Picks(2, FreeplayNodeKind.Boss, "wild"), Has.Some.Contains("Centipede Swarm"));

    [Test]
    public void TheStonecasterStillComesUpInNormalFights()
        => Assert.That(Picks(6, FreeplayNodeKind.Battle, "iron"), Has.Some.Contains(Stonecaster));

    [Test]
    public void ASavedRunStandingAtALevelThreeBossLoadsAndBuildsItsFight()
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-boss-{Guid.NewGuid():N}.json");
        try
        {
            new FreeplaySave(path).Write(new FreeplayProgress { Run = Run(5, Threat, FreeplayNodeKind.Boss, "iron") });
            var loaded = new FreeplaySave(path).Load().Run!;
            Assert.That(loaded.Current!.Kind, Is.EqualTo(FreeplayNodeKind.Boss));
            Assert.That(Foes(loaded), Is.EqualTo(Foes(Run(5, Threat, FreeplayNodeKind.Boss, "iron"))).And.Length.EqualTo(1));
        }
        finally { File.Delete(path); }
    }
}
