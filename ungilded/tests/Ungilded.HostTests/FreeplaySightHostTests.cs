using System.Reflection;
using System.Runtime.CompilerServices;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting.Illusions;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>Freeplay heroes see as their printed ancestry or heritage does, and take nothing else from it.</summary>
[TestFixture, NonParallelizable]
public class FreeplaySightHostTests
{
    private static readonly FreeplayRules Rules = new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static PF2eCharacter Hero(string id, int level = 1)
    {
        var hero = FreeplayRoster.Find(id);
        return PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = id, Weapon = hero.Weapon, Armor = hero.Armor }, level);
    }

    [TestCase("arkus", VisionType.Darkvision)] [TestCase("grub", VisionType.Darkvision)] [TestCase("flick", VisionType.Darkvision)]
    [TestCase("oskar", VisionType.Darkvision)] [TestCase("hilde", VisionType.Darkvision)] [TestCase("tharr", VisionType.Darkvision)]
    [TestCase("spore", VisionType.Darkvision)] [TestCase("josen", VisionType.LowLight)] [TestCase("elara", VisionType.LowLight)]
    [TestCase("thistle", VisionType.LowLight)] [TestCase("vasska", VisionType.LowLight)] [TestCase("player", VisionType.Normal)]
    [TestCase("fenwick", VisionType.Normal)] [TestCase("aldric", VisionType.Normal)] [TestCase("sera", VisionType.Normal)]
    [TestCase("wynn", VisionType.Normal)] [TestCase("raven", VisionType.Normal)] [TestCase("hazel", VisionType.Normal)]
    public void AHeroHasTheirAncestrysSightAndNothingElseOfIt(string id, VisionType sight)
    {
        var hero = Hero(id, 5);
        Assert.Multiple(() =>
        {
            Assert.That(LightingRules.GetVision(hero), Is.EqualTo(sight));
            Assert.That(hero.Stats.Ancestry, Is.Null);
            Assert.That(hero.Stats.Heritage, Is.Null);
        });
    }

    [Test]
    public void GoblinHalflingGnomeAndLeshyHeroesAreSmallAndCanRideADog()
    {
        var small = FreeplayRoster.All.Where(h => Hero(h.Id).Stats.Size == CreatureSize.Small).Select(h => h.Id);
        Assert.That(small, Is.EquivalentTo(new[] { "grub", "flick", "hazel", "fenwick", "thistle", "spore" }));
        var loader = new PackLoader(HostData.PacksRoot);
        loader.LoadAll();
        var data = (DataManager)RuntimeHelpers.GetUninitializedObject(typeof(DataManager));
        GC.SuppressFinalize(data);
        typeof(DataManager).GetField("_loader", BindingFlags.Instance | BindingFlags.NonPublic)!.SetValue(data, loader);
        Assert.That(FreeplayMounts.For(data, Hero("grub")).Select(m => m.Offer.Kind), Does.Contain("riding-dog").And.Contains("war-pony"));
        Assert.That(FreeplayMounts.For(data, Hero("arkus")).Select(m => m.Offer.Kind), Does.Not.Contain("riding-dog"));
    }

    [Test]
    public void EveryRosterHeroHasAnAncestry()
        => Assert.That(FreeplayRoster.All.Where(h => FreeplaySight.Ancestry(h.Id) == null).Select(h => h.Id), Is.Empty);

    [TestCase("flick", LightLevel.Darkness, 0, DetectionState.Observed)] [TestCase("thistle", LightLevel.Darkness, 11, DetectionState.Hidden)]
    [TestCase("thistle", LightLevel.DimLight, 0, DetectionState.Observed)] [TestCase("raven", LightLevel.DimLight, 5, DetectionState.Observed)]
    [TestCase("raven", LightLevel.Darkness, 11, DetectionState.Hidden)]
    public void TheForecastAndTheHiddenMarkFollowTheSight(string id, LightLevel light, int flat, DetectionState seen)
    {
        var grid = BattleGrid.CreateFlat(12, 6);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var hero = Hero(id);
        var rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 2);
        grid.PlaceCreature(hero, new PF2eVec(1, 1));
        grid.PlaceCreature(rat, new PF2eVec(2, 1));
        foreach (var c in new ICharacter[] { hero, rat }) scope.Registry.Register(c);
        CombatLightSources.Install(scope.Runtime, light, [], []);
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get);
        Assert.Multiple(() =>
        {
            Assert.That(executor.GetAttackPreview(hero, rat)!.FlatCheckDC, Is.EqualTo(flat));
            Assert.That(InvisibilityRules.TeamView(hero.TeamId, rat, new[] { hero }), Is.EqualTo(seen));
        });
    }

    /// <summary>A save holds builds, not sight, so a run saved before this loads and gains it.</summary>
    [Test]
    public void ASavedRunLoadsWithTheSight()
    {
        var progress = new FreeplayProgress { StartingLevel = 2 };
        progress.Party.Clear(); progress.Party.AddRange(["player", "elara", "tharr", "flick"]);
        new FreeplaySession(progress, Rules).Start(5);
        string json = System.Text.Json.JsonSerializer.Serialize(progress);
        Assert.That(json, Does.Not.Contain("Vision"));
        var session = new FreeplaySession(System.Text.Json.JsonSerializer.Deserialize<FreeplayProgress>(json)!, Rules);
        session.Rebuild();
        Assert.That(session.Heroes.Select(LightingRules.GetVision),
            Is.EqualTo(new[] { VisionType.Normal, VisionType.LowLight, VisionType.Darkvision, VisionType.Darkvision }));
    }

    /// <summary>Without this a goblin's torch stays out and leaves a human beside them in the dark.</summary>
    [Test]
    public void AHeroWithDarkvisionStillLightsTheTorchTheyHold()
    {
        var loader = new PackLoader(HostData.PacksRoot);
        loader.LoadAll();
        var data = (DataManager)RuntimeHelpers.GetUninitializedObject(typeof(DataManager));
        GC.SuppressFinalize(data);
        typeof(DataManager).GetField("_loader", BindingFlags.Instance | BindingFlags.NonPublic)!.SetValue(data, loader);
        var run = new FreeplayRun { Seed = 1, StartingLevel = 2, Level = 2, Current = new FreeplayNode(0, FreeplayNodeKind.Battle, 3, "sewer", "wild") };
        var flick = Hero("flick");
        Assert.That(CarriedLights.HeldLights(flick).Single().Light.Lit, Is.False);
        var setup = FreeplayEncounters.Build(data, run, new[] { flick, Hero("player") });
        Assert.That(setup.LightsCanGoOut, Is.True, "Freeplay fights let monsters put lights out");
        Assert.That(CarriedLights.HeldLights(flick).Single().Light.Lit, Is.True);
    }

    [Test]
    public void TheProloguesHeroesKeepTheirSight()
    {
        Assert.That(LightingRules.GetVision(PrologueCast.BuildPlayer()), Is.EqualTo(VisionType.Normal));
        Assert.That(LightingRules.GetVision(PrologueCast.BuildFriend()), Is.EqualTo(VisionType.Normal));
    }
}
