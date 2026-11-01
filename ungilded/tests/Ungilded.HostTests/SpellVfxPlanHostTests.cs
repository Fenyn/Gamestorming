using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Catalog;
using Ungilded.Fx;
using Ungilded.Presets;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

[TestFixture]
public class SpellVfxPlanHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    [Test]
    public void EveryMappingResolvesToAnImplementedSpellThroughRankThree()
    {
        foreach (string id in SpellVfxCatalog.SpellIds)
        {
            var spell = PresetSpells.Get(id) ?? (SpellCatalog.TryCreate(id, out var core) ? core : null);
            Assert.That(spell, Is.Not.Null, id);
            Assert.That(spell!.Spell.IsCantrip || spell.Spell.SpellLevel is >= 1 and <= 3, Is.True, id);
        }
    }

    [TestCase("preset-heal", "heal")]
    [TestCase("freeplay-harm", "harm")]
    public void LivePresetAndHeightenedIdsHaveTheCanonicalPresentation(string hostId, string canonical)
    {
        foreach (string id in new[] { hostId, hostId + "-rank-3" })
        {
            var source = PresetSpells.Get(id)!;
            var context = Context(canonical);
            context.SourceAction = source;
            context.Spell = source.Spell;
            context.TargetResults = new() { new() { Target = context.Caster, TargetAffected = true } };
            Assert.That(SpellVfxPlan.From(context).Single().Family,
                Is.EqualTo(SpellVfxCatalog.Find(canonical)!.Family), source.SpellId);
        }
    }

    [Test]
    public void LightningDeliveryUsesTheResolvedLineEvenWhenNoCreatureIsHit()
    {
        var context = Context("lightning-bolt");
        context.AreaResult = new() { AreaType = AreaType.Line, Origin = new(1, 2),
            Aim = new(new(2, 2.5f), new(10, 2.5f)),
            AffectedTiles = new() { new(2, 2), new(3, 2), new(4, 2) } };
        context.Targets.Clear();
        var path = SpellVfxPaths.From(context).Single();
        Assert.That(path.Start.x, Is.EqualTo(2));
        Assert.That(path.End.x, Is.EqualTo(5), "The resolved footprint stops at column 4, regardless of aim distance.");
        Assert.That(path.End.y, Is.EqualTo(2.5f));
        context.IsPreview = true;
        Assert.That(SpellVfxPaths.From(context), Is.Empty);
        context.IsPreview = false; context.Counteracted = true;
        Assert.That(SpellVfxPaths.From(context), Is.Empty);
    }

    [Test]
    public void SavedCantripAliasesAndHeightenedIdsKeepTheirVisualFamily()
    {
        Assert.That(SpellVfxCatalog.Find("feat-haunting-hymn-rank-3"), Is.EqualTo(SpellVfxCatalog.Find("haunting-hymn")));
        Assert.That(SpellVfxCatalog.Find("heal-rank-3"), Is.EqualTo(SpellVfxCatalog.Find("heal")));
        Assert.That(SpellVfxCatalog.Find("unknown-spell"), Is.Null);
    }

    private static SpellContext Context(string id)
    {
        var caster = PresetCharacters.BuildFreeplay(new Ungilded.Freeplay.FreeplayBuild { HeroId = "fenwick" }, 1);
        var spell = SpellCatalog.Create(id);
        return new() { Caster = caster, SourceAction = spell, Spell = spell.Spell, Targets = new() { caster } };
    }

    [Test]
    public void PreviewsAndCounteractedCastsNeverProduceCues()
    {
        var context = Context("shield");
        context.IsPreview = true;
        Assert.That(SpellVfxPlan.From(context), Is.Empty);
        context.IsPreview = false; context.Counteracted = true;
        Assert.That(SpellVfxPlan.From(context), Is.Empty);
    }

    [Test]
    public void CantripsHaveTheSameVisualStrengthBudgetAsRankOneSpells()
    {
        var cantrip = Context("guidance");
        var ranked = Context("mystic-armor");
        Assert.That(cantrip.Spell.IsCantrip, Is.True);
        Assert.That(ranked.Spell.SpellLevel, Is.EqualTo(1));
        Assert.That(SpellVfxPlan.From(cantrip).Single().Power,
            Is.EqualTo(SpellVfxPlan.From(ranked).Single().Power));
    }

    [Test]
    public void AnEmanationHasACasterCueWithoutAffectedEnemies()
    {
        var context = Context("bane");
        context.Targets.Clear();
        var cue = SpellVfxPlan.From(context).Single();
        Assert.That(cue.Target, Is.SameAs(context.Caster));
        Assert.That(cue.Placement, Is.EqualTo(SpellVfxPlacement.Ground));
        Assert.That(cue.Damage, Is.Empty);
    }

    [Test]
    public void DefendedTargetsAndSecondaryDamageDoNotCreateFalseOrDuplicateHits()
    {
        var context = Context("electric-arc");
        var hit = PresetCharacters.BuildRecruit(1, 2);
        var avoided = PresetCharacters.BuildRecruit(1, 2);
        var damage = new DamageResult { TotalDamage = 3 };
        context.TargetResults = new()
        {
            new() { Target = hit, TargetAffected = true, DamageResult = damage },
            new() { Target = avoided, TargetAffected = false },
            new() { Target = hit, TargetAffected = true, IsSecondaryDamage = true, DamageResult = new() { TotalDamage = 1 } },
        };
        var cue = SpellVfxPlan.From(context).Single();
        Assert.That(cue.Target, Is.SameAs(hit));
        Assert.That(cue.Damage, Is.EqualTo(new[] { damage }));
    }

    [Test]
    public void AConcealmentMissDoesNotShowAContactEffect()
    {
        var context = Context("ignition");
        context.TargetResults = new() { new() { Target = context.Caster, TargetAffected = true, ConcealmentMiss = true } };
        Assert.That(SpellVfxPlan.From(context), Is.Empty);
    }

    [Test]
    public void MultiTargetImpactsAreUniqueAndElectricDeliveryFollowsSelectionOrder()
    {
        var context = Context("electric-arc");
        var first = PresetCharacters.BuildRecruit(1, 2);
        var second = PresetCharacters.BuildRecruit(1, 2);
        context.Targets = new() { first, second };
        context.TargetResults = new()
        {
            new() { Target = second, TargetAffected = true },
            new() { Target = first, TargetAffected = true },
            new() { Target = second, TargetAffected = true, IsSecondaryDamage = true },
        };
        Assert.That(SpellVfxPlan.From(context).Select(c => c.Target), Is.EquivalentTo(new[] { first, second }));
        var links = SpellVfxPlan.Links(context);
        Assert.That(links, Has.Count.EqualTo(2));
        Assert.That(links[0].Source, Is.SameAs(context.Caster));
        Assert.That(links[0].Target, Is.SameAs(first));
        Assert.That(links[1].Source, Is.SameAs(first));
        Assert.That(links[1].Target, Is.SameAs(second));
        Assert.That(links[1].Delay, Is.GreaterThan(links[0].Delay));
    }

    [Test]
    public void SavingRecipientStillReceivesDeliveryWithoutInventingAHit()
    {
        var context = Context("electric-arc");
        var saved = PresetCharacters.BuildRecruit(1, 2);
        var hit = PresetCharacters.BuildRecruit(1, 2);
        context.Targets = new() { saved, hit };
        context.TargetResults = new()
        {
            new() { Target = saved, TargetAffected = false },
            new() { Target = hit, TargetAffected = true },
        };
        Assert.That(SpellVfxPlan.From(context).Single().Target, Is.SameAs(hit));
        Assert.That(SpellVfxPlan.Links(context), Has.Count.EqualTo(2));
        context.IsPreview = true;
        Assert.That(SpellVfxPlan.Links(context), Is.Empty);
        context.IsPreview = false; context.Counteracted = true;
        Assert.That(SpellVfxPlan.Links(context), Is.Empty);
    }

    [TestCase("force-barrage")]
    [TestCase("heal")]
    public void MultiTargetSpellsKeepEveryRecipientAndAggregateRepeatedResults(string id)
    {
        var context = Context(id);
        var first = PresetCharacters.BuildRecruit(1, 2);
        var second = PresetCharacters.BuildRecruit(1, 2);
        context.Targets = new() { first, second };
        context.TargetResults = new()
        {
            new() { Target = first, TargetAffected = true, HealingApplied = id == "heal" ? 3 : 0 },
            new() { Target = second, TargetAffected = true, HealingApplied = id == "heal" ? 2 : 0 },
            new() { Target = first, TargetAffected = true, HealingApplied = id == "heal" ? 1 : 0 },
        };
        var cues = SpellVfxPlan.From(context);
        Assert.That(cues.Select(c => c.Target), Is.EquivalentTo(new[] { first, second }));
        if (id == "heal") Assert.That(cues.Single(c => c.Target == first).Healing, Is.EqualTo(4));
        Assert.That(SpellVfxPlan.Links(context), Is.Empty, "Only assigned link profiles create paths.");
    }

    [Test]
    public void HealUsesVitalityForDamageAndHealingForRestoredHitPoints()
    {
        var context = Context("heal");
        context.TargetResults = new() { new() { Target = context.Caster, DamageResult = new() { TotalDamage = 4 } } };
        Assert.That(SpellVfxPlan.From(context).Single().Family, Is.EqualTo("vitality"));
        context.TargetResults = new() { new() { Target = context.Caster, HealingApplied = 4 } };
        Assert.That(SpellVfxPlan.From(context).Single().Family, Is.EqualTo("healing"));
        Assert.That(SpellVfxPlan.From(context).Single().Healing, Is.EqualTo(4));
    }

    [Test]
    public void EmptyGroundAreasStillProduceOneCueUsingTheActualFootprint()
    {
        var context = Context("grease");
        context.AreaResult = new() { AffectedTiles = new() { new PF2eVec(2, 2), new PF2eVec(3, 2) } };
        var cue = SpellVfxPlan.From(context).Single();
        Assert.That(cue.Placement, Is.EqualTo(SpellVfxPlacement.Area));
        Assert.That(cue.Tiles, Is.EqualTo(context.AreaResult.AffectedTiles));
    }

    [Test]
    public void SelfBuffsCanBePresentedWithoutInventingAnEnemyTarget()
    {
        var context = Context("shield");
        var cue = SpellVfxPlan.From(context).Single();
        Assert.That(cue.Target, Is.SameAs(context.Caster));
        Assert.That(cue.Placement, Is.EqualTo(SpellVfxPlacement.Ground));
    }
}
