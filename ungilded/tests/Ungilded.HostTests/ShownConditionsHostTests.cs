using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// The shown conditions follow the condition as it applies, from the runner's own events: of two frightened
/// applications the row shows the higher, the lower once the higher ends, and nothing once the last ends.
/// </summary>
[TestFixture, NonParallelizable]
public class ShownConditionsHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    [Test]
    public void BrokenArmorHasAMarkUntilItIsRepaired()
    {
        var hero = PresetCharacters.BuildPlayer(1);
        var armor = hero.Equipment.WornArmor.Durability;
        var shown = new ShownConditions();
        shown.Sync(hero);
        bool Marked() => shown.For(hero).Any(m => m.IconKey == "brokenarmor") && ConditionMarks.For(hero).Any(m => m.IconKey == "brokenarmor");
        Assert.That(Marked(), Is.False);
        armor.RestoreHP(armor.Structure.BrokenThreshold);
        shown.Sync(hero);
        Assert.That(Marked(), Is.True);
        armor.Repair(armor.Structure.MaxHP);
        shown.Sync(hero);
        Assert.That(ConditionMarks.For(hero).Concat(shown.For(hero)).Any(m => m.IconKey == "brokenarmor"), Is.False);
    }

    [Test]
    public async Task MarkFollowsTheApplyingFrightened()
    {
        var session = new CombatSession();
        // Level 1: the fighter's Bravery (level 3) would lower each frightened value by 1.
        var hero = PresetCharacters.BuildPlayer(1);
        var first = PresetCharacters.BuildRecruit(1, teamId: 2); first.Name = "First foe";
        var second = PresetCharacters.BuildRecruit(1, teamId: 2); second.Name = "Second foe";
        session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
            Party = { (hero, new PF2eVec(2, 2)) }, Enemies = { (first, new PF2eVec(5, 2)), (second, new PF2eVec(5, 4)) } });
        var entered = session.Runtime!.Enter();
        try
        {
            session.Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { hero, first, second });
            var shown = new ShownConditions();
            var events = new List<BattleEvent>();
            session.SetPresenter(evt =>
            {
                if (shown.Apply(evt) && evt.Target == hero && evt.Condition == Condition.Frightened) events.Add(evt);
                return Task.CompletedTask;
            });
            shown.Sync(hero);
            var frightened = ConditionDatabase.Instance.Frightened;
            string Mark() => shown.For(hero).FirstOrDefault(m => m.IconKey == nameof(Condition.Frightened))?.Label ?? "none";
            // Every player command flushes the runner afterwards, a refused one too.
            Task Play() => session.PlayerActions.ExecuteSelfSkill(hero, "end-take-cover");

            var high = hero.Conditions.AddCondition(frightened, 2, source: first);
            var low = hero.Conditions.AddCondition(frightened, 1, source: second);
            await Play();
            Assert.That(Mark(), Is.EqualTo("Frightened 2"));
            Assert.That(events.Select(evt => evt.Type), Is.EqualTo(new[] { BattleEventType.ConditionApplied }),
                "the lower application beside the higher plays nothing");

            hero.Conditions.RemoveConditionInstance(high.InstanceId);
            await Play();
            Assert.That(Mark(), Is.EqualTo("Frightened 1"), "the higher one ended, the lower one applies");
            Assert.That(events[^1].Type, Is.EqualTo(BattleEventType.ConditionValueChanged));

            hero.Conditions.RemoveConditionInstance(low.InstanceId);
            await Play();
            Assert.That(Mark(), Is.EqualTo("none"));
            Assert.That(events[^1].Type, Is.EqualTo(BattleEventType.ConditionRemoved));
        }
        finally { session.Teardown(); entered.Dispose(); }
    }
}
