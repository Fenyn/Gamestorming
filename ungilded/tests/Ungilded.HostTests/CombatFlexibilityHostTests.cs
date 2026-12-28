using System.Text.Json;
using Ungilded.Freeplay;
using Ungilded.Freeplay.Setup;
using Ungilded.Presets;

namespace Ungilded.HostTests;

/// <summary>The fighter's daily feat at level 9.</summary>
[TestFixture, NonParallelizable]
public class CombatFlexibilityHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static FreeplayBuild Build(string? daily, params (int Level, string Id)[] picks) => new()
        { HeroId = "player", DailyFeat = daily, Picks = picks.Select(p => new FreeplayPick(p.Level, FreeplayOptions.Class, p.Id)).ToList() };

    [TestCase(8, false)] [TestCase(9, true)]
    public void TheDailyFeatNeedsLevelNine(int level, bool has)
        => Assert.That(RosterFeats.Has(PresetCharacters.BuildFreeplay(Build("swipe-fighter"), level), "swipe"), Is.EqualTo(has));

    [Test]
    public void AnOldSaveGetsADefaultAndAChoiceReplacesIt()
    {
        var old = JsonSerializer.Deserialize<FreeplayBuild>("{\"HeroId\":\"player\"}")!;
        string fallback = FreeplayFlexibility.Today(old, 9)!.Id;
        Assert.That(FreeplayUnlocks.Starters, Has.Member(fallback));
        Assert.That(RosterFeats.Has(PresetCharacters.BuildFreeplay(old, 9), fallback));
        var chosen = PresetCharacters.BuildFreeplay(Build("swipe-fighter"), 9);
        Assert.That((RosterFeats.Has(chosen, "swipe"), RosterFeats.Has(chosen, fallback)), Is.EqualTo((true, false)));
    }

    [Test]
    public void TheListLeavesOutTakenFeatsAndMissingPrerequisites()
    {
        string[] Ids(FreeplayBuild build, int level) => FreeplayFlexibility.Options(build, level, null).Select(o => o.Id).ToArray();
        var plain = Ids(Build(null), 10);
        Assert.That(plain, Has.Member("swipe-fighter").And.No.Member("furious-focus-fighter").And.No.Member("triple-shot-fighter"));
        Assert.That(FreeplayFlexibility.Options(Build(null), 10, null).Max(o => o.Level), Is.LessThanOrEqualTo(8));
        Assert.That(Ids(Build(null, (10, "swipe-fighter")), 10), Has.No.Member("swipe-fighter"), "taken at level 10");
        Assert.That(Ids(Build(null, (1, "vicious-swing-fighter")), 9), Has.Member("furious-focus-fighter"));
        // Today's feat stays on the list and opens no other feat.
        Assert.That(Ids(Build("vicious-swing-fighter"), 9), Has.Member("vicious-swing-fighter").And.No.Member("furious-focus-fighter"));
    }

    [Test]
    public void TodaysFeatOpensNoPermanentFeat()
    {
        var build = Build("vicious-swing-fighter");
        var offered = FreeplayOptions.Eligible(build, new(10, FreeplayOptions.Class), PresetCharacters.BuildFreeplay(build, 10));
        Assert.That(offered.Select(o => o.Id), Has.No.Member("furious-focus-fighter"));
    }

    [Test]
    public void AConfirmedBuildKeepsTheDailyFeatOpen()
    {
        var build = Build("swipe-fighter", (1, "vicious-swing-fighter"));
        var commitment = FreeplayLock.Take(null, build, PresetCharacters.BuildFreeplay(build, 9), 9);
        var next = build.Copy(); next.DailyFeat = "brutish-shove-fighter";
        Assert.That(FreeplayLock.Allows(commitment, next));
        next.Picks.Clear();
        Assert.That(FreeplayLock.Allows(commitment, next), Is.False);
    }
}
