using System.Text.Json;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Afflictions;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>Diseases that last days, over a Freeplay run: they move with travel and rest, survive a save, and can be treated.</summary>
[TestFixture, NonParallelizable]
public class FreeplayDiseaseHostTests
{
    private const string Plague = "putrid-plague", Fever = "ghoul-fever", Weeps = "wretched-weeps";
    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);
    private static readonly Dictionary<string, AfflictionDefinition> diseases = new();

    [OneTimeSetUp]
    public void Load()
    {
        HostData.EnsureLoaded();
        var loader = new PackLoader(HostData.PacksRoot);
        loader.LoadAll();
        diseases[Plague] = CaughtInAFight(loader, "giant-rat", allowed: true)!;
        diseases[Fever] = CaughtInAFight(loader, "ghoul", allowed: true)!;
        diseases[Weeps] = CaughtInAFight(loader, "larval-ofalth", allowed: true)!;
        Assert.That(diseases.Values, Has.None.Null);
        Assert.That(CaughtInAFight(loader, "ghoul", allowed: false), Is.Null, "a mode that keeps no time leaves diseases out");
    }

    /// <summary>The disease a hero has after foes of this kind bite it in a fight; null when it has none.</summary>
    private static AfflictionDefinition? CaughtInAFight(PackLoader loader, string slug, bool allowed)
    {
        var hero = Ungilded.Presets.PresetCharacters.BuildRecruit(1, teamId: 1);
        var definition = loader.Creatures.First(c => CreatureSlug.Normalize(c.CreatureName) == slug);
        var foe = CreatureFactory.Create(definition, 2);
        var session = new CombatSession();
        session.Setup(new() { GridWidth = 8, GridHeight = 8, DiseasesThatLastDays = allowed, Party = { (hero, new PF2e.Vector2Int(2, 2)) }, Enemies = { (foe, new PF2e.Vector2Int(3, 2)) } });
        try
        {
            using var entered = session.Runtime!.Enter();
            session.SetPresenter(_ => Task.CompletedTask);
            session.Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { foe, hero });
            // A 10 hits without a critical that would drop the hero; the save against the disease is a 2.
            session.Runtime.Random.EnqueueD20(slug == "larval-ofalth" ? 10 : 19); session.Runtime.Random.EnqueueD20(2);
            var jaws = foe.CreatureStats.Data.Strikes.ToList().FindIndex(s => s.FollowUps is { Length: > 0 });
            new PF2e.Actions.StrikeAction { CreatureStrikeIndex = jaws }.ExecuteWithResultAsync(foe, hero).GetAwaiter().GetResult();
            return AfflictionRules.Active(hero).FirstOrDefault()?.Definition;
        }
        finally { session.Teardown(); }
    }

    private static FreeplaySession Party(string sick, string disease, DegreeOfSuccess first = DegreeOfSuccess.Failure, int dc = 14)
    {
        var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 3,
            Party = [new() { HeroId = "tharr" }, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
        AfflictionRules.Afflict(session.Exploration, null, Hero(session, sick), diseases[disease], first, dc);
        return session;
    }

    private static PF2eCharacter Hero(FreeplaySession session, string id) => session.Heroes.Single(hero => hero.Id == id);
    private static AfflictionState? Of(FreeplaySession session, string id) => AfflictionRules.Active(Hero(session, id)).SingleOrDefault();

    /// <summary>The die that gives the hero's next disease save this result.</summary>
    private static int Roll(FreeplaySession session, string id, DegreeOfSuccess degree)
    {
        int even = Of(session, id)!.DC - StatsCalculator.CalculateSave(Hero(session, id), SavingThrow.Fortitude);
        return degree switch { DegreeOfSuccess.CriticalFailure => 1, DegreeOfSuccess.Failure => even - 1, DegreeOfSuccess.Success => even, _ => 20 };
    }

    private static readonly JsonSerializerOptions Json = new() { IncludeFields = true };

    private static FreeplaySession Reloaded(FreeplaySession session, Func<string, string>? older = null)
    {
        session.Capture();
        string text = JsonSerializer.Serialize(session.Progress, Json);
        if (older != null) text = older(text);
        return new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(text, Json)!, Rules);
    }

    [Test]
    public void ThreeRestsAreADayAndTheSaveComesOnceEvenAcrossASave()
    {
        using var session = Party("player", Fever);
        Assert.That(session.Rest(false), Is.True);
        Assert.That(Of(session, "player")!.Interval, Is.EqualTo(16 * AfflictionTime.Hour).Within(1), "8 hours are counted once");
        using var loaded = Reloaded(session);
        Assert.That(Of(loaded, "player") is { Stage: 1, DC: 14 } state && Math.Abs(state.Interval - 16 * AfflictionTime.Hour) < 1, Is.True);
        loaded.Rest(false);
        loaded.Exploration.Random.EnqueueD20(Roll(loaded, "player", DegreeOfSuccess.Failure));
        loaded.Rest(false);
        Assert.That(Of(loaded, "player")!.Stage, Is.EqualTo(2));
        Assert.That(loaded.Notice, Is.EqualTo("Rest complete · Player: Ghoul Fever, stage 2").Or.Contains("Ghoul Fever, stage 2"));
        Assert.That(Hero(loaded, "player").Health.IsFullHealth, Is.False, "the fever's damage heals only by half");
        loaded.Rest(true);
    }

    [Test]
    public void ARunSavedBeforeTreatDiseaseStillLoads()
    {
        using var session = Party("player", Plague, DegreeOfSuccess.CriticalFailure);
        using var loaded = Reloaded(session, text =>
        {
            foreach (string field in new[] { "PersistentIn", "UnhealableDamage", "Treated", "TreatmentBonus", "Lowered" })
                text = System.Text.RegularExpressions.Regex.Replace(text, $"\"{field}\":[^,}}]*,?", "");
            return text.Replace(",}", "}").Replace(",level=-1", "");
        });
        Assert.That(Of(loaded, "player") is { Stage: 2, Treated: false, TreatmentBonus: 0 }, Is.True);
        Assert.That(Hero(loaded, "player").Conditions.GetConditionValue(Condition.Sickened), Is.EqualTo(1));
        Assert.That(new PF2e.Actions.RetchAction().CanPerform(Hero(loaded, "player")), Is.False);
    }

    [Test]
    public void TreatDiseaseTakesEightHoursAndHelpsTheNextSave()
    {
        using var session = Party("player", Fever, dc: 22);
        int hours = session.Run.Hours;
        Assert.That(session.TreatDisease("player", "player", Fever), Is.False, "the Player has no toolkit or training");
        session.Exploration.Random.EnqueueD20(20);
        Assert.That(session.TreatDisease("tharr", "player", Fever), Is.True);
        Assert.That(session.Run.Hours - hours, Is.EqualTo(8));
        Assert.That(session.Notice, Does.Contain("to the next save"));
        int bonus = Of(session, "player")!.TreatmentBonus;
        Assert.That(bonus, Is.EqualTo(4));
        Assert.That(session.TreatDisease("tharr", "player", Fever), Is.False, "once before the next save");
        using var loaded = Reloaded(session);
        Assert.That(Of(loaded, "player") is { Treated: true, TreatmentBonus: 4 }, Is.True);
        Assert.That(AfflictionLabels.Hover(Of(loaded, "player")!), Is.EqualTo("Carrier with no ill effect. Next save in 16 h, Fortitude DC 22, +4 from Treat Disease."));
        loaded.Rest(false);
        loaded.Exploration.Random.EnqueueD20(Roll(loaded, "player", DegreeOfSuccess.Success) - bonus);
        loaded.Rest(false);
        Assert.That(Of(loaded, "player"), Is.Null);
        Assert.That(loaded.Notice, Does.Contain("recovered from Ghoul Fever"));
    }

    [Test]
    public void AHeroOutColdWithThePlagueStaysDownThroughARestAndTheRunGoesOn()
    {
        using var session = Party("player", Plague, DegreeOfSuccess.CriticalFailure);
        for (int rest = 0; rest < 2; rest++) session.Rest(false);
        session.Exploration.Random.EnqueueD20(1);
        session.Rest(false);
        var player = Hero(session, "player");
        Assert.That(Of(session, "player")!.Stage, Is.EqualTo(4));
        session.Rest(false);
        Assert.That(player.Conditions.HasCondition(Condition.Unconscious) && !FreeplaySession.CanAct(player), Is.True, "a night's rest doesn't wake the hero");
        session.Run.Potions = 1; player.Health.SetCurrentHP(5);
        Assert.That(session.Drink("player"), Is.False);
        session.Rest(false);
        session.Exploration.Random.EnqueueD20(1);
        session.Rest(false);
        Assert.That(player.Health.IsDead && !session.Run.Defeated, Is.True, "the last stage kills; the others go on");
        Assert.That(session.Notice, Does.Contain("died with Putrid Plague"));
        using var loaded = Reloaded(session);
        Assert.That(Hero(loaded, "player").Health.IsDead, Is.True);
        Assert.That(loaded.Rest(false), Is.True);
    }

    [Test]
    public void ABleedingHeroIsHelpedAndTheNoticeSaysWhatItCost()
    {
        using var session = Party("fenwick", Fever);
        var player = Hero(session, "player");
        using (session.Exploration.Enter()) player.Conditions.ApplyPersistentDamage(new DiceFormula(0, 0, 3), DamageType.Bleed);
        // First aid fails, the bleed deals 3, the hero's own check fails; next round first aid works.
        session.Exploration.Random.EnqueueD20(2, 2, 19, 19);
        session.Rest(false);
        Assert.That(session.Notice, Does.Contain("Aldric lost 3 HP to bleeding, Tharr stopped the bleeding"));
    }

    [Test]
    public void AHeroWhoBleedsFromADiseaseIsTreatedOnceAnHourAndNobodyElseIs()
    {
        using var session = Party("player", Weeps, DegreeOfSuccess.CriticalFailure, dc: 40);
        var player = Hero(session, "player"); var fenwick = Hero(session, "fenwick");
        fenwick.Health.SetCurrentHP(5);
        session.Rest(false);
        TestContext.Out.WriteLine(session.Notice);
        Assert.That(Treatments(session, "Tharr", player.Name), Is.InRange(1, 8), "at most one in each of the eight hours");
        Assert.That(session.Notice, Does.Not.Contain($"treated {fenwick.Name}"), "damage from a fight waits for the player");
    }

    [Test]
    public void AFightsWoundsOnASickHeroGetNoFreeTreatment()
    {
        using var session = Party("player", Fever);
        Hero(session, "player").Health.SetCurrentHP(5);
        session.Rest(false);
        Assert.That(session.Notice, Does.Not.Contain("treated"));
    }

    [Test]
    public void ATreatmentLeavesThePrintedImmunityAndAnHourMustPassFirst()
    {
        using var session = Party("player", Weeps, DegreeOfSuccess.CriticalFailure, dc: 40);
        var player = Hero(session, "player"); var tharr = Hero(session, "tharr");
        player.Health.SetCurrentHP(player.Health.MaxHP - 1);
        Assert.That(session.TreatWounds("tharr", "player", 15), Is.True);
        double left = TemporaryImmunityRules.Capture(player)["treat-wounds"];
        Assert.That(left, Is.EqualTo(50 * 60).Within(1));
        session.Rest(false);
        double after = TemporaryImmunityRules.Capture(player).GetValueOrDefault("treat-wounds");
        Assert.That(after, Is.InRange(0, 50 * 60), "time inside the rest counts against it once");
        Assert.That(TreatWoundsActivity.IsImmune(tharr, player), Is.EqualTo(after > 0));
    }

    [Test]
    public void AHeroBusyWithAnotherTaskTreatsNobody()
    {
        using var session = Party("player", Weeps, DegreeOfSuccess.CriticalFailure, dc: 40);
        Assert.That(session.TreatDisease("tharr", "player", Weeps), Is.True);
        Assert.That(session.Notice, Does.Contain("lost"), "the disease hurt the hero meanwhile");
        Assert.That(Treatments(session, "Tharr", Hero(session, "player").Name), Is.Zero);
    }

    /// <summary>How many times the notice says a hero used Treat Wounds on another while the time passed.</summary>
    private static int Treatments(FreeplaySession session, string healer, string patient)
    {
        var line = System.Text.RegularExpressions.Regex.Match(session.Notice, $@"{healer} treated {patient}(?: (\d+) times)? · [+-]?\d+ HP");
        return !line.Success ? 0 : line.Groups[1].Success ? int.Parse(line.Groups[1].Value) : 1;
    }
}
