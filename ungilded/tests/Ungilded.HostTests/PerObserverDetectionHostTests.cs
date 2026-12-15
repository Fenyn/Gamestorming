using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// hidden.json: "While you're hidden from a creature..." A Seek changes the target's detection for the seeker only.
/// </summary>
[TestFixture, NonParallelizable]
public class PerObserverDetectionHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    /// <summary>Seek (Player Core p.420) targets every foe the seeker does not observe: hidden, undetected or unnoticed.</summary>
    [TestCase(Condition.Hidden, DetectionState.Hidden)]
    [TestCase(Condition.Unnoticed, DetectionState.Unnoticed)]
    public async Task ASeekFindsTheRatOnlyForTheSeeker(Condition condition, DetectionState state)
    {
        bool before = DetectionRules.SeekWritesGlobalConditions;
        var seeker = PresetCharacters.BuildRecruit(1); seeker.Name = "Seeker";
        var other = PresetCharacters.BuildRecruit(1); other.Name = "Other";
        var rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 2);
        var session = new CombatSession();
        session.Setup(new() { GridWidth = 12, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
            Party = { (seeker, new PF2eVec(2, 2)), (other, new PF2eVec(2, 4)) },
            Enemies = { (rat, new PF2eVec(5, 3)) } });
        try
        {
            Assert.That(DetectionRules.SeekWritesGlobalConditions, Is.False, "the encounter claims per-observer detection");
            using (session.Runtime!.Enter())
            {
                session.Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { seeker, other, rat });
                session.SetPresenter(_ => Task.CompletedTask);
                rat.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(condition));
                Assert.That(DetectionRules.StateOf(seeker, rat), Is.EqualTo(state));
                Assert.That(DetectionRules.StateOf(other, rat), Is.EqualTo(state));
                Assert.That(session.PlayerActions.GetSkillTargets(seeker, "seek").Tiles, Does.Contain(rat.GridPosition));

                session.Runtime.Random.EnqueueD20(20);
                Assert.That(await session.PlayerActions.ExecuteSkillAction(seeker, "seek", rat.GridPosition),
                    Is.EqualTo(ActionExecutionResult.Completed));

                Assert.That(DetectionRules.StateOf(seeker, rat), Is.EqualTo(DetectionState.Observed), "the seeker found it");
                Assert.That(DetectionRules.StateOf(other, rat), Is.EqualTo(state), "the other hero did not");
                Assert.That(rat.Conditions.HasCondition(condition), Is.True, "the Seek leaves the global condition");
                Assert.That(session.PlayerActions.GetSkillTargets(seeker, "seek").Tiles, Does.Not.Contain(rat.GridPosition));
                Assert.That(session.PlayerActions.GetSkillTargets(other, "seek").Tiles, Does.Contain(rat.GridPosition));
            }
        }
        finally { session.Teardown(); }
        Assert.That(DetectionRules.SeekWritesGlobalConditions, Is.EqualTo(before), "teardown restores the switch");
    }

    [Test]
    public void TheSwitchStaysOffUntilTheLastClaimIsReleased()
    {
        bool before = DetectionRules.SeekWritesGlobalConditions;
        var encounter = PerObserverDetection.Claim();
        var map = PerObserverDetection.Claim();
        encounter.Dispose();
        encounter.Dispose();
        Assert.That(DetectionRules.SeekWritesGlobalConditions, Is.False, "the map still holds a claim");
        map.Dispose();
        Assert.That(DetectionRules.SeekWritesGlobalConditions, Is.EqualTo(before));
    }
}
