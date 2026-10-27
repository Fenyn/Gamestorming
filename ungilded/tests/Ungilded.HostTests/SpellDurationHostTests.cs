using PF2e.Core;
using PF2e.Grid;
using PF2e.Spellcasting.Effects;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Freeplay;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>A spell effect longer than 1 minute outlasts the encounter and then loses exploration time.</summary>
[TestFixture, NonParallelizable]
public class SpellDurationHostTests
{
    private static readonly FreeplayRules Rules = new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    [SetUp]
    public void Load() => HostData.EnsureLoaded();

    [TearDown]
    public void ResetCarryover() => SpellDurations.Reset();

    private static SpellEffectDefinition OneHour(string id) => new()
    {
        Id = id, Name = id, Duration = SpellEffectDuration.Hours, DurationValue = 1,
    };

    private static void Fight(ICharacter hero, string mapKey)
    {
        var grid = BattleGrid.CreateFlat(8, 8);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 2);
        grid.PlaceCreature(hero, new PF2eVec(1, 1));
        grid.PlaceCreature(rat, new PF2eVec(5, 5));
        scope.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { hero, rat });
        SpellDurations.OnEncounterStart(scope.Turns, scope.Runtime, mapKey);
        scope.Turns.EndEncounter();
        grid.RemoveCreature(hero);
    }

    [Test]
    public void AnHourLongEffectSurvivesTheEncounterAndEndsAfterAnHour()
    {
        var hero = PrologueCast.BuildPlayer();
        SpellEffects.Apply(OneHour("test-hour"), hero, hero, 1, "test-hour");

        Fight(hero, "test/board");
        Assert.That(SpellEffects.Has(hero, "test-hour"), Is.True, "carried over");

        SpellDurations.AdvanceTime(new[] { hero }, TimeSpan.FromMinutes(59));
        Assert.That(SpellEffects.Has(hero, "test-hour"), Is.True, "59 minutes left 1");

        SpellDurations.AdvanceTime(new[] { hero }, TimeSpan.FromMinutes(1));
        Assert.That(SpellEffects.Has(hero, "test-hour"), Is.False, "expired after 1 hour");
    }

    [Test]
    public void FreeplayTravelTakesTheTimeOffCarriedEffects()
    {
        var session = new FreeplaySession(new FreeplayProgress(), Rules);
        session.Start(1701);
        var hero = session.Heroes[0];
        SpellEffects.Apply(OneHour("test-travel"), hero, hero, 1, "test-travel");

        var node = session.Run.Frontier.First(n => n.Kind == FreeplayNodeKind.Battle);
        Fight(hero, session.Run.MapKey(node));
        Assert.That(SpellEffects.Has(hero, "test-travel"), Is.True, "carried over");

        Assert.That(session.Travel(node.Id), Is.True);
        Assert.That(SpellEffects.Has(hero, "test-travel"), Is.False, $"{node.Hours} h of travel");
    }
}
