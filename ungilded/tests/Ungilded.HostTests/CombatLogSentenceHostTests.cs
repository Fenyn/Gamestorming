using Ungilded.Combat;
using Ungilded.UI;

namespace Ungilded.HostTests;

/// <summary>The combat log's sentences, from engine lines as a fight logs them.</summary>
[TestFixture]
public class CombatLogSentenceHostTests
{
    private const string Hero = "Aldric", Friend = "The Friend", RatA = "Sewer Rat A", RatB = "Sewer Rat B";

    private static CombatLogFormat Format()
    {
        var format = new CombatLogFormat();
        format.SetActors(new[] { (Hero, false), (Friend, false), (RatA, true), (RatB, true) });
        return format;
    }

    private static LogDetail Line(string message, int severity = 0) => new(message, severity, CombatRoll.Parse(message));

    private static IReadOnlyList<LogLine> Write(string title, params string[] details)
        => CombatLogSentence.Write(Format(), Line(title), details.Select(d => Line(d)).ToList());

    private static string[] Text(IReadOnlyList<LogLine> lines)
        => lines.Select(l => (l.Effect ? "> " : "") + l.Text.Replace('\u00a0', ' ')).ToArray();

    [Test]
    public void Strike_JoinsTheRollAndTheDamageIntoOneSentence()
        => Assert.That(Text(Write("Aldric Strikes Sewer Rat B with Longsword",
                "d20(19)+9=28 vs AC 15 → CriticalSuccess", "Sewer Rat B takes 22 slashing damage.")),
            Is.EqualTo(new[] { "Aldric strikes Rat B, rolls 19 + 9 = 28 Crit, 22 slashing" }));

    [TestCase("d20(6)+9 MAP-5=10 vs AC 15 → Failure", "10 Miss")]
    [TestCase("d20(1)+9=10 vs AC ? → CriticalFailure", "10 Crit miss")]
    [TestCase("d20(12)+7=19 vs AC 15 → Success", "19 Hit")]
    public void Roll_ShowsTheOutcomeAndNeverTheDefence(string roll, string outcome)
    {
        var text = Text(Write("Sewer Rat A Strikes Aldric with Jaws", roll)).Single();
        Assert.Multiple(() =>
        {
            Assert.That(text, Does.EndWith(outcome));
            Assert.That(text, Does.Not.Contain("AC").And.Not.Contain("?").And.Not.Contain("vs"));
        });
    }

    [Test]
    public void Miss_KeepsTheSplashOnItsOwnLine()
        => Assert.That(Text(Write("The Friend uses Throw Acid Flask against Sewer Rat B with Acid Flask",
                "d20(3)+7=10 vs AC 15 → Failure", "Sewer Rat B takes 1 acid damage: splash 1.", "Sewer Rat A takes 1 acid damage: splash 1.")),
            Is.EqualTo(new[] { "The Friend throws Acid Flask at Rat B, rolls 3 + 7 = 10 Miss", "> Rat B takes 1 acid", "> Rat A takes 1 acid" }));

    [Test]
    public void Spell_PutsEachSaveAndItsDamageOnOneLine()
        => Assert.That(Text(Write("The Friend casts Fireball",
                "Sewer Rat A fails the save (Reflex).", "Sewer Rat B saves (Reflex).",
                "Sewer Rat A takes 18 fire damage.", "Sewer Rat B takes 9 fire damage.", "Sewer Rat A dies.")),
            Is.EqualTo(new[] { "The Friend casts Fireball", "> Rat A fails, 18 fire", "> Rat B saves, 9 fire", "> Rat A dies" }));

    [Test]
    public void Save_ArrivingAfterItsDamageStillSharesTheLine()
        => Assert.That(Text(Write("The Friend casts Fireball",
                "Sewer Rat A takes 18 fire damage.", "Sewer Rat A critically fails the save (Reflex).")),
            Is.EqualTo(new[] { "The Friend casts Fireball", "> Rat A crit fails, 18 fire" }));

    [Test]
    public void Skill_ShowsTheRollThenTheCondition()
        => Assert.That(Text(Write("Aldric uses Demoralize on Sewer Rat B",
                "Demoralize: 14 + 6 = 20 vs DC 14 → Success", "Sewer Rat B is Frightened 1.")),
            Is.EqualTo(new[] { "Aldric uses Demoralize on Rat B, rolls 14 + 6 = 20 Success", "> Rat B is Frightened 1" }));

    [Test]
    public void Healing_JoinsTheSentenceOnce()
        => Assert.That(Text(Write("The Friend uses Treat Wounds on Aldric",
                "Medicine: 14 + 5 = 19 vs DC 15 → Success", "Aldric regains 8 HP.")),
            Is.EqualTo(new[] { "The Friend uses Treat Wounds on Aldric, rolls 14 + 5 = 19 Success, heals 8" }));

