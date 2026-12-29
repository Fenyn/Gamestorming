using System.Text.Json;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.HostTests;

/// <summary>Confirmed choices stay, a new hero has a default path, and an older save loads.</summary>
[TestFixture]
public sealed class FreeplaySetupHostTests
{
    private const int TopLevel = 5;
    private static readonly FreeplayRules Rules = new(160, 1200, 10, 4, 8, 35, 8, 4);

    private string _folder = "";

    [SetUp]
    public void SetUp()
    {
        HostData.EnsureLoaded();
        _folder = Directory.CreateTempSubdirectory("freeplay-setup").FullName;
    }

    [TearDown]
    public void TearDown() => Directory.Delete(_folder, recursive: true);

    private static FreeplaySession Prepared(string heroId, int level)
    {
        var progress = new FreeplayProgress { StartingLevel = level };
        progress.Heroes.Add(heroId);
        progress.SetPartyMember(0, heroId);
        var session = new FreeplaySession(progress, Rules);
        session.Suggest(heroId);
        return session;
    }

    [TestCaseSource(nameof(HeroIds))]
    public void ANewHeroFillsEveryFeatSlotForFree(string heroId)
    {
        var progress = Prepared(heroId, TopLevel).Progress;
        var build = progress.BuildFor(heroId);
        Assert.That(FreeplayUnlocks.Used(build), Is.SubsetOf(FreeplayUnlocks.Starters));
        foreach (var slot in FreeplayOptions.Slots(heroId, TopLevel, build.Instinct))
        {
            if (build.Picks.Any(pick => pick.Level == slot.Level && pick.Slot == slot.Kind)) continue;
            var hero = PresetCharacters.BuildFreeplay(FreeplayBuildEdit.Before(build, slot, TopLevel), slot.Level);
            Assert.That(FreeplayOptions.Eligible(build, slot, hero), Is.Empty, $"{slot.Key} has a feat the hero could take, but none is free");
        }
    }

    private static IEnumerable<string> HeroIds() => FreeplayRoster.All.Select(hero => hero.Id);

    [Test]
    public void AConfirmedLevelRefusesOtherChoicesButNotGear()
    {
        var progress = Prepared("arkus", 2).Progress;
        progress.Unlocked.UnionWith(FreeplayUnlocks.Known);
        Assert.That(progress.Commit("arkus", 1, 2), Is.True);

        var specialty = progress.PreviewBuild("arkus"); specialty.Instinct = "giant";
        var feat = progress.PreviewBuild("arkus"); feat.Picks[feat.Picks.FindIndex(p => p.Level == 1)] = new(1, FreeplayOptions.Class, "adrenaline-rush");
        var removed = progress.PreviewBuild("arkus"); removed.Picks.RemoveAll(p => p.Level == 1);
        var gear = progress.PreviewBuild("arkus"); gear.Armor = "";
        var later = progress.PreviewBuild("arkus"); later.Picks.RemoveAll(p => p.Level == 2);
        Assert.Multiple(() =>
        {
            Assert.That(progress.SetBuild(specialty), Is.False, "specialty");
            Assert.That(progress.SetBuild(feat), Is.False, "feat");
            Assert.That(progress.SetBuild(removed), Is.False, "removed feat");
            Assert.That(progress.SetBuild(gear), Is.True, "gear");
            Assert.That(progress.SetBuild(later), Is.True, "a level that is not confirmed");
            Assert.That(progress.Respec("arkus"), Is.False, "respec is off");
        });
    }

    [Test]
    public void ASlotLeftEmptyInAConfirmedLevelCanBeFilledLaterAndIsThenLocked()
    {
        var progress = Prepared("arkus", 2).Progress;
        var empty = progress.PreviewBuild("arkus");
        var late = empty.Picks.Single(p => p.Level == 2 && p.Slot == FreeplayOptions.Skill);
        empty.Picks.Remove(late);
        Assert.That(progress.SetBuild(empty), Is.True);
        Assert.That(progress.Commit("arkus", 2, 2), Is.True);

        var filled = progress.PreviewBuild("arkus"); filled.Picks.Add(late);
        Assert.That(progress.SetBuild(filled), Is.True);
        Assert.That(progress.Commit("arkus", 2, 2), Is.True);
        Assert.That(progress.SetBuild(empty), Is.False);
    }

