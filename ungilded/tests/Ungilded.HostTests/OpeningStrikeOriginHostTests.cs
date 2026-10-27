using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// The Sudden Charge forecast reads the square the host charges to, not the square the hero stands on, and
/// matches the Strike the charge makes from there. The forecast does not move the hero.
/// </summary>
[TestFixture]
public class OpeningStrikeOriginHostTests
{
    [OneTimeSetUp]
    public void LoadPacks() => HostData.EnsureLoaded();

    [Test]
    public async Task SuddenChargeForecast_ShowsTheFlankFromTheChargeSquare()
    {
        var grid = BattleGrid.CreateFlat(10, 5);
        // Only (5,2) next to the rat is open, so the charge square is known and it flanks with the ally.
        foreach (var blocked in new PF2eVec[] { new(5, 1), new(5, 3), new(6, 1), new(6, 3), new(7, 1), new(7, 3) })
            grid.GetTile(blocked).Inaccessible = true;
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var hero = PrologueCast.BuildPlayer();
        var rat = PrologueCast.BuildFriend(teamId: 2);
        var ally = PrologueCast.BuildFriend(teamId: 1);
        grid.PlaceCreature(hero, new PF2eVec(1, 2));
        grid.PlaceCreature(rat, new PF2eVec(6, 2));
        grid.PlaceCreature(ally, new PF2eVec(7, 2));
        foreach (var unit in new[] { hero, rat, ally }) scope.Registry.Register(unit);
        rat.Health.GrantTempHP(1000);
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get);
        hero.Actions.RefillActions();

        var forecast = executor.GetAbilityTargetPreview(hero, "sudden-charge", rat.GridPosition);
        Assert.That(forecast, Is.Not.Null);
        Assert.That(forecast!.Deciding?.Ledger.Side, Is.EqualTo(RollSide.Attack), "an opening Strike forecasts the Strike");
        var chips = forecast.Deciding!.Ledger.Mods.Select(m => m.Label).ToList();
        Assert.That(chips.Any(l => l.StartsWith("Off-guard (Flanking")), Is.True, string.Join(", ", chips));
        Assert.That(hero.GridPosition, Is.EqualTo(new PF2eVec(1, 2)), "the forecast does not move the hero");
        Assert.That(grid.GetGroundOccupant(new PF2eVec(1, 2)), Is.SameAs(hero));

        StrikeContext? strike = null;
        void Record(StrikeStatEvent e) => strike ??= e.Context;
        StrikeResolver.OnStrikeResolved += Record;
        try
        {
            scope.Runtime.Random.EnqueueD20(8);
            Assert.That(await executor.ExecuteSuddenCharge(hero, rat), Is.EqualTo(ActionExecutionResult.Completed));
        }
        finally { StrikeResolver.OnStrikeResolved -= Record; }
        Assert.That(hero.GridPosition, Is.EqualTo(new PF2eVec(5, 2)));
        Assert.That(strike, Is.Not.Null);
        Assert.That(chips.Count, Is.EqualTo(strike!.AttackBreakdown.Count + strike.DefenseBreakdown.Count),
            string.Join(", ", chips) + " | " + string.Join(", ", strike.AttackBreakdown.Concat(strike.DefenseBreakdown).Select(m => m.Source)));
        Assert.That(forecast.Deciding.RollBonus, Is.EqualTo(strike.EffectiveBonus));
    }
}