    [TestCase("Aldric rolls a flat check against DC 15", "Aldric rolls a flat check")]
    [TestCase("Aldric Escapes (DC 17)", "Aldric Escapes")]
    [TestCase("Aldric raises their Steel Shield (+2 AC)", "Aldric raises their Steel Shield")]
    [TestCase("Aldric raises their Steel Shield (+2 AC) and takes cover", "Aldric raises their Steel Shield and takes cover")]
    [TestCase("Aldric: 19 vs Will DC 17: Success", "Aldric: 19 Success")]
    [TestCase("Aldric: Acrobatics 12 + 4 vs DC 17: Failure", "Aldric: Acrobatics 12 + 4 Fail")]
    [TestCase("Athletics 21 vs Fort DC 17: Success -- pushes Sewer Rat B 5 feet!", "Athletics 21: Success -- pushes Rat B 5 feet!")]
    [TestCase("Aldric: flat check DC 5 (Stupefied) failed. The action is lost.", "Aldric: flat check (Stupefied) failed. The action is lost")]
    [TestCase("Axe crit spec: 4 Slashing damage to Sewer Rat B (AC 15 < roll 22)", "Axe crit spec: 4 Slashing damage to Rat B")]
    [TestCase("Aldric's Longsword is greased: +2 circumstance to Fortitude DC against Grapple.", "Aldric's Longsword is greased")]
    [TestCase("Aldric  Bleed 2  HP 15 → 13", "Aldric takes 2 bleed")]
    [TestCase("Aldric  Bleed 2  Acid 0  Temp 1  HP 15 → 14", "Aldric takes 2 bleed, 0 acid")]
    [TestCase("Aldric  Recovery 16 vs 15  Bleed ends", "Aldric rolls 16, bleed ends")]
    [TestCase("Flat check DC 11 (darkness): miss", "Miss (darkness)")]
    [TestCase("The Friend Steps to (3, 3)", "The Friend Steps")]
    public void OtherLines_ReadAsSentencesWithNoDefence(string line, string expected)
        => Assert.That(Text(Write(line)), Is.EqualTo(new[] { expected }));

    [Test]
    public void AbilitySave_ShowsTheRollAndItsDamageOnOneLine()
        => Assert.That(Text(Write("Sewer Rat A uses Filth Wave", "Aldric: Reflex save 12 + -1 vs DC 17: Failure",
                "The Friend: Reflex save 18 + 7 vs DC 17: Success", "Aldric takes 8 acid damage.")),
            Is.EqualTo(new[] { "Rat A uses Filth Wave", "> Aldric rolls 12 - 1 = 11 Fail, 8 acid", "> The Friend rolls 18 + 7 = 25 Success" }));

    [Test]
    public void StrikeLostToTheDark_SaysSoInTheSentence()
        => Assert.That(Text(Write("Sewer Rat B Strikes Aldric with Jaws", "Flat check DC 11 (darkness): miss")),
            Is.EqualTo(new[] { "Rat B strikes Aldric, misses (darkness)" }));

    [Test]
    public void NoEffect_AddsNoLine()
        => Assert.That(Write("Aldric Strikes Sewer Rat B with Longsword", "d20(2)+9=11 vs AC 15 → Failure", "No effect."), Has.Count.EqualTo(1));

    [Test]
    public void RollHover_AddsUpToTheTotal()
    {
        var roll = CombatRoll.Parse("d20(6)+4=10 vs AC 15 → Failure")!
            .WithEngineBreakdown(9, new RollBreakdown(new[] { new ModifierChip("MAP", -5) }, Array.Empty<ModifierChip>()));
        var lines = CombatLogSentence.Write(Format(), Line("Aldric Strikes Sewer Rat B with Longsword"),
            new[] { new LogDetail("", 3, roll) });
        var tip = lines[0].Units.SelectMany(u => u.Spans).Select(s => s.Tip).Single(t => t != null)!;
        Assert.That(tip.Rows, Is.EqualTo(new[] { ("6", "d20"), ("+9", "Longsword"), ("-5", "Multiple attack penalty"), ("10", "Miss") }));
    }

    [Test]
    public void DamageHover_NamesTheCriticalAndWhatTemporaryHpTook()
    {
        var dice = new DamageRoll(new[] { 7 }, 8, 4, true, Array.Empty<(string, int)>(), 0, 0, 22, PF2e.Data.DamageType.Slashing);
        var lines = CombatLogSentence.Write(Format(), Line("Aldric Strikes Sewer Rat B with Longsword"), new[]
        {
            Line("d20(19)+9=28 vs AC 15 → CriticalSuccess"),
            new LogDetail("Sewer Rat B takes 17 slashing damage.", 0, null, dice),
        });
        var tip = lines[0].Units[^1].Spans[0].Tip!;
        Assert.That(tip.Rows, Is.EqualTo(new[]
            { ("7", "1d8 Longsword"), ("+4", "Bonus"), ("x2", "Critical hit"), ("-5", "Temporary HP"), ("17", "slashing") }));
    }
}
