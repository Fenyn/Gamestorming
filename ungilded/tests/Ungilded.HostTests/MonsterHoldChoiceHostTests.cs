using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Import;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>What a hero under the player's control decides about a monster's hold or charge: cutting a tongue, barring a march.</summary>
[TestFixture, NonParallelizable]
public class MonsterHoldChoiceHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero = PresetCharacters.BuildPlayer(6);
        public readonly PF2eCharacter Monster;
        public readonly List<ReactionPromptView> Prompts = new();
        private readonly IDisposable _entered;

        public Board(string slug, bool answer = true)
        {
            Monster = CreatureFactory.Create(CreatureImporter.Import(new[] { "pathfinder-monster-core", "pathfinder-bestiary" }
                .SelectMany(pack => Directory.EnumerateFiles(Path.Combine(HostData.PacksRoot, pack), slug + ".json", SearchOption.AllDirectories)).First()), 2);
            Session.Setup(new() { GridWidth = 14, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                Party = { (Hero, new PF2eVec(4, 2)) }, Enemies = { (Monster, new PF2eVec(6, 2)) } });
            _entered = Session.Runtime!.Enter();
            Session.Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { Hero, Monster });
            Session.SetPresenter(_ => Task.CompletedTask);
            Session.ReactionPromptHandler = view => { Prompts.Add(view); return Task.FromResult(answer); };
        }

        public void Dispose() { Session.Teardown(); _entered.Dispose(); }
    }

    [Test]
    public async Task CutFreeIsListedWhileATongueHoldsTheHeroAndEndsTheHold()
    {
        using var board = new Board("boggard-warrior");
        SkillEntryView? Entry() => board.Session.PlayerActions.GetSkillEntries(board.Hero).FirstOrDefault(entry => entry.ActionId == "cut-free");
        Assert.That(Entry(), Is.Null);
        var random = board.Session.Runtime!.Random;
        int tongue = Enumerable.Range(0, board.Monster.CreatureStats!.StrikeCount).First(i => board.Monster.CreatureStats.GetStrike(i)!.Value.StrikeName.Equals("tongue", StringComparison.OrdinalIgnoreCase));
        random.EnqueueD20(20);
        await StrikeResolver.ExecuteRequest(board.Monster, board.Hero, new StrikeRequest { CreatureStrikeIndex = tongue });
        Assert.That(board.Hero.Conditions.HasCondition(Condition.Grabbed), Is.True);

        var entry = Entry();
        Assert.That(entry, Is.Not.Null);
        Assert.That((entry!.Castable, entry.Pinned, entry.ActionCost), Is.EqualTo((true, true, 1)));
        Assert.That(entry.Description, Does.Contain("3 slashing damage"));
        random.EnqueueD20(20);
        Assert.That(await board.Session.PlayerActions.ExecuteSkillAction(board.Hero, "cut-free", board.Hero.GridPosition), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Conditions.HasCondition(Condition.Grabbed), Is.False);
        Assert.That(Entry(), Is.Null);
    }

    [TestCase(true), TestCase(false)]
    public async Task OnlyTheHeroThePlayerDecidesForIsAskedToBarAMarch(bool answer)
    {
        using var board = new Board("stone-bulwark", answer);
        var march = board.Monster.Features!.ActiveFeatures.SelectMany(f => f.GrantedActions).Single(a => a.ActionId == "inexorable-march");
        var choices = board.Session.Runtime!.Choices;
        Assert.That(await choices.RequestBarTheWay(board.Hero, board.Monster, march, !answer), Is.EqualTo(answer));
        Assert.That(board.Prompts.Single().Title, Is.EqualTo("Bar the way?"));
        Assert.That(await choices.RequestBarTheWay(board.Monster, board.Hero, march, !answer), Is.EqualTo(!answer), "an enemy decides for itself");
        board.Session.SetAutoReactions(board.Hero, true);
        Assert.That(await choices.RequestBarTheWay(board.Hero, board.Monster, march, !answer), Is.EqualTo(!answer), "reactions on automatic");
        Assert.That(board.Prompts, Has.Count.EqualTo(1));
    }
}
