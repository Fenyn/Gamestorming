using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>Clean Off in the action menu: listed while someone in reach is soiled, on the hero or an ally the player picks.</summary>
[TestFixture, NonParallelizable]
public class CleanOffHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static void Soil(ICharacter creature)
    {
        var filth = new SpellEffectDefinition { Id = CleanOffRules.FilthId, Name = "Filth Wave", Harmful = true, Duration = SpellEffectDuration.Minutes, DurationValue = 1 };
        filth.Grants.Add(new ModifierGrant(StatType.Speed, ModifierType.Untyped, -10));
        SpellEffects.Apply(filth, creature);
    }

    [TestCase(true), TestCase(false)]
    public async Task TheHeroCleansItselfOrAnAlly(bool self)
    {
        var hero = PresetCharacters.BuildPlayer(1);
        var ally = PresetCharacters.BuildRecruit(1);
        var foe = PresetCharacters.BuildRecruit(1, teamId: 2);
        var session = new CombatSession();
        session.Setup(new() { GridWidth = 12, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
            Party = { (hero, new PF2eVec(2, 2)), (ally, new PF2eVec(3, 2)) }, Enemies = { (foe, new PF2eVec(9, 2)) } });
        using var entered = session.Runtime!.Enter();
        try
        {
            session.Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { hero, ally, foe });
            session.SetPresenter(_ => Task.CompletedTask);
            var soiled = self ? hero : ally;
            var clean = self ? ally : hero;
            SkillEntryView? Entry() => session.PlayerActions.GetSkillEntries(hero).FirstOrDefault(entry => entry.ActionId == CleanOffAction.Id);

            Assert.That(Entry(), Is.Null, "nobody is dirty");
            Soil(foe);
            Assert.That(Entry(), Is.Null, "nor within reach");
            Soil(soiled);
            Assert.That(Entry()?.Castable, Is.True);
            Assert.That(Entry()!.ActionCost, Is.EqualTo(1));
            Assert.That(Entry()!.Description, Does.Contain(soiled.Name).And.Contain("-10 ft").And.Not.Contain(clean.Name + ":"));

            Assert.That(await session.PlayerActions.ExecuteSkillAction(hero, CleanOffAction.Id, clean.GridPosition), Is.EqualTo(ActionExecutionResult.Rejected));
            Assert.That(await session.PlayerActions.ExecuteSkillAction(hero, CleanOffAction.Id, soiled.GridPosition), Is.EqualTo(ActionExecutionResult.Completed));
            Assert.That(CleanOffRules.PenaltyFeet(soiled), Is.EqualTo(5));
            Assert.That(await session.PlayerActions.ExecuteSkillAction(hero, CleanOffAction.Id, soiled.GridPosition), Is.EqualTo(ActionExecutionResult.Completed));
            Assert.That(CleanOffRules.PenaltyFeet(soiled), Is.EqualTo(0));
            Assert.That(Entry(), Is.Null);
            Assert.That(hero.Actions.TotalActionsRemaining, Is.EqualTo(1));
        }
        finally { session.Teardown(); }
    }
}
