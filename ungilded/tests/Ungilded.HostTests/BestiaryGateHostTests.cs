using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Knowledge;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// Forecasts show an enemy's values only for the journal fields its species has revealed, and the
/// freeplay monster manual is its own journal, saved with freeplay progress.
/// </summary>
[TestFixture, NonParallelizable]
public class BestiaryGateHostTests
{
    private const string Hidden = BestiaryGate.Hidden;

    [OneTimeSetUp]
    public void LoadPacks() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly BattleGrid Grid = BattleGrid.CreateFlat(9, 5);
        public readonly EngineEncounterScope Scope;
        public readonly PlayerActionExecutor Executor;
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Rat;

        public Board(PF2eCharacter hero, MonsterJournal? journal, PF2eVec heroAt, PF2eVec ratAt, PF2eVec? allyAt = null)
        {
            Scope = new EngineEncounterScope(Grid, _ => false, _ => Task.FromResult(false), (_, _) => null, knowledge: journal);
            Hero = hero;
            Rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 2);
            Grid.PlaceCreature(Hero, heroAt);
            Grid.PlaceCreature(Rat, ratAt);
            Scope.Registry.Register(Hero);
            Scope.Registry.Register(Rat);
            if (allyAt is { } at)
            {
                var ally = PrologueCast.BuildFriend(teamId: 1);
                Grid.PlaceCreature(ally, at);
                Scope.Registry.Register(ally);
            }
            Executor = new PlayerActionExecutor(new BattleRunner(Scope.Runtime), Grid, PresetSpells.Get);
            Hero.Actions.RefillActions();
        }

        public Forecast Preview(string id)
            => Executor.GetAbilityTargetPreview(Hero, id, Rat.GridPosition)
               ?? throw new AssertionException($"no {id} forecast");

        public void Dispose() => Scope.Dispose();
    }

    private static MonsterJournal Journal(params CreatureKnowledgeField[] fields)
    {
        var journal = new MonsterJournal();
        journal.MarkEncountered(PrologueBestiary.SewerRatId, "Sewer Rat");
        foreach (var field in fields)
            journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success, forced: new[] { field });
        return journal;
    }

    /// <summary>The prologue player, trained in Deception so Feint is offered.</summary>
    private static PF2eCharacter Player()
    {
        var hero = PrologueCast.BuildPlayer();
        hero.Skills.SetProficiency(Skill.Deception, ProficiencyLevel.Trained);
        return hero;
    }

    /// <summary>The defence the row names, as the card prints it: "17", or "?" while masked.</summary>
    private static string Defence(RollStep? step) => step?.DefenceText.Split(' ').Last() ?? "";

    /// <summary>The row's chance as the card prints it: "45%", or "?" while masked.</summary>
    private static string Chance(RollStep? step) => step == null ? "" : step.Chance is { } c ? ForecastText.Percent(c) : Hidden;

    private static RollStep? Roll(Forecast view, string label) => view.Rolls.FirstOrDefault(r => r.Label == label);

    private static string Describe(Forecast view)
        => string.Join(" | ", view.Rolls.Select(r => $"{r.Label} {r.DefenceText} {Chance(r)}"));

    [TestCase("feint", CreatureKnowledgeField.Perception)]
    [TestCase("demoralize", CreatureKnowledgeField.WillSave)]
    [TestCase("trip", CreatureKnowledgeField.RefSave)]
    public void SkillCheck_ShowsTheDcOnlyOnceItsFieldIsKnown(string id, CreatureKnowledgeField field)
    {
        using (var board = new Board(Player(), Journal(), new PF2eVec(1, 2), new PF2eVec(2, 2)))
        {
            var masked = board.Preview(id);
            Assert.That(Defence(masked.Deciding), Is.EqualTo(Hidden), Describe(masked));
            Assert.That(Chance(masked.Deciding), Is.EqualTo(Hidden), Describe(masked));
            Assert.That(masked.Deciding!.Bands, Is.Null, Describe(masked));
        }
        using (var board = new Board(Player(), Journal(field), new PF2eVec(1, 2), new PF2eVec(2, 2)))
        {
            var shown = board.Preview(id);
            Assert.That(Describe(shown), Does.Not.Contain(Hidden), Describe(shown));
            Assert.That(Chance(shown.Deciding), Does.EndWith("%"), Describe(shown));
            Assert.That(shown.Deciding!.Bands!.Total, Is.EqualTo(100f).Within(0.01f), Describe(shown));
        }
    }

    [Test]
    public void SkillCheck_AnotherFieldDoesNotUnmaskIt()
    {
        using var board = new Board(Player(), Journal(CreatureKnowledgeField.AC, CreatureKnowledgeField.WillSave),
            new PF2eVec(1, 2), new PF2eVec(2, 2));
        var feint = board.Preview("feint");
        Assert.That(Defence(feint.Deciding), Is.EqualTo(Hidden), Describe(feint));
    }

    [Test]
    public void SkillCheck_WithoutAJournalShowsEverything()
    {
        using var board = new Board(Player(), null, new PF2eVec(1, 2), new PF2eVec(2, 2));
        var feint = board.Preview("feint");
        Assert.That(Describe(feint), Does.Not.Contain(Hidden));
    }

    private static PF2eCharacter Rogue()
    {
        var hero = PrologueCast.BuildPlayer();
        hero.Skills.SetProficiency(Skill.Stealth, ProficiencyLevel.Trained);
        hero.Features.GrantFeature(RogueFeatCatalog.Create("underhanded-assault"));
        return hero;
    }

    private static Forecast UnderhandedAssault(MonsterJournal journal)
    {
        using var board = new Board(Rogue(), journal, new PF2eVec(0, 2), new PF2eVec(3, 2), new PF2eVec(4, 2));
        using var entered = board.Scope.Runtime.Enter();
        var spatial = board.Scope.Runtime.Spatial;
        var previous = spatial.GetTileCover;
        spatial.GetTileCover = (_, _, _) => CoverLevel.Standard;
        try { return board.Preview("underhanded-assault"); }
        finally { spatial.GetTileCover = previous; StealthRules.Reveal(board.Hero); }
    }

    [Test]
    public void UnderhandedAssault_SneakNeedsPerceptionAndTheStrikeNeedsAc()
    {
        var masked = UnderhandedAssault(Journal());
        Assert.That(Chance(Roll(masked, "Sneak")), Is.EqualTo(Hidden), Describe(masked));
        Assert.That(Defence(Roll(masked, "Sneak")), Is.EqualTo(Hidden), Describe(masked));
        Assert.That(Defence(masked.Deciding), Is.EqualTo(Hidden), Describe(masked));
        Assert.That(Chance(masked.Deciding), Is.EqualTo(Hidden), Describe(masked));

        // The Strike's chance waits on the Sneak, so it stays masked until both are known; its hover shows the
        // chance once the Sneak succeeds as soon as the AC is known.
        var acOnly = UnderhandedAssault(Journal(CreatureKnowledgeField.AC));
        Assert.That(Chance(Roll(acOnly, "Sneak")), Is.EqualTo(Hidden), Describe(acOnly));
        Assert.That(Defence(acOnly.Deciding), Does.Not.Contain(Hidden), Describe(acOnly));
        Assert.That(acOnly.Deciding!.Ledger.Bands, Is.Not.Null, Describe(acOnly));

        var known = UnderhandedAssault(Journal(CreatureKnowledgeField.AC, CreatureKnowledgeField.Perception));
        Assert.That(Chance(Roll(known, "Sneak")), Does.EndWith("%"), Describe(known));
        Assert.That(Describe(known), Does.Not.Contain(Hidden), Describe(known));
        var sneak = Roll(known, "Sneak")!.Chance!.Value;
        var ifSneak = known.Deciding!.Ledger.Gate!.ConditionalChance!.Value;
        Assert.That(known.Deciding.Chance!.Value, Is.EqualTo(sneak * ifSneak / 100f).Within(0.01f), Describe(known));
    }

    [Test]
    public void Gate_AlliesAndUngatedRunsShowEveryField()
    {
        var journal = Journal();
        var foe = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 2);
        var ally = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 1);
        var hero = PrologueCast.BuildPlayer();
        foreach (var field in new[] { CreatureKnowledgeField.AC, CreatureKnowledgeField.Perception,
                     CreatureKnowledgeField.Weaknesses, CreatureKnowledgeField.Resistances, CreatureKnowledgeField.FortSave })
        {
            Assert.That(BestiaryGate.Known(journal, foe, field), Is.False, field.ToString());
            Assert.That(BestiaryGate.Known(journal, ally, field), Is.True, field.ToString());
            Assert.That(BestiaryGate.Known(journal, hero, field), Is.True, field.ToString());
            Assert.That(BestiaryGate.Known(null, foe, field), Is.True, field.ToString());
        }
        journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success, forced: new[] { CreatureKnowledgeField.Weaknesses });
        Assert.That(BestiaryGate.Known(journal, foe, CreatureKnowledgeField.Weaknesses), Is.True);
        Assert.That(BestiaryGate.Known(journal, foe, CreatureKnowledgeField.Resistances), Is.False);
    }

    [Test]
    public void Journal_RevealsPerceptionAfterTheSaves()
    {
        var journal = new MonsterJournal();
        var order = new List<CreatureKnowledgeField>();
        for (int i = 0; i < MonsterJournal.TotalFields; i++)
            order.AddRange(journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success));
        Assert.That(order.IndexOf(CreatureKnowledgeField.Perception), Is.EqualTo(order.IndexOf(CreatureKnowledgeField.WillSave) + 1));
        Assert.That(journal.IsComplete(PrologueBestiary.SewerRatId), Is.True);
        var restored = MonsterJournal.Restore(journal.Capture());
        Assert.That(restored.IsFieldRevealed(PrologueBestiary.SewerRatId, CreatureKnowledgeField.Perception), Is.True);
    }

    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    [Test]
    public void FreeplayManual_PersistsAndStaysApartFromStory()
    {
        string path = Path.Combine(Path.GetTempPath(), $"bestiary-host-{Guid.NewGuid():N}.json");
        try
        {
            var story = new MonsterJournal();
            var session = new FreeplaySession(new FreeplayProgress(), Rules);
            Assert.That(session.Journal.Encountered, Is.Empty);
            session.Journal.MarkEncountered(PrologueBestiary.SewerRatId, "Sewer Rat");
            session.Journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.CriticalSuccess);
            Assert.That(session.Progress.Bestiary.ContainsKey(MonsterJournal.Key(PrologueBestiary.SewerRatId)), Is.True);
            Assert.That(story.IsEncountered(PrologueBestiary.SewerRatId), Is.False, "freeplay learning does not reach story");

            var store = new FreeplaySave(path);
            store.Write(session.Progress);
            var resumed = new FreeplaySession(store.Load(), Rules);
            Assert.That(resumed.Journal.KnownCount(PrologueBestiary.SewerRatId), Is.EqualTo(2));
            Assert.That(resumed.Journal.IsFieldRevealed(PrologueBestiary.SewerRatId, CreatureKnowledgeField.AC), Is.True);

            story.Reveal(PrologueBestiary.ViciousSewerRatId, DegreeOfSuccess.Success);
            Assert.That(resumed.Journal.IsEncountered(PrologueBestiary.ViciousSewerRatId), Is.False, "story learning does not reach freeplay");
            Assert.That(new FreeplaySession(new FreeplayProgress(), Rules).Journal.Encountered, Is.Empty);
        }
        finally { File.Delete(path); }
    }

    [Test]
    public void FreeplayManual_MasksTheForecastItIsWiredInto()
    {
        var session = new FreeplaySession(new FreeplayProgress(), Rules);
        session.Journal.MarkEncountered(PrologueBestiary.SewerRatId, "Sewer Rat");
        using (var board = new Board(Player(), session.Journal, new PF2eVec(1, 2), new PF2eVec(2, 2)))
            Assert.That(Defence(board.Preview("demoralize").Deciding), Is.EqualTo(Hidden));
        session.Journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success, forced: new[] { CreatureKnowledgeField.WillSave });
        using (var board = new Board(Player(), session.Journal, new PF2eVec(1, 2), new PF2eVec(2, 2)))
            Assert.That(Describe(board.Preview("demoralize")), Does.Not.Contain(Hidden));
    }
}
