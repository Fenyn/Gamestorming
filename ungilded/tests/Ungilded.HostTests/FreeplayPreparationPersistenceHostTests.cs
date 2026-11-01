using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.HostTests;

[TestFixture, NonParallelizable]
public class FreeplayPreparationPersistenceHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();
    [TestCase("fenwick", false)] [TestCase("fenwick", true)]
    [TestCase("tharr", false)] [TestCase("tharr", true)]
    public void RebuildPreservesSpentPreparationsAndDistinctFocusIncludingLegacyFocusIds(string hero, bool legacyFocusIds)
    {
        var build = new FreeplayBuild { HeroId = hero };
        if (hero == "tharr")
        {
            build.Doctrine = "cloistered-cleric"; build.DoctrineDomain = "healing";
            build.SyncreticDeity = "nethys"; build.SyncreticDomain = "magic";
            build.Alignment = PF2e.Data.LegacyAlignment.NeutralGood;
            build.Picks.Add(new(2, FreeplayOptions.Class, "syncretism"));
        }
        var original = PresetCharacters.BuildFreeplay(build, 3);
        var focus = original.Spellcasting.LeveledSpells.Where(spell => spell.Spell.IsFocusSpell).ToArray();
        Assert.That(focus.Length, Is.EqualTo(hero == "tharr" ? 2 : 1));
        original.Spellcasting.ConsumePreparedSpell(original.Spellcasting.LeveledSpells.First(spell => !spell.Spell.IsFocusSpell));
        original.Spellcasting.ConsumeFocusPoint();
        var save = FreeplayResources.Capture(original);
        var savedSpells = save.Spells!;
        Assert.That(savedSpells.SelectMany(rank => rank.SpellIds ?? []).Intersect(focus.Select(spell => spell.SpellId)), Is.Empty,
            "focus spells are feature-owned and never serialized as ordinary preparations");
        if (legacyFocusIds)
        {
            savedSpells[0].SpellIds = (savedSpells[0].SpellIds ?? []).Concat(focus.Select(spell => spell.SpellId)).ToArray();
            savedSpells[0].Remaining += focus.Length;
        }
        var restored = PresetCharacters.BuildFreeplay(build, 3); save.Restore(restored);
        string Describe(PF2e.Core.ICharacter actor) => string.Join(", ", actor.Spellcasting.LeveledSpells.Select(spell => $"{spell.SpellId}(rank{spell.Spell.SpellLevel},focus={spell.Spell.IsFocusSpell})"));
        Assert.That(restored.Spellcasting.LeveledSpells.Select(spell => (spell.SpellId, spell.Spell.IsFocusSpell)),
            Is.EquivalentTo(original.Spellcasting.LeveledSpells.Select(spell => (spell.SpellId, spell.Spell.IsFocusSpell))),
            $"Original: [{Describe(original)}]; restored: [{Describe(restored)}]");
        Assert.That(restored.Spellcasting.CurrentFocusPoints, Is.EqualTo(original.Spellcasting.CurrentFocusPoints));
    }
}
