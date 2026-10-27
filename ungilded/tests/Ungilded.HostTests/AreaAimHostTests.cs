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
            Assert.That(plan.Tiles, Does.Contain(new PF2eVec(2, 4)), "a burst may be centred on the caster's own square");
            Assert.That(plan.Tiles, Does.Not.Contain(new PF2eVec(WallX, 4)), "no origin inside the wall");
            Assert.That(plan.Tiles, Does.Not.Contain(new PF2eVec(7, 4)), "no origin behind the wall");
            Assert.That(template, Does.Contain(new PF2eVec(4, 4)));
            Assert.That(template, Does.Not.Contain(new PF2eVec(6, 4)), "the burst does not reach past the wall");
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
        var wave = SpellCatalog.Create("elemental-annihilation-wave");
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
