using System.Linq;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using PF2e.AI;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>The spatial rules through the host wiring: Core cover, sight and effect lines on a
/// terrain board, the open stubs on a flat board, flanking from a tile and modifier chip sums.</summary>
public partial class SpatialRulesSpike : SpikeBase
{
    protected override Task RunSpikeAsync(DataManager data)
    {
        CheckTerrainBoard();
        CheckFlatBoard();
        return Task.CompletedTask;
    }

    private static EngineEncounterScope Scope(BattleGrid grid)
        => new(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);

    private static PF2eCharacter Place(EngineEncounterScope scope, BattleGrid grid, PF2eCharacter c, int team, int x, int y)
    {
        c.TeamId = team;
        grid.PlaceCreature(c, new PF2eVec(x, y));
        scope.Registry.Register(c);
        return c;
    }

    private static PF2eCharacter Rat() => PrologueBestiary.Create(PrologueBestiary.SewerRatId);

    private void CheckTerrainBoard()
    {
        var grid = BattleGrid.CreateFlat(10, 6);
        var wall = grid.GetTile(new PF2eVec(4, 0));
        wall.CornerHeights = TileCornerHeights.Flat(8);
        wall.Inaccessible = wall.ProvidesCover = true;
        var pillar = grid.GetTile(new PF2eVec(4, 4));
        pillar.CornerHeights = TileCornerHeights.Flat(4);
        pillar.ProvidesCover = true;

        using var scope = Scope(grid);
        using var entered = scope.Runtime.Enter();
        var player = Place(scope, grid, PrologueCast.BuildPlayer(), 1, 1, 0);
        var walled = Place(scope, grid, Rat(), 2, 7, 0);
        var friend = Place(scope, grid, PrologueCast.BuildFriend(), 1, 5, 2);
        var flanked = Place(scope, grid, Rat(), 2, 6, 2);
        var shooter = Place(scope, grid, Rat(), 2, 1, 4);
        var screened = Place(scope, grid, Rat(), 1, 7, 4);
        var core = new GridSpatialRules(grid);

        Check("terrain board wires the Core rules", GridSpatialRules.HasSpatialFeatures(grid));
        Check("a wall gives standard cover and blocks sight and effect",
            CoverHelper.GetPositionalCover(player, walled) == CoverLevel.Standard
            && !CoverHelper.HasLineOfSight(player, walled)
            && !CoverHelper.HasLineOfEffect(player.GridPosition, walled.GridPosition)
            && CoverHelper.HasLineOfEffect(new PF2eVec(1, 1), new PF2eVec(7, 1)));
        Check("a standable pillar gives standard cover and leaves sight and effect open",
            CoverHelper.GetPositionalCover(shooter, screened) == CoverLevel.Standard
            && CoverHelper.HasLineOfSight(shooter, screened)
            && CoverHelper.HasLineOfEffect(shooter.GridPosition, screened.GridPosition));
        var besidePillar = new PF2eVec(5, 4);
        Check("the tile beside the pillar is terrain cover",
            CoverHelper.GetTileCover(besidePillar, screened, shooter) == CoverLevel.Standard
            && !CoverHelper.IsAdjacentToTerrainCover(screened));

        var everyone = new ICharacter[] { player, walled, friend, flanked, shooter, screened };
        bool parity = everyone.All(a => everyone.Where(b => b != a).All(b =>
            CoverHelper.GetPositionalCover(a, b) == core.GetPositionalCover(a, b)
            && CoverHelper.HasLineOfSight(a, b) == core.HasLineOfSight(a, b)
            && CoverHelper.HasLineOfEffect(a.GridPosition, b.GridPosition) == core.HasLineOfEffect(a.GridPosition, b.GridPosition)));
        Check("every wired query equals GridSpatialRules for all 30 pairs", parity);

        CheckFlank(scope, player, flanked);
        CheckBreakdown(player, walled, expectCover: CoverLevel.Standard);
    }

