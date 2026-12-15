using PF2e.Conditions;
using PF2e.Core;
using Ungilded.Freeplay;
using Ungilded.Rules;

namespace Ungilded.HostTests;

/// <summary>
/// wounded.json: wounded ends "if you are restored to full Hit Points by any means and rest for 10 minutes". The ten
/// minutes of a Treat Wounds are a rest for every hero but the healer.
/// </summary>
[TestFixture, NonParallelizable]
public class IdleRestHostTests
{
    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    /// <summary>Tharr treats the Player at 1 HP for ten minutes (a forced success); Fenwick waits.</summary>
    private static FreeplaySession Camp(out PF2eCharacter healer, out PF2eCharacter patient, out PF2eCharacter idle)
    {
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(1, FreeplayOptions.Class, "healing-hands"), new(6, FreeplayOptions.Class, "magic-hands")] };
        var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 6,
            Party = [build, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
        healer = session.Heroes.Single(hero => hero.Id == "tharr");
        patient = session.Heroes.Single(hero => hero.Id == "player");
        idle = session.Heroes.Single(hero => hero.Id == "fenwick");
        patient.Health.SetCurrentHP(1);
        session.Exploration.Random.EnqueueD20(5); session.Exploration.Random.EnqueueDie(3, 3);
        return session;
    }

    private static void Wound(FreeplaySession session, ICharacter hero)
    {
        using var entered = session.Exploration.Enter();
        hero.Conditions.AddCondition(ConditionDatabase.Instance.Wounded, value: 1);
    }

    private static bool Wounded(ICharacter hero) => hero.Conditions.HasCondition(Condition.Wounded);

    [Test]
    public void AWoundedHeroAtFullHpWhoIsNotTheHealerLosesWounded()
    {
        using var session = Camp(out _, out _, out var idle);
        Wound(session, idle);
        Assert.That(idle.Health.IsFullHealth, Is.True);
        Assert.That(session.TreatWounds("tharr", "player", 15), Is.True);
        Assert.That(Wounded(idle), Is.False, "ten minutes at full HP while the healer works");
    }

    [Test]
    public void AWoundedHealerKeepsWounded()
    {
        using var session = Camp(out var healer, out _, out _);
        Wound(session, healer);
        Assert.That(healer.Health.IsFullHealth, Is.True);
        Assert.That(session.TreatWounds("tharr", "player", 15), Is.True);
        Assert.That(Wounded(healer), Is.True, "the healer spends the ten minutes on Treat Wounds");
    }

    [Test]
    public void AHeroBelowFullHpKeepsWounded()
    {
        using var session = Camp(out _, out _, out var idle);
        Wound(session, idle);
        idle.Health.SetCurrentHP(idle.Health.MaxHP - 1);
        Assert.That(session.TreatWounds("tharr", "player", 15), Is.True);
        Assert.That(Wounded(idle), Is.True);
    }

    [Test]
    public void AHeroHealedToFullDuringTheSpanDidNotRestAtFullHp()
    {
        using var session = Camp(out var healer, out _, out var idle);
        Wound(session, idle);
        idle.Health.SetCurrentHP(idle.Health.MaxHP - 1);
        var resting = IdleRest.Begin(session.Heroes, healer);
        idle.Health.Heal(1);
        using var entered = session.Exploration.Enter();
        Assert.That(IdleRest.End(resting, 20), Is.False);
        Assert.That(Wounded(idle), Is.True, "healed to full during the span, so the rest at full HP was shorter than the span");
        Assert.That(IdleRest.End(IdleRest.Begin(session.Heroes, healer), 9), Is.False, "nine minutes are not a rest that ends wounded");
        Assert.That(IdleRest.End(IdleRest.Begin(session.Heroes, healer), 10), Is.True);
        Assert.That(Wounded(idle), Is.False);
    }
}
