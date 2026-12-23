using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// The hero's command menu: End Take Cover while the hero has cover from Take Cover, and an Escape that asks
/// which holder to escape from while two or more creatures hold the hero, rolling against that holder's DC.
/// </summary>
[TestFixture, NonParallelizable]
public class EscapeAndCoverMenuHostTests
{
    private const string EscapeId = "escape";
    private const string EndTakeCoverId = "end-take-cover";

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PlayerTurnController Controller;
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Easy;
        public readonly PF2eCharacter Hard;
        public IReadOnlyCollection<PF2eVec> Highlighted = Array.Empty<PF2eVec>();
        public EncounterRuntime Runtime => Session.Runtime!;
        private readonly IDisposable _entered;

        public Board()
        {
            Hero = PresetCharacters.BuildPlayer(6);
            Easy = PresetCharacters.BuildRecruit(1, teamId: 2); Easy.Name = "Easy holder";
            Hard = PresetCharacters.BuildRecruit(1, teamId: 2); Hard.Name = "Hard holder";
            Session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                Party = { (Hero, new PF2eVec(2, 2)) }, Enemies = { (Easy, new PF2eVec(3, 2)), (Hard, new PF2eVec(2, 3)) } });
            _entered = Runtime.Enter();
            Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { Hero, Easy, Hard });
            Session.SetPresenter(_ => Task.CompletedTask);
            Controller = new PlayerTurnController(Session.PlayerActions);
            Controller.HighlightsChanged += (tiles, _) => Highlighted = tiles.ToArray();
            Controller.BeginTurn(Hero);
        }

        /// <summary>A grab under the holder's own source, with a DC the Escape rolls against.</summary>
        public void Grab(ICharacter holder, int dc)
            => Hero.Conditions.AddCondition(ConditionDatabase.Instance.Grabbed, duration: 2, source: holder,
                conditionSource: GrappleHold.Of(holder), dc: dc);

        public bool HeldBy(ICharacter holder)
            => EscapeAction.Impediments(Hero).Any(impediment => ReferenceEquals(impediment.Creature, holder));

        public SkillEntryView? Entry(string id) => Session.PlayerActions.GetSkillEntries(Hero).FirstOrDefault(entry => entry.ActionId == id);

        /// <summary>Run a controller intent that starts an action, and wait for the action to end.</summary>
        public async Task Act(Action intent)
        {
            var done = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            void Completed() => done.TrySetResult(true);
            Controller.ActionCompleted += Completed;
            try
            {
                intent();
                await done.Task.WaitAsync(TimeSpan.FromSeconds(5));
            }
            finally { Controller.ActionCompleted -= Completed; }
        }

        public void Dispose() { Session.Teardown(); _entered.Dispose(); }
    }

    [Test]
    public async Task EndTakeCoverIsListedOnlyWhileTheHeroHasTakenCoverAndCostsNoAction()
    {
        using var board = new Board();
        Assert.That(board.Entry(EndTakeCoverId), Is.Null, "no cover from Take Cover, no command");

        board.Hero.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
        Assert.That(await new TakeCoverAction().ExecuteWithResultAsync(board.Hero), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(TakeCoverAction.HasTakenCover(board.Hero), Is.True);

        var entry = board.Entry(EndTakeCoverId);
        Assert.That(entry, Is.Not.Null);
        Assert.That(entry!.Name, Is.EqualTo(new EndTakeCoverAction().ActionName), "the label is Core's action name");
        Assert.That(entry.Group, Is.EqualTo(ActionMenuGroup.Abilities));
        Assert.That(entry.ActionCost, Is.Zero);
        Assert.That(entry.Castable, Is.True);

        int actions = board.Hero.Actions.TotalActionsRemaining;
        await board.Act(() => board.Controller.BeginSkill(EndTakeCoverId));
        Assert.That(TakeCoverAction.HasTakenCover(board.Hero), Is.False);
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(actions), "a free action");
        Assert.That(board.Entry(EndTakeCoverId), Is.Null);
    }

    [Test]
    public async Task EscapeFromOneHoldFiresWithoutAPick()
    {
        using var board = new Board();
        board.Grab(board.Easy, 5);
        Assert.That(board.Session.PlayerActions.SelfSkillPicksTarget(board.Hero, EscapeId), Is.False);

        board.Runtime.Random.EnqueueD20(10);
        await board.Act(() => board.Controller.BeginSkill(EscapeId));
        Assert.That(board.HeldBy(board.Easy), Is.False);
    }

    [Test]
    public async Task EscapeFromTwoHoldersPicksTheHolderOnTheBoard()
    {
        using var board = new Board();
        board.Grab(board.Easy, 5);
        board.Grab(board.Hard, 40);
        Assert.That(EscapeAction.Impediments(board.Hero), Has.Count.EqualTo(2));

        board.Controller.BeginSkill(EscapeId);
        Assert.That(board.Controller.Mode, Is.EqualTo(PlayerTurnMode.SelectingSkillTarget), "two holders: the player picks one");
        Assert.That(board.Highlighted, Is.EquivalentTo(new[] { board.Easy.GridPosition, board.Hard.GridPosition }),
            "only the holders are offered");

        board.Runtime.Random.EnqueueD20(10);
        await board.Act(() => board.Controller.TileClicked(board.Easy.GridPosition));
        Assert.That(board.HeldBy(board.Easy), Is.False, "the picked hold ends");
        Assert.That(board.HeldBy(board.Hard), Is.True, "the other hold stays");
        Assert.That(board.Session.PlayerActions.SelfSkillPicksTarget(board.Hero, EscapeId), Is.False, "one hold left: no pick");
    }

    [Test]
    public async Task EscapeRollsAgainstThePickedHoldersDc()
    {
        using var board = new Board();
        board.Grab(board.Easy, 5);
        board.Grab(board.Hard, 40);

        board.Controller.BeginSkill(EscapeId);
        board.Runtime.Random.EnqueueD20(10);
        await board.Act(() => board.Controller.TileClicked(board.Hard.GridPosition));
        Assert.That(board.HeldBy(board.Hard), Is.True, "DC 40 holds against a d20 of 10");
        Assert.That(board.HeldBy(board.Easy), Is.True, "the DC 5 hold was not the one rolled against");
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(2), "the Escape was attempted");
    }
}
