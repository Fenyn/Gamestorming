using System.Text.Json;
using PF2e.Core;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.HostTests;

[TestFixture, NonParallelizable]
public class FreeplayReadinessParityHostTests
{
    private static FreeplayRules Rules => new(160, 1200, 10, 4, 8, 35, 8, 4);
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    [TestCase(1, "none")] [TestCase(5, "none")] [TestCase(10, "none")]
    [TestCase(1, "default")] [TestCase(5, "default")] [TestCase(10, "default")]
    [TestCase(1, "all")] [TestCase(5, "all")] [TestCase(10, "all")]
    public void RosterReadinessAndAutomaticPicksMatchOriginalConstruction(int level, string unlocks)
    {
        int actionable = 0, chosen = 0;
        foreach (var roster in FreeplayRoster.All)
        {
            var build = new FreeplayBuild { HeroId = roster.Id, Weapon = roster.Weapon };
            var unlocked = Unlocks(unlocks);
            actionable += AssertReadiness(build, level, unlocked);
            var expected = build.Copy();
            LegacyPrepare(expected, level, unlocked);
            chosen += expected.Picks.Count;
            AssertPreparation(build, expected, level, unlocked);
            // Leave gaps around valid earlier, later and same-level picks. Reverse persisted order too.
            var sparse = expected.Copy();
            sparse.Picks = sparse.Picks.Where((_, index) => index % 3 != 0).Reverse().ToList();
            AssertReadiness(sparse, level, unlocked);
            var prepared = sparse.Copy();
            LegacyPrepare(prepared, level, unlocked);
            AssertPreparation(sparse, prepared, level, unlocked);
        }
        Assert.That(actionable, unlocks == "none" ? Is.Zero : Is.GreaterThan(0), "matrix must exercise unlocked choices");
        Assert.That(chosen, unlocks == "none" ? Is.Zero : Is.GreaterThan(0), "matrix must select options when unlocked");
    }

    [TestCase("fury")] [TestCase("giant")]
    public void BarbarianBonusSlotAndAlreadyChosenOptionsMatchOriginal(string instinct)
    {
        var build = new FreeplayBuild { HeroId = "arkus", Instinct = instinct };
        var unlocked = Unlocks("all");
        var expected = build.Copy(); LegacyPrepare(expected, 5, unlocked);
        Assert.That(FreeplayOptions.Slots(build.HeroId, 5, instinct).Any(slot => slot.Kind == FreeplayOptions.Fury),
            Is.EqualTo(instinct == "fury"));
        AssertPreparation(build, expected, 5, unlocked);
        AssertReadiness(expected, 5, unlocked);
        expected.Picks.RemoveAll(pick => pick.Slot == FreeplayOptions.Fury);
        AssertReadiness(expected, 5, unlocked);
    }

    [Test]
    public void LaterFuryPickCannotHideEarlierClassSlotAtTheSameLevel()
    {
        var build = new FreeplayBuild { HeroId = "arkus", Instinct = "fury",
            Picks = new() { new(1, FreeplayOptions.Fury, "raging-intimidation") } };
        var unlocked = new HashSet<string> { "raging-intimidation" };
        Assert.That(LegacyReadiness(build, 1, unlocked), Does.Contain(new FreeplaySlot(1, FreeplayOptions.Class)));
        AssertReadiness(build, 1, unlocked);
    }

    [Test]
    public void StarterFighterHasAnActionableClassChoiceAndReceivesAFeat()
    {
        var build = new FreeplayBuild { HeroId = "player" };
        var unlocked = Unlocks("default");
        Assert.That(LegacyReadiness(build, 1, unlocked), Does.Contain(new FreeplaySlot(1, FreeplayOptions.Class)));
        var expected = build.Copy(); LegacyPrepare(expected, 1, unlocked);
        Assert.That(expected.Picks, Is.Not.Empty);
        AssertReadiness(build, 1, unlocked);
        AssertPreparation(build, expected, 1, unlocked);
    }

    [TestCase("warpriest")] [TestCase("cloistered-cleric")]
    public void DoctrineGrantedOptionsAreNotAddedAsChoices(string doctrine)
    {
        var build = new FreeplayBuild { HeroId = "tharr", Doctrine = doctrine, Deity = "thessora", DoctrineDomain = "magic" };
        var unlocked = Unlocks("all");
        var expected = build.Copy(); LegacyPrepare(expected, 5, unlocked);
        AssertReadiness(build, 5, unlocked);
        AssertPreparation(build, expected, 5, unlocked);
        var hero = PresetCharacters.BuildFreeplay(build, 5);
        var granted = FreeplayOptions.All.Where(option => FreeplayDoctrines.Granted(hero, option)).Select(option => option.Id).ToArray();
        Assert.That(granted, Is.Not.Empty, "fixture must exercise a doctrine grant");
        Assert.That(expected.Picks.Select(pick => pick.Option).Intersect(granted), Is.Empty);
    }

    [Test]
    public void WizardSchoolGrantedOptionsRemainExcluded()
    {
        var build = new FreeplayBuild { HeroId = "fenwick", Wizard = new() { Thesis = "improved-familiar-attunement" } };
        var unlocked = Unlocks("all");
        var hero = PresetCharacters.BuildFreeplay(build, 5);
        var granted = FreeplayOptions.All.Where(option => FreeplayWizardChassis.Granted(hero, option)).Select(option => option.Id).ToArray();
        Assert.That(granted, Is.Not.Empty, "fixture must exercise a wizard chassis grant");
        var expected = build.Copy(); LegacyPrepare(expected, 5, unlocked);
        AssertReadiness(build, 5, unlocked);
        AssertPreparation(build, expected, 5, unlocked);
        Assert.That(expected.Picks.Select(pick => pick.Option).Intersect(granted), Is.Empty);
    }

