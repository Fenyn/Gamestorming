using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;

namespace Ungilded.HostTests;

/// <summary>Which save results the log leaves out: only those of creatures the spell passed over before a save.</summary>
[TestFixture]
public class CombatLogBridgeHostTests
{
    [Test]
    public void PassedOver_HasNoSave()
        => Assert.That(CombatLogBridge.NeverSaved(new SpellTargetResult { Degree = DegreeOfSuccess.CriticalSuccess }), Is.True);

    [Test]
    public void RolledCriticalSuccess_KeepsItsSave()
        => Assert.That(CombatLogBridge.NeverSaved(new SpellTargetResult
            { Degree = DegreeOfSuccess.CriticalSuccess, RollKind = SpellRollKind.SavingThrow, NaturalRoll = 20, RollTotal = 28 }), Is.False);

    [Test]
    public void AssignedFailureWithoutADie_KeepsItsLine()
        => Assert.That(CombatLogBridge.NeverSaved(new SpellTargetResult { Degree = DegreeOfSuccess.Failure, TargetAffected = true }), Is.False);

    [Test]
    public void FlatCheckMiss_KeepsItsLine()
        => Assert.That(CombatLogBridge.NeverSaved(new SpellTargetResult { Degree = DegreeOfSuccess.CriticalSuccess, ConcealmentMiss = true }), Is.False);
}
