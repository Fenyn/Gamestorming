using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.StrikeMods;
using Ungilded.Combat;
using Ungilded.Content;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>Area aiming in the host: burst origins and templates respect walls; Grease's object form aims at creatures with an item.</summary>
[TestFixture]
public class AreaAimHostTests
{
    private const int WallX = 5;

    [SetUp]
    public void Load() => HostData.EnsureLoaded();

    private static BattleGrid WalledGrid()
    {
        var grid = BattleGrid.CreateFlat(12, 9);
        for (int y = 0; y < 9; y++)
        {
            var tile = grid.GetTile(new PF2eVec(WallX, y));
            tile.CornerHeights = TileCornerHeights.Flat(8);
            tile.Inaccessible = true;
            tile.ProvidesCover = true;
        }
        return grid;
    }

    private static void LendSorcererSlots(PF2eCharacter c)
    {
        c.Spellcasting ??= new Spellcasting(c, c.Stats);
        c.Spellcasting.Sources.Add(new SpellcastingSource
        {
            SourceName = "Lent", Tradition = SpellcastingTradition.Arcane, CastingType = SpellcastingType.Spontaneous,
            KnowledgeType = SpellKnowledgeType.Repertoire, SpellcastingAbility = AbilityScore.Charisma,
            ProgressionFormula = SpellProgressionFormula.Sorcerer,
        });
        c.Spellcasting.InitializeSlots();
    }