    [TestCase("arkus", "hero_arkus_mine")]
    [TestCase("josen", "hero_josen_infirmary")]
    [TestCase("spore", "hero_spore_forest")]
    public void AHeroJoinsWhenTheirStoryHappens(string heroId, string storyId)
    {
        var progress = new FreeplayProgress();
        progress.Heroes.Remove(heroId);
        Assert.That(progress.UnlockStory(storyId), Is.True);
        Assert.That(progress.Heroes, Does.Contain(heroId));
    }

    [Test]
    public void ADepartureConfirmsTheParty()
    {
        var session = Prepared("arkus", 2);
        session.Start(1);
        session.Progress.Run = null;
        var build = session.Progress.PreviewBuild("arkus"); build.Instinct = "giant";
        session.Progress.Unlocked.UnionWith(FreeplayUnlocks.Known);
        Assert.That(session.Progress.SetBuild(build), Is.False);
        Assert.That(session.Progress.Commitments["arkus"].Level, Is.EqualTo(2));
    }

    [Test]
    public void ALockedOptionOpensWithItsEvent()
    {
        var progress = Prepared("arkus", 1).Progress;
        var giant = progress.PreviewBuild("arkus"); giant.Instinct = "giant";
        progress.Home = new() { Buildings = new HashSet<string> { "infirmary" } };
        Assert.That(progress.SetBuild(giant), Is.False, "no event opens another instinct yet");
        foreach (var (first, option) in new[] { (HomeRoster.BuildingFirst("infirmary", 1), "medic-dedication"),
            (TripPlace.BossFirst("graveyard_crypt"), "marshal-dedication") })
        {
            Assert.That(FreeplayUnlocks.IsOpen(option, "arkus", progress), Is.False);
            progress.Home.Firsts.Add(first);
            Assert.That(FreeplayUnlocks.IsOpen(option, "arkus", progress), Is.True);
        }
        progress.Home = null;
        Assert.That(progress.SetBuild(giant), Is.True);

        var story = FreeplayUnlocks.Stories.First(s => s.Options.Count > 0);
        Assert.That(FreeplayUnlocks.IsOpen(story.Options[0], "arkus", progress), Is.False);
        Assert.That(progress.UnlockStory(story.Id), Is.True);
        Assert.That(story.Options, Is.SubsetOf(progress.Unlocked));
    }

    [Test]
    public void AnOlderSaveKeepsItsBuildsUnconfirmedAndIsCopiedBeforeTheFirstWrite()
    {
        string path = Path.Combine(_folder, "freeplay.json");
        var older = new { Version = 1, Points = 7, StartingLevel = 3, Unlocked = Array.Empty<string>(),
            Heroes = new[] { "player", "arkus" }, Party = new[] { "player", "arkus" },
            Builds = new Dictionary<string, object> { ["arkus"] = new { HeroId = "arkus", Weapon = "greataxe", Instinct = "giant" } } };
        string text = JsonSerializer.Serialize(older);
        File.WriteAllText(path, text);

        var save = new FreeplaySave(path);
        var progress = save.Load();
        Assert.That((progress.BuildFor("arkus").Instinct, progress.Commitments.Count), Is.EqualTo(("giant", 0)));
        Assert.That(progress.SetBuild(progress.PreviewBuild("arkus")), Is.True, "the save's own specialty is open");

        save.Write(progress);
        save.Write(progress);
        Assert.That(File.ReadAllText(save.BackupPath), Is.EqualTo(text));
        Assert.That(new FreeplaySave(path).Load().BuildFor("arkus").Instinct, Is.EqualTo("giant"));
    }
}