    private void CheckFlatBoard()
    {
        var grid = BattleGrid.CreateFlat(8, 5);
        using var scope = Scope(grid);
        using var entered = scope.Runtime.Enter();
        var player = Place(scope, grid, PrologueCast.BuildPlayer(), 1, 0, 2);
        var friend = Place(scope, grid, PrologueCast.BuildFriend(), 1, 3, 2);
        var rat = Place(scope, grid, Rat(), 2, 4, 2);
        var behind = Place(scope, grid, Rat(), 2, 0, 0);
        var screened = Place(scope, grid, Rat(), 2, 4, 0);
        var blocker = Place(scope, grid, Rat(), 2, 2, 0);

        Check("flat board keeps the open stubs", !GridSpatialRules.HasSpatialFeatures(grid));
        Check("flat board stubs: no creature cover, open sight and effect",
            CoverHelper.GetPositionalCover(behind, screened) == CoverLevel.None
            && CoverHelper.GetTileCover(screened.GridPosition, screened, behind) == CoverLevel.None
            && CoverHelper.HasLineOfSight(player, rat) && CoverHelper.HasLineOfEffect(player.GridPosition, rat.GridPosition)
            && !CoverHelper.IsAdjacentToTerrainCover(friend));
        Check("GridSpatialRules on the same flat board gives lesser cover behind a creature",
            new GridSpatialRules(grid).GetPositionalCover(behind, screened) == CoverLevel.Lesser
            && blocker.Health.IsAlive);

        CheckFlank(scope, player, rat);
        CheckBreakdown(player, rat, expectCover: CoverLevel.None);
    }

    /// <summary>The target stands one tile east of an ally. One tile east of the target flanks with a
    /// one-tile reach; two tiles east does not.</summary>
    private void CheckFlank(EngineEncounterScope scope, ICharacter actor, ICharacter target)
    {
        var opposite = new PF2eVec(target.GridPosition.x + 1, target.GridPosition.y);
        var tooFar = new PF2eVec(target.GridPosition.x + 2, target.GridPosition.y);
        Check($"flank from {opposite} counts and from {tooFar} does not (rules, AI query)",
            FlankingRules.WouldFlankFrom(target, actor, opposite, actor.TileWidth)
            && !FlankingRules.WouldFlankFrom(target, actor, tooFar, actor.TileWidth)
            && scope.CombatQueries.WouldFlankFrom(opposite, actor.TileWidth, target, actor)
            && !scope.CombatQueries.WouldFlankFrom(tooFar, actor.TileWidth, target, actor));
        var threat = new ReactiveStrikeThreat { Creature = target, Position = target.GridPosition, TileWidth = 1, ReachTiles = 1 };
        Check("reactive-strike danger counts the threat in reach only",
            scope.CombatQueries.ScoreReactiveStrikeDanger(opposite, 1, new() { threat }, 1f) == RegistryCombatQueries.ThreatWeight
            && scope.CombatQueries.ScoreReactiveStrikeDanger(tooFar, 1, new() { threat }, 1f) == 0f);
    }

    /// <summary>Chips sum to the engine's totals; cover joins the defence as one circumstance chip.</summary>
    private void CheckBreakdown(ICharacter attacker, ICharacter target, CoverLevel expectCover)
    {
        var db = ConditionDatabase.Instance;
        target.Conditions.AddCondition(db.Frightened, value: 2);
        target.Conditions.AddCondition(db.Clumsy, value: 1);
        attacker.Conditions.AddCondition(db.Frightened, value: 1);
        var context = ModifierContext.Attack(attacker, AttackType.Melee, ModifierBreakdown.DistanceFeet(attacker, target));
        int defense = ModifierBreakdown.Applied(target, StatType.AC, context).Sum(c => c.Value);
        int roll = ModifierBreakdown.Applied(attacker, StatType.MeleeAttack, ModifierContext.General()).Sum(c => c.Value);
        Check($"AC chips sum to the stack total ({defense})", defense == target.Modifiers.GetModifierTotal(StatType.AC, context));
        Check($"attack chips sum to the stack total ({roll})",
            roll == attacker.Modifiers.GetModifierTotal(StatType.MeleeAttack, ModifierContext.General()));

        var data = CombatPreviewCalculator.CalculateAttackPreview(attacker, target);
        var defenseChips = ModifierBreakdown.FromEngine(target, data.DefenseModifiers);
        var cover = defenseChips.Where(c => c.Label.EndsWith(" cover")).ToList();
        Check($"attack breakdown shows {expectCover} cover",
            expectCover == CoverLevel.None ? cover.Count == 0
                : cover.Count == 1 && cover[0].Value == CoverHelper.GetACBonus(expectCover) && cover[0].Label == $"{expectCover} cover");
        Check("the status penalties keep only the worst",
            defenseChips.Count(c => c.Label.StartsWith("Frightened") || c.Label.StartsWith("Clumsy")) == 1);
    }
}
