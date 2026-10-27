using PF2e.Core;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>
/// The freeplay session owns its map-phase runtime: the party is registered in it on the map, leaves it
/// for a fight and comes back when the fight is resolved. Under strict mode with nothing entered, the
/// map work (start, travel, poison time, drafts, rest, end of run) runs on that runtime alone.
/// </summary>
[TestFixture, NonParallelizable]
public class FreeplayMapRuntimeHostTests
{
    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    [OneTimeSetUp]
    public void LoadPacks() => HostData.EnsureLoaded();

    [Test]
    public void AFreeplayRunUsesTheSessionsMapRuntimeWithNothingEntered()
    {
        var session = new FreeplaySession(new FreeplayProgress(), Rules);
        session.Start(1701);
        Assert.That(EncounterRuntime.Current, Is.Null);
        Assert.That(session.Heroes, Has.Count.EqualTo(4));
        Assert.That(session.Heroes.All(h => EncounterRuntime.Of(h) == session.Exploration), Is.True, "the party is on the map");

        var battle = session.Run.Frontier.First(n => n.Kind == FreeplayNodeKind.Battle);
        Assert.That(session.Travel(battle.Id), Is.True);
        session.ReleasePartyForCombat();
        Assert.That(session.Heroes.All(h => EncounterRuntime.Of(h) == null), Is.True, "a fight takes the party");
        session.ResolveCombat(true);
        Assert.That(session.Heroes.All(h => EncounterRuntime.Of(h) == session.Exploration), Is.True, "the party is back on the map");

        while (session.PrepareDraft() is { } draft)
            session.Choose(draft.Options[0], draft.Options[0] == "minor-magic" ? FreeplayMinorMagic.Default() : null);
        Assert.That(session.Heroes.All(h => EncounterRuntime.Of(h) == session.Exploration), Is.True, "a rebuilt party is seated");
        Assert.That(session.Run.Continue(), Is.True);
        Assert.That(session.Rest(false), Is.True);
        Assert.That(session.Heroes.All(h => h.Health.IsFullHealth), Is.True);

        session.Abandon();
        Assert.That(session.Exploration.World.Registry.All, Is.Empty, "an ended run leaves no one on the map");
        session.Dispose();
        Assert.That(EncounterRuntime.Current, Is.Null);
    }

    [Test]
    public void PoisonTimeOnTheMapRollsOnTheSessionsMapRuntime()
    {
        using var session = new FreeplaySession(new FreeplayProgress(), Rules);
        session.Start(1702);
        var hero = session.Heroes[0];
        var map = session.Exploration;
        map.Random.EnqueueD20(1);
        PoisonAfflictionRules.ExposeAsync(map, null, hero, PoisonCatalog.Create("giant-centipede-venom")).GetAwaiter().GetResult();
        Assert.That(PoisonAfflictionRules.Capture(hero), Is.Not.Empty, "a critical failure on the map runtime's 1");

        map.Random.EnqueueD20(20);
        Assert.That(session.Rest(false), Is.True);
        Assert.That(map.Random.HasD20Overrides, Is.False, "the rest's poison save took the map runtime's 20");
        Assert.That(PoisonAfflictionRules.Capture(hero), Is.Empty);
        Assert.That(EncounterRuntime.Current, Is.Null);
    }
}
