using Ungilded.Combat;
using Ungilded.UI;

namespace Ungilded.HostTests;

/// <summary>What the roll panel reads out of an engine line: who acts, on whom, and with what.</summary>
[TestFixture]
public class RollCardHostTests
{
    private static RollCardReader Reader()
    {
        var format = new CombatLogFormat();
        format.SetActors(new[] { ("Aldric", false), ("The Friend", false), ("Sewer Rat A", true), ("Hell Hound", true) });
        return new RollCardReader(format);
    }

    [Test]
    public void Strike_PutsTheAttackerLeftAndTheTargetRight()
    {
        var card = Reader().Read(CombatRoll.Parse("d20(16)+3=19 vs AC 17 \u2192 Success")!, "Sewer Rat A Strikes The Friend with jaws");
        Assert.Multiple(() =>
        {
            Assert.That((card.From?.Enemy, card.To?.Name, card.To?.Enemy), Is.EqualTo(((bool?)true, "The Friend", (bool?)false)));
            Assert.That(card.Label, Is.EqualTo("Jaws"));
        });
    }

    [TestCase("Aldric: Reflex save 8 + 9 vs DC 19: Failure", 8, 17, 1)]
    [TestCase("Aldric: Fortitude save 1 + 9 vs DC 21: CriticalFailure", 1, 10, 0)]
    [TestCase("Aldric: Will save 19 + 12 vs DC 21: CriticalSuccess", 19, 31, 3)]
    public void AbilitySave_IsReadFromItsLine(string line, int die, int total, int degree)
    {
        var roll = CombatLogSentence.ReadSave(line);
        Assert.That(roll, Is.Not.Null);
        Assert.That((roll!.IsSave, roll.HasDie, roll.Die, roll.Total, roll.DegreeIndex), Is.EqualTo((true, true, die, total, degree)));
    }

    [Test]
    public void AnOrdinaryLine_IsNoSave()
        => Assert.That(CombatLogSentence.ReadSave("Sewer Rat B takes 22 slashing damage."), Is.Null);

    /// <summary>The panel, the die and the number over the creature print one amount.</summary>
    [TestCase(12, 0, 12, "")]
    [TestCase(7, 0, 7, "Blocked -5")]
    [TestCase(4, 3, 4, "Blocked -5, Temp HP -3")]
    [TestCase(0, 0, 0, "Blocked -12")]
    public void Damage_ReadsAsTheNumberOverTheCreature(int dealt, int absorbed, int shown, string taken)
    {
        var result = new PF2e.Data.DamageResult
        {
            Formula = new PF2e.Data.DiceFormula(1, 8, 4), DiceRolls = new() { 8 }, PreMitigationDamage = 12,
            TotalDamage = dealt, TempHpAbsorbed = absorbed, DamageType = PF2e.Data.DamageType.Slashing,
        };
        var dice = DamageRoll.From(result)!;
        Assert.Multiple(() =>
        {
            Assert.That((RollDamage.From(result)!.Amount, dice.Total), Is.EqualTo((shown, shown)));
            Assert.That(string.Join(", ", dice.Extras.Select(e => $"{e.Label} {e.Value}")), Is.EqualTo(taken));
        });
    }

    [TestCase("Tumble Behind (CriticalFailure), then off-guard", "Tumble Behind (critical failure), then off-guard")]
    [TestCase("Medicine: 1 + 4 = 5 vs DC 15 \u2192 CriticalFailure", "Medicine: 1 + 4 = 5 vs DC 15 \u2192 critical failure")]
    public void DegreeNames_ReadAsWords(string line, string words) => Assert.That(DegreeWords.InText(line), Is.EqualTo(words));
}
