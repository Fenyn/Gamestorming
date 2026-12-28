using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.Walls;
using Ungilded.Fx;
using Ungilded.Presets;
using Ungilded.Data;
using Ungilded.Freeplay;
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

    [TestCase("disguise-magic", "hd-arcane-boon", null, "arcane")]
    [TestCase("mind-reading", "hd-arcane-hex", null, "arcane")]
    [TestCase("alarm", "hd-arcane-circle", null, "arcane")]
    [TestCase("fireball", "hd-fireball", "fire", "fire")]
    public void ASpellWithoutItsOwnEffectTakesTheLookOfWhatItDoes(string id, string family, string? bolt, string cast)
    {
        var look = SpellVfxCatalog.For(SpellCatalog.Create(id), null)!;
        Assert.That((look.Family, look.Bolt, look.Cast), Is.EqualTo((family, bolt, cast)));
    }

    [TestCase("chilling-darkness", "shadow", "shadow", null)]
    [TestCase("barbed-spear", "blood", "spear", null)]
    [TestCase("share-life", "vitality", null, "drain-vitality")]
    [TestCase("mist", "wind", null, null)]
    public void ASpellMadeFromPartsKeepsItsMaterialInFlight(string id, string cast, string? bolt, string? drain)
    {
        var look = SpellVfxCatalog.For(SpellCatalog.Create(id), null)!;
        Assert.That((look.Family, look.Cast, look.Bolt, look.Drain), Is.EqualTo(("hd-" + id, cast, bolt, drain)));
    }

    // Earth, water and wood all deal bludgeoning damage, so the look can't come from the damage type.
    [TestCase("earth", "hd-stone-hit", "stone")]
    [TestCase("air", "hd-toss-air", "gust")]
    [TestCase("water", "hd-toss-water", "blob")]
    [TestCase("metal", "hd-toss-metal", "spike")]
    [TestCase("wood", "hd-toss-wood", "log")]
    [TestCase("fire", "hd-ignition", "fire")]
    public void ElementalTossTakesTheLookOfTheSorcerersElement(string element, string family, string bolt)
    {
        var build = new FreeplayBuild { HeroId = "flick", Bloodline = "elemental", BloodlineChoice = FreeplayBloodlines.Choice("elemental", element) };
        var look = SpellVfxCatalog.Find("elemental-toss")!.For(PresetCharacters.BuildFreeplay(build, 1));
        Assert.That((look.Family, look.Bolt), Is.EqualTo((family, bolt)));
    }

    [Test]
    public void DejaVuFindsItsOwnEffectUnderItsAccentedId()
        => Assert.That(SpellVfxCatalog.For(SpellCatalog.Create("déjà-vu"), null)!.Family, Is.EqualTo("hd-deja-vu"));

    private static IReadOnlyList<SpellVfxCue> Placed(string id, SpellWallPlacement placement)
    {
        var context = Context(id);
        context.Targets.Clear();
        ((SpellWallCastAction)context.SourceAction).Placement = placement;
        return SpellVfxPlan.From(context);
    }

    [Test]
    public void AStraightWallIsCoveredEndToEndByEqualPieces()
    {
        // Twelve borders on the south side of row 3, from column 1: the wall runs from x 1 to 13 along z 4.
        var cues = Placed("wall-of-shadow", SpellWallPlacement.EdgeLine(new(1, 3), new(0, 1), 12));
        Assert.That(cues.Select(cue => cue.Stretch!.X), Is.EqualTo(new[] { 3f, 7f, 11f }).Within(0.001f));
        Assert.That(cues.Select(cue => cue.Stretch!.Z), Is.All.EqualTo(4f).Within(0.001f));
        Assert.That(cues.Select(cue => cue.Stretch!.Length), Is.All.EqualTo(4f).Within(0.001f));
        Assert.That(cues.Count(cue => !cue.Echo), Is.EqualTo(1), "Only one piece shakes the camera.");
    }

    [Test]
    public void AWallTurnsWithItsLine()
    {
        var piece = Placed("wall-of-thorns", SpellWallPlacement.TileLine(new(5, 2), new(5, 5))).Single().Stretch!;
        Assert.That((piece.X, piece.Z, piece.Length), Is.EqualTo((5.5f, 4f, 4f)));
        Assert.That(MathF.Abs(MathF.Cos(piece.Yaw)), Is.EqualTo(0f).Within(0.001f));
        var one = Placed("wall-of-shadow", SpellWallPlacement.EdgeLine(new(2, 2), new(1, 0), 1)).Single().Stretch!;
        Assert.That((one.X, one.Z), Is.EqualTo((3f, 2.5f)));
        Assert.That(MathF.Abs(MathF.Cos(one.Yaw)), Is.EqualTo(0f).Within(0.001f), "A single border keeps its own direction.");
    }

    [Test]
    public void ABentWallSplitsAtItsCornerAndCoversEverySquare()
    {
        var tiles = new PF2eVec[] { new(1, 1), new(2, 1), new(3, 1), new(4, 1), new(4, 2), new(4, 3), new(4, 4) };
        var pieces = Placed("wall-of-wind", SpellWallPlacement.OfTiles(tiles)).Select(cue => cue.Stretch!).ToArray();
        Assert.That(pieces.Sum(piece => piece.Length), Is.EqualTo(tiles.Length).Within(0.001f));
        Assert.That(pieces, Has.Length.EqualTo(2));
        Assert.That(MathF.Abs(MathF.Cos(pieces[0].Yaw - pieces[1].Yaw)), Is.EqualTo(0f).Within(0.001f));
    }

    [Test]
    public void EachLargeStructureStandsOnItsOwnFourSquares()
    {
        var cues = Placed("steel-fortifications", SpellWallPlacement.OfTiles(new PF2eVec[] { new(2, 2), new(6, 2) }));
        Assert.That(cues.Select(cue => cue.Tiles.Count), Is.EqualTo(new[] { 4, 4 }));
        Assert.That(cues[1].Tiles, Does.Contain(new PF2eVec(7, 3)));
    }

    [Test]
    public void ASpellThatChoosesNobodyPlaysOnItsCaster()
    {
        var context = Context("see-the-unseen");
        context.Targets.Clear();
        var cue = SpellVfxPlan.From(context).Single();
        Assert.That(cue.Family, Is.EqualTo("hd-see-the-unseen"));
        Assert.That(cue.Target, Is.SameAs(context.Caster));
    }

    // The presenter plays these at the creature's token, so a cue here would play them twice.
    [TestCase("ghostly-carrier")]
    [TestCase("illusory-creature")]
    [TestCase("marvelous-mount")]
    [TestCase("summon-undead")]
    public void ASpellThatCallsACreatureLeavesItsEffectToTheCreature(string id)
    {
        var context = Context(id);
        context.Targets.Clear();
        Assert.That(SpellVfxPlan.From(context), Is.Empty);
    }

    [Test]
    public void EveryAbilityLookNamesScenesInTheLibrary()
    {
        string root = TestContext.CurrentContext.TestDirectory;
        while (!System.IO.File.Exists(System.IO.Path.Combine(root, "project.godot"))) root = System.IO.Path.GetDirectoryName(root)!;
        string library = System.IO.File.ReadAllText(System.IO.Path.Combine(root, "scenes/fx/spells/spell_effects.tres"));
        Assert.That(SpellVfxCatalog.AbilityIds, Is.Not.Empty);
        foreach (var id in SpellVfxCatalog.AbilityIds)
        {
            var look = SpellVfxCatalog.AbilityLook(id)!;
            Assert.That(library, Does.Contain($"\"{look.Family}\""), id);
            if (look.Moment == AbilityVfxMoment.Hit2) Assert.That(look.Second, Is.Not.Null, id);
            if (look.Second != null) Assert.That(library, Does.Contain($"\"{look.Second}\""), id);
        }
    }

    [Test]
    public void EveryAbilityLookBelongsToAnActionTheGameHas()
    {
        var known = Ungilded.Combat.SkillActionCatalog.All.ToDictionary(action => action.Id, action => PF2e.Actions.ActionIdentity.Of(action.Factory()));
        // The engine keeps its lists of monster abilities to itself.
        var monsters = typeof(PF2e.Core.CreatureFactory).Assembly.GetTypes()
            .Where(type => type.Namespace == "PF2e.Import" && type.Name.StartsWith("Monster") && type.Name.EndsWith("Catalog"))
            .SelectMany(type => type.GetFields(System.Reflection.BindingFlags.Static | System.Reflection.BindingFlags.NonPublic))
            .Select(field => field.GetValue(null)).OfType<System.Collections.IDictionary>()
            .SelectMany(list => list.Keys.OfType<string>()).ToHashSet();
        // Some ids are written into the engine's code instead: reactions, spawn that rise, orders.
        monsters.UnionWith(EngineStrings());
        // One id with several shapes names the shape: "All-Made-One (Fire)", "Play the Pipes (Fear)". "-far" is an area set down away from its user.
        var shapes = new[] { "air", "earth", "fire", "metal", "water", "wood", "charm", "fear", "sleep", "far" };
        // creature:ability is one creature's own look, and ability@strike the look of one of its Strikes. "strike" is a Strike on its own, and "hit-" an ordinary hit.
        var ids = SpellVfxCatalog.AbilityIds.Select(id => id[(id.IndexOf(':') + 1)..].Split('@')[0]).Where(id => id != "strike" && !id.StartsWith("hit-")).ToList();
        var unknown = ids.Where(id => !known.ContainsKey(id) && !monsters.Contains(id)
            // Keeping a monster's area going has the id of the area with this in front.
            && !(id.StartsWith("sustain-") && monsters.Contains(id["sustain-".Length..]))
            // The Strides an order gives the allies have the id of the order with this behind.
            && !(id.EndsWith("-stride") && monsters.Contains(id[..^"-stride".Length]))
            && !(id.LastIndexOf('-') is > 0 and var shape && shapes.Contains(id[(shape + 1)..]) && monsters.Contains(id[..shape]))
            && !(id.LastIndexOf('-') is > 0 and var kind && System.Enum.TryParse<PF2e.Data.DamageType>(id[(kind + 1)..], true, out _) && monsters.Contains(id[..kind]))
            && id is not ("constrict" or "capturing-grab" or "knockdown" or "push" or "homunculus-poison")).ToList();
        var renamed = ids.Where(id => known.TryGetValue(id, out var name) && name != id).ToList();
        Assert.That(string.Join(" ", unknown), Is.Empty);
        Assert.That(renamed, Is.Empty, "the presenter would look these up under another id");
    }

    /// <summary>Every string the engine's code holds.</summary>
    private static IEnumerable<string> EngineStrings()
    {
        using var file = new System.Reflection.PortableExecutable.PEReader(System.IO.File.OpenRead(typeof(PF2e.Core.CreatureFactory).Assembly.Location));
        var reader = System.Reflection.Metadata.PEReaderExtensions.GetMetadataReader(file);
        for (var at = System.Reflection.Metadata.Ecma335.MetadataTokens.UserStringHandle(1); !at.IsNil; at = System.Reflection.Metadata.Ecma335.MetadataReaderExtensions.GetNextHandle(reader, at))
            yield return reader.GetUserString(at);
    }

    // Without a look of its own, damage falls back on the plain blunt hit. Acid splashes instead.
    [Test]
    public void EveryKindOfDamageShowsItsOwnHit([Values] bool critical)
    {
        var plain = new[] { PF2e.Data.DamageType.Bludgeoning, PF2e.Data.DamageType.Acid, PF2e.Data.DamageType.Precision };
        // From Untyped on they are categories, never a kind of damage dealt.
        foreach (var kind in System.Enum.GetValues<PF2e.Data.DamageType>().Where(kind => kind < PF2e.Data.DamageType.Untyped).Except(plain))
        {
            string family = SpellVfxCatalog.HitLook(kind, critical)!.Family;
            Assert.That(family, Does.StartWith("hd-feat-hit-" + kind.ToString().ToLowerInvariant()));
            Assert.That(family.EndsWith("-critical"), Is.EqualTo(critical && kind != PF2e.Data.DamageType.Bleed), family);
        }
        Assert.That(SpellVfxCatalog.HitLook(null, critical), Is.EqualTo(SpellVfxCatalog.HitLook(PF2e.Data.DamageType.Bludgeoning, critical)));
    }

    [Test]
    public void EveryCatalogSpellHasALookWhoseScenesExist()
    {
        string root = TestContext.CurrentContext.TestDirectory;
        while (!System.IO.File.Exists(System.IO.Path.Combine(root, "project.godot"))) root = System.IO.Path.GetDirectoryName(root)!;
        string library = System.IO.File.ReadAllText(System.IO.Path.Combine(root, "scenes/fx/spells/spell_effects.tres"));
        foreach (string id in SpellCatalog.Ids)
        {
            var look = SpellVfxCatalog.For(SpellCatalog.Create(id), null)!;
            foreach (string? key in new[] { look.Family, look.DamageFamily, look.Cast == null ? null : "hd-cast-" + look.Cast,
                look.Cast == null ? null : "hd-hand-" + look.Cast, look.Drain == null ? null : "hd-bolt-" + look.Drain, look.Bolt == null ? null : "hd-bolt-" + look.Bolt })
                if (key != null) Assert.That(library, Does.Contain($"\"{key}\": "), id);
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
    public void ASummonPlaysNothingOnItsCaster()
    {
        var context = Context("summon-undead");
        context.Targets.Clear();
        Assert.That(SpellVfxPlan.From(context), Is.Empty);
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
        Assert.That(SpellVfxPlan.From(context).Single().Family, Is.EqualTo("hd-vitality-lash"));
        context.TargetResults = new() { new() { Target = context.Caster, HealingApplied = 4 } };
        Assert.That(SpellVfxPlan.From(context).Single().Family, Is.EqualTo("hd-heal"));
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
    public void AnOrbThatHasCaughtNobodyStandsOnItsOwnSquares()
    {
        var context = Context("aqueous-orb");
        context.AreaResult = new() { Origin = new(4, 6) };
        context.Targets = new();
        var cue = SpellVfxPlan.From(context).Single();
        Assert.That(cue.Placement, Is.EqualTo(SpellVfxPlacement.Area));
        Assert.That(cue.Burst!.Corner, Is.EqualTo(new PF2eVec(5, 7)));
    }

    [Test]
    public void ADefendedSpellThatChoosesNobodyPlaysOnItsCaster()
    {
        var context = Context("lashing-rope");
        context.Targets = new();
        Assert.That(SpellVfxPlan.From(context).Single().Target, Is.SameAs(context.Caster));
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
