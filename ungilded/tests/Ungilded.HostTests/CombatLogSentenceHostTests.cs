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
    public void Strike_SaysTheResultAndTheDamageInOneSentence()
        => Assert.That(Text(Write("Aldric Strikes Sewer Rat B with Longsword",
                "d20(19)+9=28 vs AC 15 → CriticalSuccess", "Sewer Rat B takes 22 slashing damage.")),
            Is.EqualTo(new[] { "Strike: Aldric crits Rat B for 22" }));

    [TestCase("d20(6)+9 MAP-5=10 vs AC 15 → Failure", "Strike: Rat A misses Aldric")]
    [TestCase("d20(1)+9=10 vs AC ? → CriticalFailure", "Strike: Rat A crit misses Aldric")]
    [TestCase("d20(12)+7=19 vs AC 15 → Success", "Strike: Rat A hits Aldric")]
    public void Roll_ShowsTheOutcomeAndNeverTheDefence(string roll, string outcome)
    {
        var text = Text(Write("Sewer Rat A Strikes Aldric with Jaws", roll)).Single();
        Assert.Multiple(() =>
        {
            Assert.That(text, Is.EqualTo(outcome));
            Assert.That(text, Does.Not.Contain("AC").And.Not.Contain("?").And.Not.Contain("vs"));
        });
    }

    [Test]
    public void Miss_KeepsTheSplashOnItsOwnLine()
        => Assert.That(Text(Write("The Friend uses Throw Acid Flask against Sewer Rat B with Acid Flask",
                "d20(3)+7=10 vs AC 15 → Failure", "Sewer Rat B takes 1 acid damage: splash 1.", "Sewer Rat A takes 1 acid damage: splash 1.")),
            Is.EqualTo(new[] { "Throw Acid Flask: The Friend misses Rat B", "> Rat B takes 1 acid", "> Rat A takes 1 acid" }));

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

    [TestCase("Sewer Rat A is immune to fire damage", "Sewer Rat A: Reflex save 12 + 5 vs DC 17: Success")]
    [TestCase("Sewer Rat A: Reflex save 12 + 5 vs DC 17: Success", "Sewer Rat A is immune to fire damage")]
    public void ImmuneTarget_GetsOneLineWithItsRollInTheHover(string first, string second)
    {
        var lines = Write("The Friend casts Fireball", first, second, "Sewer Rat B takes 9 fire damage.");
        Assert.Multiple(() =>
        {
            Assert.That(Text(lines), Is.EqualTo(new[] { "The Friend casts Fireball", "> Rat A is immune to fire", "> Rat B takes 9 fire" }));
            Assert.That(lines[1].Units.Single(u => u.Text == "immune").Spans[0].Tip!.Rows,
                Is.EqualTo(new[] { ("12", "d20"), ("+5", "Reflex save"), ("17", "Success") }));
        });
    }

    [TestCase("fire damage", "fire")]
    [TestCase("fire effects", "fire")]
    [TestCase("poison effects", "poison")]
    [TestCase("mental effects", "mental effects")]
    [TestCase("death effects", "death effects")]
    [TestCase("area damage", "area damage")]
    [TestCase("mental effects aimed at single creatures", "mental effects aimed at single creatures")]
    [TestCase("spells", "spells")]
    [TestCase("nonlethal attacks", "nonlethal attacks")]
    [TestCase("Frightened", "Frightened")]
    public void ImmuneTarget_GetsOneLineForEveryWording(string logged, string shown)
    {
        string immune = $"Sewer Rat A is immune to {logged}", save = "Sewer Rat A critically saves (Reflex).";
        var expected = new[] { "The Friend casts Fireball", $"> Rat A is immune to {shown}" };
        Assert.Multiple(() =>
        {
            Assert.That(Text(Write("The Friend casts Fireball", immune, save)), Is.EqualTo(expected));
            Assert.That(Text(Write("The Friend casts Fireball", save, immune)), Is.EqualTo(expected));
        });
    }

    [Test]
    public void UnaffectedTarget_GetsItsOwnLine()
        => Assert.That(Text(Write("The Friend casts Fireball", "Sewer Rat A is unaffected.", "Sewer Rat B saves (Reflex).")),
            Is.EqualTo(new[] { "The Friend casts Fireball", "> Rat A is unaffected", "> Rat B saves" }));

    [Test]
    public void ImmuneTarget_NamesTheSameImmunityOnce()
        => Assert.That(Text(Write("The Friend casts Fireball", "Sewer Rat A is immune to fire damage",
                "Sewer Rat A is immune to fire effects", "Sewer Rat A fails the save (Reflex).")),
            Is.EqualTo(new[] { "The Friend casts Fireball", "> Rat A is immune to fire" }));

    [Test]
    public void ImmuneTarget_KeepsItsSaveWithOtherDamage()
        => Assert.That(Text(Write("The Friend casts Fireball", "Sewer Rat A is immune to fire damage",
                "Sewer Rat A fails the save (Reflex).", "Sewer Rat A takes 6 cold damage.")),
            Is.EqualTo(new[] { "The Friend casts Fireball", "> Rat A is immune to fire", "> Rat A fails, 6 cold" }));

    [Test]
    public void ImmuneTarget_KeepsItsSaveWithACondition()
        => Assert.That(Text(CombatLogSentence.Write(Format(), Line("The Friend casts Fireball"), new[]
            {
                Line("Sewer Rat A is immune to fire damage"), Line("Sewer Rat A fails the save (Reflex)."), Line("Sewer Rat A is Dazzled.", 6),
            })),
            Is.EqualTo(new[] { "The Friend casts Fireball", "> Rat A is immune to fire", "> Rat A fails", "> Rat A is Dazzled" }));

    [Test]
    public void Skill_ShowsTheResultThenTheCondition()
        => Assert.That(Text(Write("Aldric uses Demoralize on Sewer Rat B",
                "Demoralize: 14 + 6 = 20 vs DC 14 → Success", "Sewer Rat B is Frightened 1.")),
            Is.EqualTo(new[] { "Demoralize: Aldric succeeds against Rat B", "> Rat B is Frightened 1" }));

    [Test]
    public void Healing_JoinsTheSentenceOnce()
        => Assert.That(Text(Write("The Friend uses Treat Wounds on Aldric",
                "Medicine: 14 + 5 = 19 vs DC 15 → Success", "Aldric regains 8 HP.")),
            Is.EqualTo(new[] { "Treat Wounds: The Friend succeeds on Aldric, heals 8" }));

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
    [TestCase("Aldric  Recovery 16 vs 15  Bleed ends", "Aldric recovers, bleed ends")]
    [TestCase("Flat check DC 11 (darkness): miss", "Miss")]
    [TestCase("The Friend Steps to (3, 3)", "Step: The Friend 5 ft")]
    public void OtherLines_ReadAsSentencesWithNoDefence(string line, string expected)
        => Assert.That(Text(Write(line)), Is.EqualTo(new[] { expected }));

    [Test]
    public void AbilitySave_ShowsTheResultAndItsDamageOnOneLine()
        => Assert.That(Text(Write("Sewer Rat A uses Filth Wave", "Aldric: Reflex save 12 + -1 vs DC 17: Failure",
                "The Friend: Reflex save 18 + 7 vs DC 17: Success", "Aldric takes 8 acid damage.")),
            Is.EqualTo(new[] { "Rat A uses Filth Wave", "> Aldric fails, 8 acid", "> The Friend saves" }));

    [Test]
    public void StrikeLostToTheDark_KeepsTheReasonInTheHover()
    {
        var lines = Write("Sewer Rat B Strikes Aldric with Jaws", "Flat check DC 11 (darkness): miss");
        Assert.Multiple(() =>
        {
            Assert.That(Text(lines), Is.EqualTo(new[] { "Strike: Rat B misses Aldric" }));
            Assert.That(lines[0].Units[2].Spans[0].Tip!.Rows, Is.EqualTo(new[] { ("", "Failed flat check: darkness") }));
        });
    }

    [Test]
    public void SpecialAttack_KeepsItsNameAndAddsTheResult()
        => Assert.That(Text(Write("Aldric uses Vicious Swing against Sewer Rat B with Longsword",
                "d20(15)+9=24 vs AC 15 → Success", "Sewer Rat B takes 14 slashing damage.")),
            Is.EqualTo(new[] { "Vicious Swing: Aldric hits Rat B for 14" }));

    [TestCase("Sewer Rat A is critically hit.", "Frostbite: The Friend crits Rat A, 16 cold")]
    [TestCase("Sewer Rat A is hit.", "Frostbite: The Friend hits Rat A, 16 cold")]
    public void SpellAttack_NamesTheTargetAfterTheResult(string result, string expected)
        => Assert.That(Text(Write("The Friend casts Frostbite", result, "Sewer Rat A takes 16 cold damage.")),
            Is.EqualTo(new[] { expected }));

    [Test]
    public void SpellAttacks_AreListedWhenThereAreMore()
        => Assert.That(Text(Write("The Friend casts Blazing Bolt", "Sewer Rat A is hit.", "Sewer Rat B is missed.")),
            Is.EqualTo(new[] { "The Friend casts Blazing Bolt", "> Hits Rat A", "> Misses Rat B" }));

    [TestCase("Aldric strides 20 ft", "Stride: Aldric 20 ft")]
    [TestCase("Aldric attempts to Trip Sewer Rat A", "Trip: Aldric targets Rat A")]
    [TestCase("Aldric attempts to Escape", "Escape: Aldric tries")]
    [TestCase("Aldric studies Sewer Rat A", "Recall Knowledge: Aldric targets Rat A")]
    [TestCase("Aldric uses Double Slice against Sewer Rat B!", "Double Slice: Aldric attacks Rat B")]
    [TestCase("Aldric Strikes Sewer Rat B with Longsword", "Strike: Aldric attacks Rat B")]
    [TestCase("Aldric Seeks: Failure", "Seek: Aldric fails")]
    [TestCase("Aldric Hides", "Aldric Hides")]
    [TestCase("Sewer Rat A dies.", "Rat A dies")]
    public void Title_StartsWithTheAction(string line, string expected)
        => Assert.That(Text(Write(line)), Is.EqualTo(new[] { expected }));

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
