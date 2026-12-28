using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.HostTests;

/// <summary>Every god on the faith screen makes a working Cleric, and saves that name an old god still load.</summary>
[TestFixture, NonParallelizable]
public class FreeplayFaithHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    [Test]
    public void EveryOfferedGodBuildsAClericWithTheirOwnRules()
    {
        Assert.That(FreeplayFaith.Available, Is.EqualTo(new[] { "aveline", "castavel", "jorrimund", "ruvene", "thessora", "nevarine", "emmerin", "haldrim" }));
        foreach (string id in FreeplayFaith.Available)
            foreach (string doctrine in FreeplayDoctrines.Available)
                foreach (int level in new[] { 1, 5 })
                {
                    string at = $"{id} {doctrine} {level}";
                    var start = new FreeplayBuild { HeroId = "tharr", Doctrine = doctrine };
                    var build = FreeplayFaith.Change(start, id, start.Font, default, false, null, level);
                    build.Weapon = "";
                    var hero = PresetCharacters.BuildFreeplay(build, level);
                    var god = hero.BuildChoices.Deity;
                    Assert.That(god.DefinitionId, Is.EqualTo(id), at);
                    Assert.That(god.Domains, Is.Not.Empty, at);
                    Assert.That(god.GrantedSpells.All(grant => grant.Spell != null), Is.True, at);
                    Assert.That(hero.Equipment.MainHandWeapon?.Definition, Is.SameAs(god.FavoredWeapon), at);
                    Assert.That(FreeplayEquipment.Proficient(hero, FreeplayFaith.StarterWeapon(build)), Is.True, at);
                    Assert.That(god.AllowsFont(FreeplayFaith.Font(build)), Is.True, at);
                    foreach (var grant in god.GrantedSpells.Where(grant => grant.SpellRank * 2 - 1 <= level))
                        Assert.That(FreeplaySpellbook.Pool(hero, grant.SpellRank).Any(spell => spell.SpellId == grant.Spell.SpellId), Is.True, $"{at} {grant.Spell.SpellId}");
                }
    }

    [TestCase("nethys", "thessora", "staff")] [TestCase("droskar", "aveline", "")]
    public void ASavedOldGodBecomesOneTheGameHas(string old, string now, string weapon)
    {
        var save = new FreeplayProgress();
        save.Builds["tharr"] = new() { HeroId = "tharr", Deity = old, Weapon = old == "nethys" ? "staff" : "light-hammer",
            Doctrine = "cloistered-cleric", DoctrineDomain = old == "nethys" ? "magic" : "tyranny" };
        FreeplaySaveRepair.Repair(save);
        var build = save.Builds["tharr"];
        Assert.That((build.Deity, build.Weapon), Is.EqualTo((now, weapon)));
        Assert.That(PresetCharacters.BuildFreeplay(build, 3).BuildChoices.Deity.DefinitionId, Is.EqualTo(now));
        if (old == "nethys") Assert.That(FreeplayFaith.Domain(build, build.DoctrineDomain), Is.EqualTo("magic"));
    }
}
