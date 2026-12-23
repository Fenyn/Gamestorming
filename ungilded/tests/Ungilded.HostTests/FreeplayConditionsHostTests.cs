using PF2e.Conditions;
using PF2e.Core;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>
/// Freeplay keeps the conditions a won fight leaves that last beyond it, through Core's end-of-encounter cleanup
/// (<c>ConditionTracker.EndEncounterConditions</c>), and the nightly rest ends what RAW's daily rest ends
/// (<c>RestResolver.ApplyDailyRest</c>). The house rule in <c>FreeplaySession.DownedAllies.cs</c> gets a downed hero up
/// at 1 HP once no foe stands, with its other conditions kept.
/// </summary>
[TestFixture, NonParallelizable]
public class FreeplayConditionsHostTests
{
    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static ConditionDatabase Db => ConditionDatabase.Instance;

    /// <summary>Tharr, the Player and Fenwick win a fight; <paramref name="fight"/> gives them what the fight left, and
    /// <paramref name="dice"/> queues the map's dice before the fight resolves.</summary>
    private static FreeplaySession Won(Action<PF2eCharacter, PF2eCharacter, PF2eCharacter> fight, params int[] dice)
    {
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(1, FreeplayOptions.Class, "healing-hands"), new(6, FreeplayOptions.Class, "magic-hands")] };
        var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 6,
            Party = [build, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
        session.Run.Current = new(99, FreeplayNodeKind.Battle, 1, "forest", "");
        using (session.Exploration.Enter())
            fight(Hero(session, "tharr"), Hero(session, "player"), Hero(session, "fenwick"));
        if (dice.Length > 0) session.Exploration.Random.EnqueueD20(dice);
        session.ReleasePartyForCombat();
        session.ResolveCombat(true);
        return session;
    }

    private static PF2eCharacter Hero(FreeplaySession session, string id) => session.Heroes.Single(hero => hero.Id == id);

    private static int Value(ICharacter hero, ConditionDefinition definition) => hero.Conditions.GetConditionValue(definition);

    private static void PassRounds(FreeplaySession session, int rounds)
    {
        using var entered = session.Exploration.Enter();
        PF2e.Utilities.ConditionTime.PassRounds(session.Heroes, rounds);
    }

    [Test]
    public void FrightenedRunsDownAsTimePassesAfterTheFight()
    {
        // Fenwick, a wizard: the fighters' Bravery would lower the frightened they gain.
        using var session = Won((_, _, fenwick) => fenwick.Conditions.AddCondition(Db.Frightened, 2));
        var fenwick = Hero(session, "fenwick");
        Assert.That(Value(fenwick, Db.Frightened), Is.EqualTo(2), "frightened outlasts the fight");
        PassRounds(session, 1);
        Assert.That(Value(fenwick, Db.Frightened), Is.EqualTo(1));
        PassRounds(session, 1);
        Assert.That(Value(fenwick, Db.Frightened), Is.Zero);
    }

    [Test]
    public void PersistentBleedTicksThroughCampTimeUntilItsFlatCheck()
    {
        using var session = Won((_, _, fenwick) => fenwick.Conditions.ApplyPersistentDamage(new PF2e.Data.DiceFormula(0, 0, 1), PF2e.Data.DamageType.Bleed));
        var fenwick = Hero(session, "fenwick");
        Assert.That(fenwick.Conditions.HasCondition(Condition.PersistentDamage), Is.True, "the bleed outlasts the fight");
        Hero(session, "player").Health.SetCurrentHP(1);
        int before = fenwick.Health.CurrentHP;
        // Two rounds: Tharr's first aid fails (2), the flat check fails (1), then first aid fails and the check ends the bleed (20). Then Treat Wounds.
        session.Exploration.Random.EnqueueD20(2, 1, 2, 20, 5); session.Exploration.Random.EnqueueDie(3, 3);
        Assert.That(session.TreatWounds("tharr", "player", 15), Is.True);
        Assert.That(fenwick.Conditions.HasCondition(Condition.PersistentDamage), Is.False, "the flat check ended it");
        Assert.That(fenwick.Health.CurrentHP, Is.EqualTo(before - 2), "1 bleed in each of the two rounds");
    }

    [Test]
    public void ProneStaysIntoTheNextFight()
    {
        using var session = Won((_, player, _) => player.Conditions.AddCondition(Db.Prone));
        var player = Hero(session, "player");
        Assert.That(player.Conditions.HasCondition(Condition.Prone), Is.True, "prone lasts until the hero Stands");
        session.ReleasePartyForCombat();
        var fight = new Ungilded.Combat.CombatSession();
        fight.Setup(new() { GridWidth = 8, GridHeight = 8, Party = { (player, new PF2e.Vector2Int(2, 2)) },
            Enemies = { (Ungilded.Presets.PresetCharacters.BuildRecruit(1, teamId: 2), new PF2e.Vector2Int(6, 6)) } });
        try
        {
            Assert.That(player.Conditions.HasCondition(Condition.Prone), Is.True, "the next fight starts with the hero prone");
            Assert.That(fight.PlayerActions.GetSkillEntries(player).Any(entry => entry.ActionId == "stand"), Is.True);
        }
        finally { fight.Teardown(); }
    }

    [Test]
    public void DrainedStaysUntilTheNightsRestLowersIt()
    {
        using var session = Won((_, player, _) => player.Conditions.AddCondition(Db.Drained, 2));
        var player = Hero(session, "player");
        Assert.That(Value(player, Db.Drained), Is.EqualTo(2), "drained outlasts the fight");
        Assert.That(session.Rest(false), Is.True);
        Assert.That(Value(player, Db.Drained), Is.EqualTo(1), "a full night's rest lowers drained by 1");
    }

    [Test]
    public void WoundedStaysUntilTheTenMinuteRestOrTreatWounds()
    {
        using var session = Won((_, player, fenwick) =>
        {
            player.Conditions.AddCondition(Db.Wounded, 1);
            fenwick.Conditions.AddCondition(Db.Wounded, 1);
            player.Health.SetCurrentHP(1);
        });
        var player = Hero(session, "player");
        var fenwick = Hero(session, "fenwick");
        Assert.That(Value(player, Db.Wounded), Is.EqualTo(1));
        Assert.That(Value(fenwick, Db.Wounded), Is.EqualTo(1), "wounded outlasts the fight");

        session.Exploration.Random.EnqueueD20(5); session.Exploration.Random.EnqueueDie(3, 3);
        Assert.That(session.TreatWounds("tharr", "player", 15), Is.True);
        Assert.That(Value(player, Db.Wounded), Is.Zero, "a successful Treat Wounds ends it");
        Assert.That(Value(fenwick, Db.Wounded), Is.Zero, "ten minutes at full HP while Tharr works end it");
    }

    private static void Bleed(PF2eCharacter hero, int hp, int bleed)
    {
        hero.Health.SetCurrentHP(hp);
        hero.Conditions.ApplyPersistentDamage(new PF2e.Data.DiceFormula(0, 0, bleed), PF2e.Data.DamageType.Bleed);
    }

    private static void DropToZero(PF2eCharacter hero)
        => hero.Health.TakeDamage(new PF2e.Data.DamageResult { TotalDamage = hero.Health.CurrentHP, DamageType = PF2e.Data.DamageType.Slashing });

    /// <summary>Ten minutes of Treat Wounds on the Player, while Tharr's frightened shows whether time runs on.</summary>
    private static void TenMinutes(FreeplaySession session)
    {
        var player = Hero(session, "player");
        player.Health.SetCurrentHP(player.Health.MaxHP - 1);
        session.TreatWounds("tharr", "player", 15);
    }

    private static bool FallProne(ICharacter hero)
    {
        var unconscious = hero.Conditions.GetAllConditions().Where(c => c.Definition.Condition == Condition.Unconscious)
            .Select(c => c.InstanceId).ToHashSet();
        return hero.Conditions.GetAllConditions().Any(c => c.Definition.Condition == Condition.Prone
            && c.ParentConditionId is { } parent && unconscious.Contains(parent));
    }

    /// <summary>Travel to the next node: the span passes as condition time.</summary>
    private static void Travel(FreeplaySession session)
    {
        Assert.That(session.Continue(), Is.True);
        Assert.That(session.Travel(session.Run.Frontier[0].Id), Is.True);
    }

    /// <summary>The rescue after a won fight: dying, unconscious, the fall's prone and persistent damage end, HP is 1,
    /// losing dying raises wounded by 1, and the other conditions stay. A hero who stood keeps its persistent damage.</summary>
    [Test]
    public void AfterAWonFightADyingHeroGetsUpAtOneHitPoint()
    {
        using var session = Won((tharr, _, fenwick) =>
        {
            fenwick.Conditions.AddCondition(Db.Wounded, 1);
            fenwick.Conditions.AddCondition(Db.Frightened, 2);
            fenwick.Conditions.AddCondition(Db.Drained, 1);
            Bleed(fenwick, fenwick.Health.CurrentHP, 2);
            DropToZero(fenwick);
            Assert.That(fenwick.Conditions.GetConditionValue(Db.Dying), Is.EqualTo(2));
            Assert.That(FallProne(fenwick), Is.True);
            tharr.Conditions.ApplyPersistentDamage(new PF2e.Data.DiceFormula(0, 0, 1), PF2e.Data.DamageType.Bleed);
        });
        var fenwick = Hero(session, "fenwick");
        Assert.That(fenwick.Health.CurrentHP, Is.EqualTo(1), "1 HP, not full HP");
        Assert.That(fenwick.Conditions.HasCondition(Condition.Dying), Is.False);
        Assert.That(fenwick.Conditions.HasCondition(Condition.Unconscious), Is.False);
        Assert.That(fenwick.Conditions.HasCondition(Condition.Prone), Is.False, "the prone of the fall ends");
        Assert.That(fenwick.Conditions.HasCondition(Condition.PersistentDamage), Is.False, "the rescuers end the bleed");
        Assert.That(Value(fenwick, Db.Wounded), Is.EqualTo(2), "losing dying raises wounded by 1");
        Assert.That(Value(fenwick, Db.Frightened), Is.EqualTo(2), "frightened stays");
        Assert.That(Value(fenwick, Db.Drained), Is.EqualTo(1), "drained stays");
        Assert.That(Hero(session, "tharr").Conditions.HasCondition(Condition.PersistentDamage), Is.True,
            "a hero who stood keeps its persistent damage");
        Assert.That(session.Run.Defeated, Is.False);
    }

    [Test]
    public void AfterAWonFightAHeroAtZeroWhoIsNotDyingGetsUpWithNoWoundedChange()
    {
        using var session = Won((_, player, _) =>
        {
            player.Conditions.AddCondition(Db.Prone);
            DropToZero(player);
            player.Health.DyingSystem.Stabilize();
            Assert.That(Value(player, Db.Wounded), Is.EqualTo(1));
        });
        var player = Hero(session, "player");
        Assert.That(player.Health.CurrentHP, Is.EqualTo(1));
        Assert.That(player.Conditions.HasCondition(Condition.Unconscious), Is.False);
        Assert.That(Value(player, Db.Wounded), Is.EqualTo(1), "no dying was lost, so wounded stays as it was");
        Assert.That(player.Conditions.HasCondition(Condition.Prone), Is.True, "the prone from before the fall stays");
        Assert.That(FallProne(player), Is.False);
    }

    /// <summary>The board played the party's rounds out (every hero and foe down); the survivors get up at 1 HP and the
    /// fight is a win.</summary>
    [Test]
    public void AfterAWonFightWithEveryHeroDownTheSurvivorsGetUpAtOneHitPoint()
    {
        using var session = Won((tharr, player, fenwick) =>
        {
            foreach (var hero in new[] { tharr, player }) { DropToZero(hero); hero.Health.DyingSystem.Stabilize(); }
            fenwick.Conditions.AddCondition(Db.Wounded, 3);
            DropToZero(fenwick);
        });
        Assert.That(session.Run.Defeated, Is.False);
        Assert.That(session.Run.Wins, Is.EqualTo(1));
        Assert.That(Hero(session, "fenwick").Health.IsDead, Is.True);
        foreach (var id in new[] { "tharr", "player" })
        {
            var hero = Hero(session, id);
            Assert.That(hero.Health.CurrentHP, Is.EqualTo(1), id);
            Assert.That(hero.Conditions.HasCondition(Condition.Unconscious), Is.False, id);
            Assert.That(Value(hero, Db.Wounded), Is.EqualTo(1), $"{id}: wounded as the recovery checks left it");
        }
    }

    [Test]
    public void ALostFightLosesTheRun()
    {
        using var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 6,
            Party = [new() { HeroId = "tharr" }, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
        session.Run.Current = new(99, FreeplayNodeKind.Battle, 1, "forest", "");
        session.ReleasePartyForCombat();
        session.ResolveCombat(false);
        Assert.That(session.Run.Defeated, Is.True);
    }

    /// <summary>The next attempt of the others to stop a bleed fails, so the bleed lands.</summary>
    private static void FirstAidFails(FreeplaySession session) => session.Exploration.Random.EnqueueD20(2);

    [Test]
    public void AHeroWhoBleedsOutBetweenFightsIsRescuedAndTimeRunsOn()
    {
        using var session = Won((tharr, _, fenwick) => { tharr.Conditions.AddCondition(Db.Frightened, 3); Bleed(fenwick, 2, 3); });
        var tharr = Hero(session, "tharr");
        var fenwick = Hero(session, "fenwick");
        Assert.That(Value(tharr, Db.Frightened), Is.GreaterThan(1), "frightened outlasts the fight");

        FirstAidFails(session);
        TenMinutes(session);

        Assert.That(fenwick.Health.CurrentHP, Is.EqualTo(1), "rescued at 1 HP");
        Assert.That(fenwick.Conditions.HasCondition(Condition.Dying), Is.False);
        Assert.That(fenwick.Conditions.HasCondition(Condition.PersistentDamage), Is.False);
        Assert.That(Value(fenwick, Db.Wounded), Is.EqualTo(1));
        Assert.That(Value(tharr, Db.Frightened), Is.Zero, "the rest of the ten minutes passed");
        Assert.That(session.Run.Defeated, Is.False);
    }

    [Test]
    public void ADownDuringTravelIsRescuedWhenAnotherHeroStands()
    {
        using var session = Won((_, _, fenwick) => Bleed(fenwick, 2, 3));
        var fenwick = Hero(session, "fenwick");

        FirstAidFails(session);
        Travel(session);

        Assert.That(fenwick.Health.CurrentHP, Is.EqualTo(1));
        Assert.That(fenwick.Conditions.HasCondition(Condition.Dying), Is.False);
        Assert.That(fenwick.Conditions.HasCondition(Condition.Unconscious), Is.False);
        Assert.That(Value(fenwick, Db.Wounded), Is.EqualTo(1));
        Assert.That(session.Run.Defeated, Is.False);
    }

    [Test]
    public void AnAlreadyDyingHeroIsRescuedWhenTimePasses()
    {
        using var session = Won((tharr, _, _) => tharr.Conditions.AddCondition(Db.Frightened, 3));
        var tharr = Hero(session, "tharr");
        var fenwick = Hero(session, "fenwick");
        using (session.Exploration.Enter()) DropToZero(fenwick);
        Assert.That(fenwick.Conditions.HasCondition(Condition.Dying), Is.True);

        TenMinutes(session);

        Assert.That(fenwick.Conditions.HasCondition(Condition.Dying), Is.False);
        Assert.That(fenwick.Health.CurrentHP, Is.EqualTo(1));
        Assert.That(Value(tharr, Db.Frightened), Is.Zero);
    }

    /// <summary>A rescued hero that keeps going down (here a lasting source puts the bleed back each time it is
    /// rescued): each down raises wounded, the fourth drop to 0 HP is dying 4, the hero dies, and travel ends.</summary>
    [Test]
    public void TheTravelLoopEndsWhenARescuedHeroKeepsGoingDown()
    {
        using var session = Won((_, _, fenwick) => Bleed(fenwick, 2, 3));
        var fenwick = Hero(session, "fenwick");
        int rescues = 0;
        fenwick.Health.OnHealthChanged += (hp, _) =>
        {
            if (hp != 1 || fenwick.Health.IsDead) return;
            rescues++;
            FirstAidFails(session);
            fenwick.Conditions.ApplyPersistentDamage(new PF2e.Data.DiceFormula(0, 0, 3), PF2e.Data.DamageType.Bleed);
        };

        FirstAidFails(session);
        Travel(session);

        Assert.That(rescues, Is.EqualTo(3), "rescued at wounded 0, 1 and 2");
        Assert.That(fenwick.Health.IsDead, Is.True, "wounded 3 makes the next drop dying 4");
        Assert.That(Hero(session, "tharr").Health.IsDead, Is.False);
        Assert.That(session.Run.Defeated, Is.False);
    }

    /// <summary>Every hero goes down in one round of travel: Core plays the party's rounds with recovery checks
    /// (<c>ConditionTimeOptions.RecoveryChecks</c>), the dead stay dead and the survivors get up at 1 HP.</summary>
    [Test]
    public void EveryHeroDownDuringTravelPlaysOutTheRecoveryChecks()
    {
        using var session = Won((tharr, player, fenwick) => { Bleed(tharr, 1, 1); Bleed(player, 1, 1); Bleed(fenwick, 1, 1); });
        // Round 1: first aid fails (2) while a hero stands, each bleed drops its hero to dying 1, and each flat check (20) ends it. Then the party's rounds:
        // Tharr 20 (stable), the Player 1 (dying 3), Fenwick 20 (stable); next round the Player rolls 1 and dies.
        session.Exploration.Random.EnqueueD20(2, 20, 2, 20, 20, 20, 1, 20, 1);

        Travel(session);

        Assert.That(Hero(session, "player").Health.IsDead, Is.True);
        foreach (var id in new[] { "tharr", "fenwick" })
        {
            var hero = Hero(session, id);
            Assert.That(hero.Health.CurrentHP, Is.EqualTo(1), id);
            Assert.That(hero.Conditions.HasCondition(Condition.Unconscious), Is.False, id);
            Assert.That(Value(hero, Db.Wounded), Is.EqualTo(1), id);
        }
        Assert.That(session.Run.Defeated, Is.False);
    }

    [Test]
    public void EveryHeroDyingDuringTravelLosesTheRun()
    {
        using var session = Won((tharr, player, fenwick) => { Bleed(tharr, 1, 1); Bleed(player, 1, 1); Bleed(fenwick, 1, 1); });
        session.Exploration.Random.EnqueueD20(2, 20, 2, 20, 20, 1, 1, 1, 1, 1, 1);

        Travel(session);

        Assert.That(session.Heroes.All(hero => hero.Health.IsDead), Is.True);
        Assert.That(session.Run.Defeated, Is.True);
    }

    /// <summary>A save taken as a fight ends holds a downed hero at 0 HP. The load brings it back as saved, with no new
    /// drop to 0 HP (which would add dying, and at wounded 3 kill it), and the rescue then gets it up.</summary>
    [Test]
    public void ADownedHeroSavedAsTheFightEndsLoadsAsSavedAndIsRescued()
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-downed-{Guid.NewGuid():N}.json");
        try
        {
            using var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 6,
                Party = [new() { HeroId = "tharr" }, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
            session.Run.Current = new(99, FreeplayNodeKind.Battle, 1, "forest", "");
            var fenwick = Hero(session, "fenwick");
            using (session.Exploration.Enter())
            {
                fenwick.Conditions.AddCondition(Db.Wounded, 2);
                DropToZero(fenwick);
                fenwick.Health.DyingSystem.Stabilize();
            }
            session.Capture();
            var store = new FreeplaySave(path);
            store.Write(session.Progress);

            using var resumed = new FreeplaySession(store.Load(), Rules);
            var loaded = Hero(resumed, "fenwick");
            Assert.That(loaded.Health.IsDead, Is.False);
            Assert.That(loaded.Health.CurrentHP, Is.Zero);
            Assert.That(loaded.Conditions.HasCondition(Condition.Dying), Is.False, "the load adds no dying");
            Assert.That(Value(loaded, Db.Wounded), Is.EqualTo(3));

            resumed.ReleasePartyForCombat();
            resumed.ResolveCombat(true);
            Assert.That(loaded.Health.CurrentHP, Is.EqualTo(1));
            Assert.That(Value(loaded, Db.Wounded), Is.EqualTo(3));
            Assert.That(loaded.Conditions.HasCondition(Condition.Unconscious), Is.False);
        }
        finally { File.Delete(path); }
    }

    /// <summary>A hero who dies stays dead after a won fight (wounded 3, so the drop to 0 HP brings dying 4) and between
    /// fights (a bleed tick of massive damage). The rest of the span still passes.</summary>
    [Test]
    public void AHeroWhoDiesStaysDeadInAFightAndBetweenFights()
    {
        using var fight = Won((_, _, fenwick) => { fenwick.Conditions.AddCondition(Db.Wounded, 3); DropToZero(fenwick); });
        using var travel = Won((tharr, _, fenwick) =>
        {
            tharr.Conditions.AddCondition(Db.Frightened, 3);
            Bleed(fenwick, 2, 2 * fenwick.Health.MaxHP);
        });
        FirstAidFails(travel);
        TenMinutes(travel);

        foreach (var fenwick in new[] { Hero(fight, "fenwick"), Hero(travel, "fenwick") })
        {
            Assert.That(fenwick.Health.IsDead, Is.True);
            Assert.That(fenwick.Health.CurrentHP, Is.Zero, "the rescue does not raise the dead");
        }
        Assert.That(Value(Hero(travel, "tharr"), Db.Frightened), Is.Zero, "the rest of the ten minutes passed");
        Assert.That(fight.Run.Defeated || travel.Run.Defeated, Is.False);
    }

    private static FreeplaySession FenwickDied()
        => Won((_, _, fenwick) => { fenwick.Conditions.AddCondition(Db.Wounded, 3); DropToZero(fenwick); });

    [Test]
    public void ADeadHeroStaysDeadThroughALevelUpRebuild()
    {
        using var session = FenwickDied();
        session.Run.Level++;
        session.Rebuild();
        var fenwick = Hero(session, "fenwick");
        Assert.That(fenwick.Health.IsDead, Is.True);
        Assert.That(fenwick.Health.CurrentHP, Is.Zero);
        Assert.That(Hero(session, "tharr").Health.IsDead, Is.False);
    }

    /// <param name="oldSave">Strip the death fields, as a save from before they existed.</param>
    [TestCase(false, true)]
    [TestCase(true, false)]
    public void ADeadHeroStaysDeadThroughASaveAndLoad(bool oldSave, bool deadAfterLoad)
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-death-{Guid.NewGuid():N}.json");
        try
        {
            using var session = FenwickDied();
            var store = new FreeplaySave(path);
            store.Write(session.Progress);
            if (oldSave)
            {
                var json = System.Text.Json.Nodes.JsonNode.Parse(File.ReadAllText(path))!;
                var saved = json["Run"]!["Resources"]!["fenwick"]!.AsObject();
                saved.Remove("IsDead");
                saved["Lasting"]!["IsDead"] = false;
                File.WriteAllText(path, json.ToJsonString());
            }
            using var resumed = new FreeplaySession(store.Load(), Rules);
            Assert.That(Hero(resumed, "fenwick").Health.IsDead, Is.EqualTo(deadAfterLoad));
            Assert.That(Hero(resumed, "tharr").Health.IsDead, Is.False);
        }
        finally { File.Delete(path); }
    }

    /// <summary>The kept conditions of the party: frightened 2, a 1d4+1 bleed, prone, sickened 1 and clumsy 1 for 7
    /// rounds.</summary>
    private static void AssertKept(FreeplaySession session, string when)
    {
        var tharr = Hero(session, "tharr");
        var player = Hero(session, "player");
        var fenwick = Hero(session, "fenwick");
        Assert.That(Value(fenwick, Db.Frightened), Is.EqualTo(2), $"frightened, {when}");
        Assert.That(player.Conditions.HasCondition(Condition.Prone), Is.True, $"prone, {when}");
        Assert.That(Value(player, Db.Sickened), Is.EqualTo(1), $"sickened, {when}");
        var clumsy = fenwick.Conditions.GetCondition(Db.Clumsy);
        Assert.That((clumsy?.Value, clumsy?.DurationType, clumsy?.Duration), Is.EqualTo(((int?)1, (DurationType?)DurationType.Rounds, (int?)7)),
            $"clumsy and its timer, {when}");
        var bleed = tharr.Conditions.FindPersistentDamage(PF2e.Data.DamageType.Bleed);
        Assert.That(bleed?.PersistentDamage?.DamageDice?.ToString(), Is.EqualTo(new PF2e.Data.DiceFormula(1, 4, 1).ToString()),
            $"the bleed's type and dice, {when}");
    }

    [Test]
    public void KeptConditionsSurviveARebuildAndASaveAndLoad()
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-kept-{Guid.NewGuid():N}.json");
        try
        {
            using var session = Won((tharr, player, fenwick) =>
            {
                fenwick.Conditions.AddCondition(Db.Frightened, 2);
                fenwick.Conditions.AddCondition(Db.Clumsy, 1, 7, durationTypeOverride: DurationType.Rounds);
                tharr.Conditions.ApplyPersistentDamage(new PF2e.Data.DiceFormula(1, 4, 1), PF2e.Data.DamageType.Bleed);
                player.Conditions.AddCondition(Db.Prone);
                player.Conditions.AddCondition(Db.Sickened, 1);
            });
            AssertKept(session, "after the fight");
            session.Capture();
            session.Rebuild();
            AssertKept(session, "after a rebuild");

            var store = new FreeplaySave(path);
            store.Write(session.Progress);
            using var resumed = new FreeplaySession(store.Load(), Rules);
            AssertKept(resumed, "after a save and load");

            // The bleed ticks as itself: 1d4 rolls 3, +1, so 4 bleed; its flat check (1) keeps it.
            var tharr = Hero(resumed, "tharr");
            int hp = tharr.Health.CurrentHP;
            resumed.Exploration.Random.EnqueueDie(3);
            resumed.Exploration.Random.EnqueueD20(1);
            PassRounds(resumed, 1);
            Assert.That(tharr.Health.CurrentHP, Is.EqualTo(hp - 4));
            Assert.That(tharr.Conditions.FindPersistentDamage(PF2e.Data.DamageType.Bleed), Is.Not.Null);
            Assert.That(Value(Hero(resumed, "fenwick"), Db.Frightened), Is.EqualTo(1), "frightened drops at the end of the turn");
        }
        finally { File.Delete(path); }
    }

    /// <summary>A sleeping hero cannot act (unconscious.json "You can't act"), so it rescues no one: the dying heroes
    /// roll their recovery checks first. Then Fenwick, up at 1 HP, shakes the sleeper awake.</summary>
    [Test]
    public void ASleepingHeroIsNoRescuerAndTheHeroWhoGotUpWakesIt()
    {
        // Round 1: the Player rolls 1 (dying 3), Fenwick 20 (stable). Round 2: the Player rolls 1 and dies.
        using var session = Won((tharr, player, fenwick) =>
        {
            tharr.Conditions.AddCondition(Db.Unconscious);
            DropToZero(player);
            DropToZero(fenwick);
        }, 1, 20, 1);

        Assert.That(Hero(session, "player").Health.IsDead, Is.True, "no rescue before the recovery checks");
        var fenwick = Hero(session, "fenwick");
        Assert.That(fenwick.Health.CurrentHP, Is.EqualTo(1));
        Assert.That(Value(fenwick, Db.Wounded), Is.EqualTo(1));
        var tharr = Hero(session, "tharr");
        Assert.That(tharr.Conditions.HasCondition(Condition.Unconscious), Is.False, "Fenwick, who can act, woke him");
        Assert.That(tharr.Health.IsFullHealth, Is.True);
        Assert.That(session.Run.Defeated, Is.False);
    }

    /// <summary>A hero asleep with HP (Sleep heightened: no time limit) and no one able to wake it sleeps until the
    /// night's rest wakes it.</summary>
    [Test]
    public void ASleeperWithNoOneToWakeItWakesAfterTheNightsRest()
    {
        using var session = Won((tharr, player, fenwick) =>
        {
            tharr.Conditions.AddCondition(Db.Unconscious);
            foreach (var hero in new[] { player, fenwick }) { hero.Conditions.AddCondition(Db.Wounded, 3); DropToZero(hero); }
        });
        var tharr = Hero(session, "tharr");
        Assert.That(tharr.Conditions.HasCondition(Condition.Unconscious), Is.True, "no one can wake him");
        Assert.That(session.Run.Defeated, Is.False);

        Assert.That(session.Rest(false), Is.True);

        Assert.That(tharr.Conditions.HasCondition(Condition.Unconscious), Is.False, "the night's rest woke him");
    }

    /// <summary>A spell's enfeebled and a foe's drained keep the rank and DC a counteract check reads through a save and
    /// load, with the foe gone.</summary>
    [Test]
    public void CounteractTargetsReadTheSameAfterASaveAndLoad()
    {
        string path = Path.Combine(Path.GetTempPath(), $"freeplay-counteract-{Guid.NewGuid():N}.json");
        try
        {
            var foe = Ungilded.Presets.PresetCharacters.BuildRecruit(7, teamId: 2);
            using var session = Won((tharr, _, fenwick) =>
            {
                fenwick.Conditions.AddCondition(Db.GetCondition(Condition.Enfeebled), 2, 10, foe, dc: 18, sourceRank: 1, sourceDC: 18,
                    durationTypeOverride: DurationType.Rounds);
                tharr.Conditions.AddCondition(Db.Drained, 1, source: foe);
            });
            string Targets(FreeplaySession s) => string.Join(" | ", s.Heroes.SelectMany(hero =>
                PF2e.Spellcasting.Counteract.CounteractQuery.OnCreature(hero)
                    .Select(t => $"{hero.Id} {string.Join(",", t.Conditions)} rank {t.Rank} DC {t.DC} magical {t.Magical}")));
            string before;
            using (session.Exploration.Enter()) before = Targets(session);
            Assert.That(before, Does.Contain("Enfeebled rank 1 DC 18 magical True"));
            Assert.That(before, Does.Contain("Drained rank 4"));

            var store = new FreeplaySave(path);
            store.Write(session.Progress);
            using var resumed = new FreeplaySession(store.Load(), Rules);
            using (resumed.Exploration.Enter())
                Assert.That(Targets(resumed), Is.EqualTo(before));
        }
        finally { File.Delete(path); }
    }

    /// <summary>A won fight leaves a paralyzed hero, a dead hero and a dying hero: no one can rescue, so Core plays the
    /// dying hero's rounds until the paralysis runs out (2 rounds), then the paralyzed hero rescues it.</summary>
    [Test]
    public void AfterAWonFightWithNoOneAbleToRescueTheRoundsRunUntilAHeroCanAct()
    {
        int checks = 0;
        using var session = Won((tharr, player, fenwick) =>
        {
            tharr.Conditions.AddCondition(Db.GetCondition(Condition.Paralyzed), duration: 2, durationTypeOverride: DurationType.Rounds);
            player.Conditions.AddCondition(Db.Wounded, 3);
            DropToZero(player);
            DropToZero(fenwick);
            fenwick.Health.DyingSystem.OnRecoveryCheck += _ => checks++;
        }, 5, 5);

        var fenwick = Hero(session, "fenwick");
        Assert.That(checks, Is.EqualTo(2), "two recovery checks while Tharr was paralyzed");
        Assert.That(PF2e.Utilities.FlankingRules.CanAct(Hero(session, "tharr")), Is.True);
        Assert.That(fenwick.Health.CurrentHP, Is.EqualTo(1), "then Tharr rescued him");
        Assert.That(fenwick.Conditions.HasCondition(Condition.Dying), Is.False);
        Assert.That(Value(fenwick, Db.Wounded), Is.EqualTo(1));
        Assert.That(session.Run.Defeated, Is.False);
    }

    /// <summary>The healer alone critically fails Treat Wounds on itself and drops: with no one to rescue it, its rounds
    /// play out, it stabilizes and gets up at 1 HP. It is never left dying on the map.</summary>
    [Test]
    public void AHeroWhoDropsAloneOnTheMapIsNeverLeftDying()
    {
        using var session = Won((_, player, fenwick) =>
        {
            foreach (var hero in new[] { player, fenwick }) { hero.Conditions.AddCondition(Db.Wounded, 3); DropToZero(hero); }
        });
        var tharr = Hero(session, "tharr");
        tharr.Health.SetCurrentHP(2);
        // The Medicine check rolls 1 (critical failure, 8 damage); the recovery check rolls 20.
        session.Exploration.Random.EnqueueD20(1, 20); session.Exploration.Random.EnqueueDie(8, 8, 8);

        session.TreatWounds("tharr", "tharr", 15, magicHands: false);

        Assert.That(tharr.Health.CurrentHP, Is.EqualTo(1));
        Assert.That(tharr.Conditions.HasCondition(Condition.Dying), Is.False);
        Assert.That(tharr.Conditions.HasCondition(Condition.Unconscious), Is.False);
        Assert.That(Value(tharr, Db.Wounded), Is.EqualTo(1));
        Assert.That(session.Run.Defeated, Is.False);
    }

    /// <summary>unconscious.json "You can't act"; paralyzed likewise. A hero who can't act drinks no potion, treats no
    /// one and casts no exploration spell.</summary>
    [Test]
    public void AHeroWhoCannotActTakesNoMapAction()
    {
        using var session = Won((tharr, player, fenwick) =>
        {
            foreach (var hero in new[] { tharr, fenwick })
                hero.Conditions.AddCondition(Db.GetCondition(Condition.Paralyzed), duration: 10, durationTypeOverride: DurationType.Rounds);
            player.Health.SetCurrentHP(player.Health.MaxHP - 5);
        });
        session.Run.Potions = 1;
        Assert.That(session.Drink("player"), Is.True, "the Player can act");
        Hero(session, "fenwick").Health.SetCurrentHP(Hero(session, "fenwick").Health.MaxHP - 5);
        session.Run.Potions = 1;
        Assert.That(session.Drink("fenwick"), Is.False, "paralyzed");
        Assert.That(session.TreatWounds("tharr", "fenwick", 15), Is.False, "a paralyzed healer");
        Assert.That(session.Continue(), Is.True);
        Assert.That(session.ExplorationOptions("fenwick"), Is.Empty, "a paralyzed caster");
        Assert.That(FreeplaySession.CanAct(Hero(session, "player")), Is.True);
    }
}
