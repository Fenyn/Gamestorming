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
}