    private static HashSet<string> Unlocks(string mode) => mode switch
    {
        "none" => new(),
        "all" => FreeplayOptions.All.Select(option => option.Id).ToHashSet(),
        _ => new FreeplayProgress().Unlocked,
    };

    private static int AssertReadiness(FreeplayBuild build, int level, HashSet<string> unlocked)
    {
        string before = JsonSerializer.Serialize(build);
        var expected = LegacyReadiness(build, level, unlocked);
        Assert.That(FreeplayReadiness.ActionableSlots(build, level, unlocked), Is.EqualTo(expected),
            $"{build.HeroId} level {level}: actionable slot order");
        Assert.That(FreeplayReadiness.UnassignedChoices(build, level, unlocked), Is.EqualTo(expected.Count));
        Assert.That(JsonSerializer.Serialize(build), Is.EqualTo(before), "readiness must not mutate the saved build");
        return expected.Count;
    }

    private static void AssertPreparation(FreeplayBuild initial, FreeplayBuild expected, int level, HashSet<string> unlocked)
    {
        var progress = new FreeplayProgress { StartingLevel = level, Heroes = new() { initial.HeroId },
            Unlocked = new(unlocked), Builds = new() { [initial.HeroId] = initial.Copy() } };
        var session = new FreeplaySession(progress, Rules);
        session.PrepareBuild(initial.HeroId, unlocked);
        var actual = progress.BuildFor(initial.HeroId);
        Assert.That(actual.Picks, Is.EqualTo(expected.Picks), $"{initial.HeroId} level {level}: chosen option IDs and order");
        Assert.That(actual.SplinterRetrained, Is.EqualTo(expected.SplinterRetrained));
        string prepared = JsonSerializer.Serialize(actual);
        session.PrepareBuild(initial.HeroId, unlocked);
        Assert.That(JsonSerializer.Serialize(actual), Is.EqualTo(prepared), "preparation must be idempotent");
    }

    // Frozen pre-optimization path. Always constructs a character before inspecting eligibility.
    private static List<FreeplaySlot> LegacyReadiness(FreeplayBuild build, int level, HashSet<string> unlocked)
    {
        var slots = FreeplayOptions.Slots(build.HeroId, level, build.Instinct).ToArray();
        var missing = new List<FreeplaySlot>();
        for (int index = 0; index < slots.Length; index++)
        {
            var slot = slots[index];
            if (build.Picks.Any(pick => pick.Level == slot.Level && pick.Slot == slot.Kind)) continue;
            var earlier = slots.Take(index).ToHashSet();
            var candidate = build.Copy();
            candidate.Picks = candidate.Picks.Where(pick => earlier.Contains(new(pick.Level, pick.Slot))).ToList();
            var character = PresetCharacters.BuildFreeplay(candidate, slot.Level);
            if (LegacyEligible(candidate, slot, character, unlocked).Count > 0) missing.Add(slot);
        }
        return missing;
    }

    private static void LegacyPrepare(FreeplayBuild build, int level, HashSet<string> unlocked)
    {
        foreach (var slot in FreeplayOptions.Slots(build.HeroId, level, build.Instinct))
        {
            if (build.Picks.Any(pick => pick.Level == slot.Level && pick.Slot == slot.Kind)) continue;
            var hero = PresetCharacters.BuildFreeplay(build, slot.Level);
            hero.BuildChoices.FaithRetrainingAllowed = true;
            var option = FreeplayDefaults.Suggest(build.HeroId, LegacyEligible(build, slot, hero, unlocked));
            if (option == null) continue;
            if (option.Id == "splinter-faith" && slot.Level > 1) build.SplinterRetrained = true;
            build.Picks.Add(new(slot.Level, slot.Kind, option.Id));
        }
    }

    private static bool Lesson(string id) => id == "basic-lesson" || RosterFeats.Lessons.Contains(id);

    // Does not call Eligible, ForSlot, HasCandidates or their shared catalog filter.
    private static List<FreeplayOption> LegacyEligible(FreeplayBuild build, FreeplaySlot slot,
        PF2eCharacter hero, HashSet<string> unlocked)
    {
        if (slot.Kind == FreeplayOptions.Fury && !hero.Features.ActiveFeatures.OfType<FuryInstinctFeature>().Any()) return new();
        var chosen = build.Picks.Where(pick => pick.Level <= slot.Level).Select(pick => pick.Option).ToHashSet();
        return FreeplayOptions.All.Where(option => option.Slot == (slot.Kind == FreeplayOptions.Fury ? FreeplayOptions.Class : slot.Kind)
            && (slot.Kind == FreeplayOptions.Feature ? option.Level == slot.Level : option.Level <= (slot.Kind == FreeplayOptions.Fury ? 1 : slot.Level))
            && (slot.Kind == FreeplayOptions.Feature || option.Factory().Category != FeatureCategory.ClassFeature))
            .Where(option => !Lesson(option.Id) || !chosen.Any(Lesson))
            .Where(option => !chosen.Contains(option.Id) && !FreeplayDoctrines.Granted(hero, option)
                && !FreeplayWizardChassis.Granted(hero, option)
                && (option.Heroes.Length == 0 || option.Heroes.Contains(build.HeroId))
                && unlocked.Contains(option.Id)
                && FreeplayOptionRequirements.Check(option, hero, chosen).All(requirement => requirement.Met)).ToList();
    }
}
