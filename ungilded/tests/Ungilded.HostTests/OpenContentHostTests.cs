using System.Text.Json;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.HostTests;

/// <summary>The game offers ORC content only, and a save made before the older content left still loads and plays.</summary>
[TestFixture, NonParallelizable]
public class OpenContentHostTests
{
    private static readonly HashSet<string> OpenEverywhere = new(), ClosedSomewhere = new();
    private static PackLoader loader = null!;

    [OneTimeSetUp]
    public void Load()
    {
        HostData.EnsureLoaded();
        loader = new PackLoader(HostData.PacksRoot);
        loader.LoadAll();
        foreach (string folder in new[] { "feats", "spells", "equipment" })
            foreach (string path in Directory.EnumerateFiles(Path.Combine(HostData.PacksRoot, folder), "*.json", SearchOption.AllDirectories))
                (OpenContent.Allows(File.ReadAllText(path)) ? OpenEverywhere : ClosedSomewhere).Add($"{folder}/{Path.GetFileNameWithoutExtension(path)}");
        foreach (string path in Directory.EnumerateFiles(Path.Combine(HostData.OwnEntries, "feats"), "*.json", SearchOption.AllDirectories))
        {
            Assert.That(JsonDocument.Parse(File.ReadAllText(path)).RootElement.GetProperty("system").GetProperty("publication").GetProperty("license").GetString(),
                Is.EqualTo("ORC"), path);
            OpenEverywhere.Add($"feats/{Path.GetFileNameWithoutExtension(path)}");
        }
        Assert.That(ClosedSomewhere, Is.Not.Empty);
    }

    private static bool Closed(string folder, string id) =>
        ClosedSomewhere.Contains($"{folder}/{id}") && !OpenEverywhere.Contains($"{folder}/{id}");

    [Test]
    public void NoOfferedFeatOrSpellComesFromAnotherLicence() => Assert.Multiple(() =>
    {
        Assert.That(FreeplayOptions.All.Select(option => option.Id).Where(id => Closed("feats", id)), Is.Empty);
        Assert.That(FreeplaySpellbook.Catalog().Select(FreeplaySpellbook.BaseId).Where(id => Closed("spells", id)), Is.Empty);
    });

    [TestCase("ghoul")] [TestCase("troll")] [TestCase("owlbear")]
    public void ARemovedCreatureIsNeitherListedNorLoadedByName(string slug)
    {
        Assert.That(loader.Creatures.Any(creature => CreatureSlug.Normalize(creature.CreatureName) == slug), Is.False);
        Assert.Throws<InvalidDataException>(() => new PackLoader(HostData.PacksRoot).LoadCreatureFile("pathfinder-bestiary", slug));
    }

    [Test]
    public void EveryRosterHeroStillBuilds()
    {
        foreach (var hero in FreeplayRoster.All)
            foreach (int level in new[] { 1, 6 })
                Assert.DoesNotThrow(() => PresetCharacters.BuildFreeplay(new() { HeroId = hero.Id, Weapon = hero.Weapon, Armor = hero.Armor }, level), $"{hero.Id} {level}");
    }

    [Test]
    public void ASaveThatNamesRemovedContentLoadsWithoutIt()
    {
        var save = new FreeplayProgress { Heroes = ["elara", "player", "sera"], Party = ["elara", "player", "sera"] };
        save.Builds["elara"] = new() { HeroId = "elara", Weapon = "talwar", Picks = [new(2, FreeplayOptions.Class, "minor-magic")] };
        save.Builds["hilde"] = new() { HeroId = "hilde", Weapon = "staff", Picks = [new(6, FreeplayOptions.Class, "eidolons-opportunity")] };
        FreeplaySaveRepair.Repair(save);
        FreeplayPickRepair.Repair(save);
        Assert.That(save.Party, Does.Contain("sera"));
        Assert.That(save.Builds["hilde"].Picks.Select(pick => pick.Option), Is.EqualTo(new[] { "eidolons-retort" }));
        Assert.That(save.Builds["elara"].Picks.Select(pick => pick.Option), Does.Not.Contain("minor-magic"));
        Assert.DoesNotThrow(() => PresetCharacters.BuildFreeplay(JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(save.Builds["elara"]))!, 3));
    }

    [Test]
    public void SaveRepairKeepsEverySpellAHeroCanStillHave() => Assert.Multiple(() =>
    {
        foreach (var hero in FreeplayRoster.All)
            foreach (int level in new[] { 1, 5, 10 })
            {
                var spells = PresetCharacters.BuildFreeplay(new() { HeroId = hero.Id }, level).Spellcasting;
                if (spells == null) continue;
                Assert.That(spells.Cantrips.Concat(spells.LeveledSpells).Select(spell => spell.SpellId).Where(id => !FreeplaySpellbook.Exists(id)),
                    Is.Empty, $"{hero.Id} {level}");
            }
        foreach (string id in new[] { "needle-darts", "admonishing-ray-rank-3" }) Assert.That(FreeplaySpellbook.Exists(id), Is.False, id);
    });
}
