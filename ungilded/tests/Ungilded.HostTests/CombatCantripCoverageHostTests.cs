using System.Text.Json;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.Catalog.Spells.Dmg1;
using PF2e.Utilities;
using Ungilded.Characters;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.HostTests;

[TestFixture, NonParallelizable]
public class CombatCantripCoverageHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    [TestCase(SpellcastingTradition.Arcane)]
    [TestCase(SpellcastingTradition.Divine)]
    [TestCase(SpellcastingTradition.Occult)]
    [TestCase(SpellcastingTradition.Primal)]
    public void EveryCommonSourceCantripIsOfferedOnceOnItsTradition(SpellcastingTradition tradition)
    {
        var catalog = FreeplaySpellbook.Catalog().Where(spell => spell.Spell.IsCantrip).ToArray();
        var expected = SourceCantrips(tradition).ToArray();
        Assert.That(expected.Length, Is.GreaterThan(10));
        foreach (string id in expected)
            Assert.That(catalog.Count(spell => spell.SpellId == id && spell.Spell.Traditions.Contains(tradition)), Is.EqualTo(1), id);
        Assert.That(catalog.Select(FreeplaySpellbook.BaseId).Distinct().Count(), Is.EqualTo(catalog.Length));
        Assert.That(catalog.All(spell => !spell.Spell.IsFocusSpell && !spell.SpellId.StartsWith("feat-")), Is.True);
        var minorMagic = FreeplayMinorMagic.Pool(tradition);
        Assert.That(minorMagic.Select(spell => spell.SpellId), Is.EquivalentTo(expected), "Minor Magic must retain its common-only restriction");
    }

    [TestCase(SpellcastingTradition.Arcane, "live-wire")]
    [TestCase(SpellcastingTradition.Divine, "vitality-lash")]
    [TestCase(SpellcastingTradition.Occult, "phase-bolt")]
    [TestCase(SpellcastingTradition.Primal, "spout")]
    public void ExpandedCombatChoicesCanBeAssignedAndReloaded(SpellcastingTradition tradition, string id)
    {
        var build = new FreeplayBuild { HeroId = "elara", MinorMagic = FreeplayMinorMagic.Default(tradition),
            Picks = [new(2, FreeplayOptions.Class, "minor-magic")] };
        var actor = PresetCharacters.BuildFreeplay(build, 6);
        Assert.That(FreeplaySpellbook.Eligible(actor, 0, 0).Any(spell => spell.SpellId == id), Is.True);
        Assert.That(FreeplaySpellbook.Assign(build, actor, 0, 0, id), Is.True);
        var saved = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
        var restored = PresetCharacters.BuildFreeplay(saved, 6);
        Assert.That(restored.Spellcasting.Cantrips[0].SpellId, Is.EqualTo(id));
        Assert.That(restored.Spellcasting.Cantrips.Count, Is.EqualTo(2));
        Assert.That(restored.Spellcasting.Cantrips.All(spell => spell.Spell.Traditions.Contains(tradition)), Is.True);
    }

    [Test]
    public void LiveWireDetailsIncludeBothDamageTypesAtTheResolvedRank()
    {
        var spell = SpellCatalog.Create("live-wire");
        foreach (int rank in new[] { 1, 2, 3 })
        {
            string dice = rank < 3 ? "1d4" : "2d4";
            var detail = ActionDetails.ForSpell(spell, effectiveRank: rank);
            Assert.That(detail.Fields.Single(field => field.Label == "Damage").Value,
                Is.EqualTo($"{dice} slashing + {dice} electricity"));
        }
        Assert.That(spell.AdditionalDamage.Single().Dice.NumberOfDice, Is.EqualTo(1), "previews preserve the source definition");
    }

    [Test]
    public void EveryBloodlineStartsWithLegalCantripsAndRepertoireEntries()
    {
        foreach (string bloodline in FreeplayBloodlines.Available)
        {
            var actor = PresetCharacters.BuildFreeplay(new() { HeroId = "flick", Bloodline = bloodline,
                BloodlineChoice = FreeplayBloodlines.Choice(bloodline, null) }, 6);
            Assert.That(actor.Spellcasting.Cantrips.Count, Is.EqualTo(actor.Spellcasting.CantripCapacity), bloodline);
            foreach (var spell in actor.Spellcasting.Cantrips.Concat(actor.Spellcasting.LeveledSpells).Where(spell => !spell.Spell.IsFocusSpell))
                Assert.That(spell.Spell.Traditions.Contains(actor.Spellcasting.PrimaryTradition) || WayfarerCasting.IsGift(actor, spell),
                    Is.True, $"{bloodline}: {spell.SpellId}");
        }
    }

    [Test]
    public void LegacyAliasesStillResolveWithoutDuplicatePaletteEntries()
    {
        Assert.That(FreeplayPreparation.Resolve("feat-caustic-blast")?.SpellId, Is.EqualTo("caustic-blast"));
        Assert.That(FreeplayPreparation.Contains(new() { Cantrips = ["feat-caustic-blast"] }, "caustic-blast"), Is.True);
        var choice = new FreeplayMinorMagicChoice(SpellcastingTradition.Occult, ["feat-void-warp", "feat-haunting-hymn"]);
        Assert.That(FreeplayMinorMagic.IsValid(choice), Is.True);
        var actor = PresetCharacters.BuildFreeplay(new() { HeroId = "elara", MinorMagic = choice,
            Picks = [new(2, FreeplayOptions.Class, "minor-magic")] }, 2);
        Assert.That(actor.Spellcasting.Cantrips.Select(spell => spell.SpellId), Is.EquivalentTo(choice.Cantrips));
        Assert.That(FreeplaySpellbook.Catalog().Count(spell => FreeplaySpellbook.BaseId(spell) == "haunting-hymn"), Is.EqualTo(1));
        Assert.That(FreeplayMinorMagic.IsValid(new(SpellcastingTradition.Occult, ["feat-haunting-hymn", "haunting-hymn"])), Is.False);
    }

    [Test]
    public void WizardCanExchangeBookEntriesForNewCombatCantripsWithoutBypassingTheBook()
    {
        var build = new FreeplayBuild { HeroId = "fenwick" };
        var original = PresetCharacters.BuildFreeplay(build, 3);
        var book = FreeplayPreparation.Default(original);
        if (!FreeplayPreparation.Contains(book, "live-wire"))
        {
            book.Cantrips.RemoveAt(0);
            Assert.That(FreeplayPreparation.CanGrant(book, original, SpellCatalog.Create("live-wire")), Is.True);
            book.Cantrips.Add("live-wire");
        }
        build.WizardBook = book;
        var actor = PresetCharacters.BuildFreeplay(build, 3);
        int slot = Enumerable.Range(0, actor.Spellcasting.Cantrips.Count)
            .First(index => FreeplaySpellbook.CanAssign(actor, 0, index, "live-wire"));
        Assert.That(FreeplaySpellbook.Assign(build, actor, 0, slot, "live-wire"), Is.True);
        Assert.That(PresetCharacters.BuildFreeplay(build, 3).Spellcasting.Cantrips.Any(spell => spell.SpellId == "live-wire"), Is.True);
    }

    [Test]
    public void StartingMetalAndItsIdentitySurviveSnapshotsWithoutReplacingLostCurrentItems()
    {
        var build = new FreeplayBuild { HeroId = "tharr" };
        var actor = PresetCharacters.BuildFreeplay(build, 2);
        var metal = NeedleDartsMetalSources.Get(actor).Single(item => item.ItemId == SpellcastingMaterials.IronFragmentId);
        var snapshot = FreeplayResources.Capture(actor);
        var restored = PresetCharacters.BuildFreeplay(build, 2);
        snapshot.Restore(restored);
        Assert.That(NeedleDartsMetalSources.Get(restored).Single(item => item.ItemId == metal.ItemId).InstanceId, Is.EqualTo(metal.InstanceId));
        snapshot.Weapons!.OtherItems = snapshot.Weapons.OtherItems.Where(item => item.Id != metal.ItemId).ToArray();
        snapshot.Restore(restored);
        Assert.That(NeedleDartsMetalSources.Get(restored).Any(item => item.ItemId == metal.ItemId), Is.False);
        snapshot.SpellMaterialsInitialized = false;
        snapshot.Restore(restored);
        Assert.That(NeedleDartsMetalSources.Get(restored).Count(item => item.ItemId == metal.ItemId), Is.EqualTo(1), "old caster saves receive the new ordinary component once");
    }

    private static IEnumerable<string> SourceCantrips(SpellcastingTradition tradition)
    {
        foreach (string path in Directory.EnumerateFiles(Path.Combine(HostData.PacksRoot, "spells"), "*.json", SearchOption.AllDirectories))
        {
            using var document = JsonDocument.Parse(File.ReadAllText(path));
            var root = document.RootElement;
            if (root.ValueKind != JsonValueKind.Object || !root.TryGetProperty("system", out var system)) continue;
            var traits = system.GetProperty("traits");
            var tags = traits.GetProperty("value").EnumerateArray().Select(value => value.GetString()).ToArray();
            if (!tags.Contains("cantrip") || tags.Contains("focus") || traits.GetProperty("rarity").GetString() != "common") continue;
            if (!system.GetProperty("publication").GetProperty("remaster").GetBoolean()) continue;
            if (traits.GetProperty("traditions").EnumerateArray().Any(value => value.GetString() == tradition.ToString().ToLowerInvariant()))
                yield return Path.GetFileNameWithoutExtension(path);
        }
    }
}