    [Test]
    public void SpoutsWaterBurstOffersOnlyCornersOfBodiesOfWater()
    {
        var grid = BattleGrid.CreateFlat(12, 9);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var caster = PrologueCast.BuildPlayer();
        grid.PlaceCreature(caster, new PF2eVec(2, 4));
        scope.Registry.Register(caster);
        var water = grid.GetTile(new PF2eVec(5, 4));
        water.Water = true; water.BodyOfWater = true;
        grid.GetTile(new PF2eVec(3, 4)).Water = true;
        var spout = SpellCatalog.Create("spout");
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, id => id == "spout" ? spout : null);
        var cube = executor.GetSpellTargets(caster, "spout", 0);
        var burst = executor.GetSpellTargets(caster, "spout", 1);
        Assert.Multiple(() =>
        {
            Assert.That(cube.Tiles, Does.Contain(new PF2eVec(3, 4)), "the cube remains legal on dry ground or puddles");
            Assert.That(burst.Tiles, Is.EquivalentTo(new[] { new PF2eVec(5, 4), new PF2eVec(5, 5), new PF2eVec(6, 4), new PF2eVec(6, 5) }));
            Assert.That(executor.SpellAimsAtCorner(caster, "spout", 1), Is.True);
        });
    }

    [Test]
    public void BurstOriginsAndTheTemplateStopAtAWall()
    {
        var grid = WalledGrid();
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var caster = PrologueCast.BuildPlayer();
        grid.PlaceCreature(caster, new PF2eVec(2, 4));
        scope.Registry.Register(caster);
        var mudPit = SpellCatalog.Create("mud-pit");
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, id => id == "mud-pit" ? mudPit : null);

        var plan = executor.GetSpellTargets(caster, "mud-pit", -1);
        var template = executor.GetAreaTemplateTiles(caster, "mud-pit", new PF2eVec(3, 4));

        Assert.Multiple(() =>
        {
            Assert.That(plan.Kind, Is.EqualTo(TargetingKind.AreaAim));
            Assert.That(plan.Tiles, Does.Contain(new PF2eVec(4, 4)));
            Assert.That(plan.Tiles, Does.Contain(new PF2eVec(2, 4)), "a burst may start at a corner of the caster's own square");
            Assert.That(plan.Tiles, Does.Contain(new PF2eVec(WallX, 4)), "a corner on the wall's near face");
            Assert.That(plan.Tiles, Does.Not.Contain(new PF2eVec(WallX + 1, 4)), "no corner on the wall's far face");
            Assert.That(plan.Tiles, Does.Not.Contain(new PF2eVec(7, 4)), "no corner behind the wall");
            Assert.That(template, Does.Contain(new PF2eVec(4, 4)));
            Assert.That(template, Does.Not.Contain(new PF2eVec(6, 4)), "the burst does not reach past the wall");
        });
    }

    [Test]
    public void ABurstAimsAtACornerAndPreviewsCoresTemplate()
    {
        var grid = BattleGrid.CreateFlat(12, 12);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var caster = PrologueCast.BuildPlayer();
        grid.PlaceCreature(caster, new PF2eVec(1, 1));
        scope.Registry.Register(caster);
        var mudPit = SpellCatalog.Create("mud-pit");
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, id => id == "mud-pit" ? mudPit : null);

        var template = executor.GetAreaTemplateTiles(caster, "mud-pit", new PF2eVec(6, 6));

        Assert.Multiple(() =>
        {
            Assert.That(executor.SpellAimsAtCorner(caster, "mud-pit"), Is.True);
            Assert.That(template, Is.EquivalentTo(PF2e.Utilities.AreaCalculator.GetBurstTiles(new PF2eVec(6, 6), 3)));
            Assert.That(template, Has.Count.EqualTo(24), "a 15-foot burst is 24 squares");
            Assert.That(template.Max(t => t.x) - template.Min(t => t.x) + 1, Is.EqualTo(6), "6 squares across, not 7");
        });
    }

    [Test]
    public void ALineFollowsThePointersExactPoint()
    {
        var grid = BattleGrid.CreateFlat(20, 12);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var caster = PrologueCast.BuildPlayer();
        grid.PlaceCreature(caster, new PF2eVec(2, 2));
        scope.Registry.Register(caster);
        var line = new SpellCastAction
        {
            SpellId = "test-line", ActionName = "Test Line", ActionCostCount = 2, RequiresAreaTarget = true, TargetMode = TargetMode.Enemies,
            Area = new AreaDefinition { Type = AreaType.Line, SizeInFeet = 60 },
            Spell = new SpellDefinition { SpellLevel = 0, DefenseType = SpellDefenseType.BasicSave, SaveType = SavingThrow.Reflex },
        };
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, id => id == "test-line" ? line : null);
        var square = new PF2eVec(14, 5);
        var low = new PF2e.Vector2(14.9f, 5.9f);
        var high = new PF2e.Vector2(14.1f, 5.1f);

        var atLow = executor.GetAreaTemplateTiles(caster, "test-line", square, -1, low);
        var atHigh = executor.GetAreaTemplateTiles(caster, "test-line", square, -1, high);

        Assert.Multiple(() =>
        {
            Assert.That(executor.SpellAimsAtPoint(caster, "test-line"), Is.True);
            Assert.That(atLow, Is.Not.EquivalentTo(atHigh), "two points in one square aim two lines");
            Assert.That(atLow, Is.EquivalentTo(PF2e.Utilities.AreaCalculator.GetAreaTiles(caster.GridPosition, low, line.Area, caster.TileWidth)));
            Assert.That(atLow, Does.Not.Contain(caster.GridPosition));
        });
    }

    [Test]
    public void GreasesObjectFormAimsAtACreatureThatHoldsAnItem()
    {
        var grid = BattleGrid.CreateFlat(10, 5);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var caster = PrologueCast.BuildPlayer();
        var foe = PrologueCast.BuildPlayer(teamId: 2);
        foe.Name = "Rival";
        grid.PlaceCreature(caster, new PF2eVec(1, 2));
        grid.PlaceCreature(foe, new PF2eVec(4, 2));
        scope.Registry.Register(caster);
        scope.Registry.Register(foe);
        caster.Actions!.RefillActions();
        LendSorcererSlots(caster);
        var grease = SpellCatalog.Create("grease");
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, id => id == "grease" ? grease : null);
        int objectIndex = grease.Spell.CostVariants.FindIndex(v => v.Label == "Object");
        int areaIndex = grease.Spell.CostVariants.FindIndex(v => v.Label == "Area");

        var plan = executor.GetSpellTargets(caster, "grease", objectIndex);
        var choices = ((IItemTargetSpell)grease).ItemChoices(caster, foe);

        Assert.Multiple(() =>
        {
            Assert.That(plan.Kind, Is.EqualTo(TargetingKind.SingleAny));
            Assert.That(plan.Tiles, Does.Contain(foe.GridPosition));
            Assert.That(choices.Select(i => i.ItemName), Is.EqualTo(new[] { foe.Equipment.MainHandWeapon!.ItemName, "Steel Shield" }),
                "the longsword and the held steel shield; scale mail is over Bulk 1");
            Assert.That(executor.GetSpellTargets(caster, "grease", areaIndex).Kind, Is.EqualTo(TargetingKind.SquaresAim));
        });
    }

    [Test]
    public void ASelfCentredConeVariantIsAimedLikeAnyCone()
    {
        var grid = BattleGrid.CreateFlat(12, 9);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var caster = PrologueCast.BuildPlayer();
        grid.PlaceCreature(caster, new PF2eVec(6, 4));
        scope.Registry.Register(caster);
        var wave = new SpellCastAction
        {
            SpellId = "cone-variant", ActionName = "Cone variant", ActionCostCount = 1, TargetMode = TargetMode.Any,
            Spell = new SpellDefinition
            {
                SpellLevel = 1, DefenseType = SpellDefenseType.BasicSave, SaveType = SavingThrow.Reflex, DamageType = DamageType.Fire,
                CostVariants = new()
                {
                    new SpellCostVariant { ActionCost = 1, IsAreaEffect = true, IsSelfCentered = true, TargetMode = TargetMode.Any,
                        DamageFormula = new DiceFormula(1, 6, 0), Area = new AreaDefinition { Type = AreaType.Cone, SizeInFeet = 15 } },
                },
            },
        };
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, id => id == wave.SpellId ? wave : null);

        var plan = executor.GetSpellTargets(caster, wave.SpellId, 0);
        var west = executor.GetAreaTemplateTiles(caster, wave.SpellId, new PF2eVec(4, 4), 0);

        Assert.Multiple(() =>
        {
            Assert.That(wave.Spell.CostVariants[0].IsSelfCentered, Is.True);
            Assert.That(plan.Kind, Is.EqualTo(TargetingKind.AreaAim), "the cone needs a direction");
            Assert.That(plan.Tiles, Does.Contain(new PF2eVec(4, 4)));
            Assert.That(west, Is.Not.Empty);
            Assert.That(west.All(t => t.x < 6), Is.True, "a cone aimed west covers only squares west of the caster");
        });
    }
}
