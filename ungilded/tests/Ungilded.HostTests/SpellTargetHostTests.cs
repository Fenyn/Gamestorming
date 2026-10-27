using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.StrikeMods;
using Ungilded.Combat;
using Ungilded.Content;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>Targeted spells in the host: no creature behind a wall is lit, and Skip on an item prompt cancels the cast.</summary>
[TestFixture]
public class SpellTargetHostTests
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

    private static PF2eCharacter Place(EngineEncounterScope scope, BattleGrid grid, PF2eCharacter c, int x, int y)
    {
        grid.PlaceCreature(c, new PF2eVec(x, y));
        scope.Registry.Register(c);
        return c;
    }

    [Test]
    public void ATargetedSpellLightsNoCreatureBehindAWall()
    {
        var grid = WalledGrid();
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        var caster = Place(scope, grid, PrologueCast.BuildPlayer(), 2, 4);
        var open = Place(scope, grid, PrologueCast.BuildPlayer(teamId: 2), 4, 4);
        var hidden = Place(scope, grid, PrologueCast.BuildPlayer(teamId: 2), 7, 4);
        open.Name = "Open";
        hidden.Name = "Hidden";
        var arc = SpellCatalog.Create("electric-arc");
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, id => id == "electric-arc" ? arc : null);

        var plan = executor.GetSpellTargets(caster, "electric-arc", -1);

        Assert.Multiple(() =>
        {
            Assert.That(plan.Tiles, Does.Contain(open.GridPosition));
            Assert.That(plan.Tiles, Does.Not.Contain(hidden.GridPosition), "the wall blocks line of effect");
        });
    }

    [Test]
    public async Task SkippingGreasesItemPromptCancelsTheCastAndSpendsNothing()
    {
        var grid = BattleGrid.CreateFlat(10, 5);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var caster = Place(scope, grid, PrologueCast.BuildPlayer(), 1, 2);
        var foe = Place(scope, grid, PrologueCast.BuildPlayer(teamId: 2), 4, 2);
        caster.Actions!.RefillActions();
        LendSorcererSlots(caster);
        var grease = SpellCatalog.Create("grease");
        if (((IItemTargetSpell)grease).ItemChoices(caster, foe).Count < 2)
            Assert.That(foe.Equipment.DrawOffHand(new WeaponInstance(new WeaponDefinition
                { ItemId = "dagger", ItemName = "Dagger", Bulk = 0.1f, DamageDice = new DiceFormula(1, 4, 0) })), Is.True);
        var runner = new BattleRunner(scope.Runtime);
        var executor = new PlayerActionExecutor(runner, grid, id => id == "grease" ? grease : null);
        int objectIndex = grease.Spell.CostVariants.FindIndex(v => v.Label == "Object");
        int slots = caster.Spellcasting.GetCurrentSlots(1);
        Func<ICharacter, ICharacter, string, IReadOnlyList<ItemInstance>, Task<ItemInstance>> skip = (_, _, _, _) => Task.FromResult<ItemInstance>(null!);
        scope.Runtime.Choices.ItemRequested += skip;
        try
        {
            var result = await executor.ExecuteCast(caster, "grease", objectIndex, foe.GridPosition);

            Assert.Multiple(() =>
            {
                Assert.That(result, Is.EqualTo(ActionExecutionResult.Rejected));
                Assert.That(caster.Spellcasting.GetCurrentSlots(1), Is.EqualTo(slots));
                Assert.That(caster.Actions.TotalActionsRemaining, Is.EqualTo(3));
                Assert.That(PF2e.Spellcasting.Effects.SpellEffects.On(foe).Any(e => e.IsActive), Is.False);
            });
        }
        finally { scope.Runtime.Choices.ItemRequested -= skip; }
    }
}
