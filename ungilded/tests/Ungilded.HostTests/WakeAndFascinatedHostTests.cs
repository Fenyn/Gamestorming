using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// unconscious.json: "Someone shakes you awake with an Interact action." fascinated.json: "you can't use concentrate
/// actions unless they (or their intended consequences) are related to the subject of your fascination".
/// </summary>
[TestFixture, NonParallelizable]
public class WakeAndFascinatedHostTests
{
    private const string Fascinated = "This action is blocked by Fascinated";

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PlayerTurnController Controller;
        public readonly PF2eCharacter Hero, Ally, Subject, Other;
        public IReadOnlyCollection<PF2eVec> Highlighted = Array.Empty<PF2eVec>();
        public EncounterRuntime Runtime => Session.Runtime!;
        private readonly IDisposable _entered;

        public Board(PF2eCharacter hero)
        {
            Hero = hero;
            Ally = PresetCharacters.BuildRecruit(1); Ally.Name = "Sleeping ally";
            Subject = PresetCharacters.BuildRecruit(1, teamId: 2); Subject.Name = "Subject";
            Other = PresetCharacters.BuildRecruit(1, teamId: 2); Other.Name = "Other foe";
            Session.Setup(new() { GridWidth = 12, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                Party = { (Hero, new PF2eVec(2, 2)), (Ally, new PF2eVec(3, 2)) },
                Enemies = { (Subject, new PF2eVec(6, 2)), (Other, new PF2eVec(6, 5)) } });
            _entered = Runtime.Enter();
            Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { Hero, Ally, Subject, Other });
            Session.SetPresenter(_ => Task.CompletedTask);
            Controller = new PlayerTurnController(Session.PlayerActions);
            Controller.HighlightsChanged += (tiles, _) => Highlighted = tiles.ToArray();
            Controller.BeginTurn(Hero);
        }

        public SkillEntryView? Entry(string id) => Session.PlayerActions.GetSkillEntries(Hero).FirstOrDefault(entry => entry.ActionId == id);

        public async Task Act(Action intent)
        {
            var done = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            void Completed() => done.TrySetResult(true);
            Controller.ActionCompleted += Completed;
            try { intent(); await done.Task.WaitAsync(TimeSpan.FromSeconds(5)); }
            finally { Controller.ActionCompleted -= Completed; }
        }

        public void Dispose() { Session.Teardown(); _entered.Dispose(); }
    }

    [Test]
    public async Task AnAllyShakesASleepingHeroAwake()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6));
        Assert.That(board.Entry(WakeAction.Id), Is.Null, "nobody asleep, no Interact");

        // Sleep's critical failure: unconscious for 1 minute, at full HP.
        board.Ally.Conditions.AddCondition(ConditionDatabase.Instance.Unconscious, duration: 10);
        var entry = board.Entry(WakeAction.Id);
        Assert.That(entry, Is.Not.Null);
        Assert.That(entry!.Name, Is.EqualTo("Interact"), "the RAW name, as Core names it");
        Assert.That(entry.Castable, Is.True);
        Assert.That(entry.ActionCost, Is.EqualTo(1));

        board.Controller.BeginSkill(WakeAction.Id);
        Assert.That(board.Controller.Mode, Is.EqualTo(PlayerTurnMode.SelectingSkillTarget), "the sleeper is picked on the board");
        Assert.That(board.Highlighted, Is.EquivalentTo(new[] { board.Ally.GridPosition }));
        await board.Act(() => board.Controller.TileClicked(board.Ally.GridPosition));
        Assert.That(board.Ally.Conditions.HasCondition(Condition.Unconscious), Is.False, "awake");
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(2));
        Assert.That(board.Entry(WakeAction.Id), Is.Null);
    }

    [Test]
    public async Task TheGreaterSalveIsAnItemAimedAtAPetrifiedAlly()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6));
        const string salve = ApplyAntiparalysisSalveAction.Id;
        void Petrify(ICharacter creature) => creature.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Petrified), durationTypeOverride: DurationType.Permanent);
        Petrify(board.Ally);
        Assert.That(board.Entry(salve), Is.Null, "no salve carried");
        PF2e.Utilities.CarriedItemRules.Add(board.Hero, PF2e.Utilities.AntiparalysisSalve.Create());
        Assert.That((board.Entry(salve)!.Castable, board.Entry(salve)!.UnavailableReason), Is.EqualTo((false, "Needs two free hands.")));

        board.Hero.Appendages.FreeBothHands();
        var entry = board.Entry(salve)!;
        Assert.That((entry.Castable, entry.Group, entry.ActionCost, entry.Name), Is.EqualTo((true, ActionMenuGroup.Items, 1, "Greater Salve of Antiparalysis")));
        board.Controller.BeginSkill(salve);
        Assert.That(board.Highlighted, Is.EquivalentTo(new[] { board.Ally.GridPosition }));
        await board.Act(() => board.Controller.TileClicked(board.Ally.GridPosition));
        Assert.That((board.Ally.Conditions.HasCondition(Condition.Petrified), board.Hero.Actions.TotalActionsRemaining, board.Entry(salve)), Is.EqualTo((false, 2, (SkillEntryView?)null)));
    }

    [Test]
    public void ADyingAllyCannotBeShakenAwake()
    {
        using var board = new Board(PresetCharacters.BuildPlayer(6));
        board.Ally.Health.TakeDamage(new DamageResult { TotalDamage = board.Ally.Health.CurrentHP + board.Ally.Health.TempHP, DamageType = DamageType.Slashing });
        Assert.That(board.Ally.Conditions.HasCondition(Condition.Dying), Is.True);
        Assert.That(board.Entry(WakeAction.Id), Is.Null);
    }

    [Test]
    public async Task FascinationBlocksConcentrateActionsNotAboutItsSubject()
    {
        var wizard = PresetCharacters.BuildFreeplay(new Ungilded.Freeplay.FreeplayBuild { HeroId = "fenwick",
            Picks = [new(2, Ungilded.Freeplay.FreeplayOptions.Class, "reach-spell")] }, 2);
        using var board = new Board(wizard);
        Assert.That(board.Entry("reach-spell")?.Castable, Is.True, "Reach Spell (concentrate, no target) before the fascination");
        board.Hero.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Fascinated), source: board.Subject);

        var reach = board.Entry("reach-spell");
        Assert.That(reach!.Castable, Is.False);
        Assert.That(reach.UnavailableReason, Is.EqualTo(Fascinated), "the menu shows Core's reason");

        var recall = board.Entry("recall-knowledge");
        Assert.That(recall, Is.Not.Null);
        Assert.That(recall!.Castable, Is.True, "a targeted concentrate action is judged once its target is picked");
        board.Controller.BeginSkill("recall-knowledge");
        Assert.That(board.Controller.Mode, Is.EqualTo(PlayerTurnMode.SelectingSkillTarget));
        Assert.That(board.Highlighted, Is.EquivalentTo(new[] { board.Subject.GridPosition }), "the board offers only the subject");
        board.Controller.Cancel();
        Assert.That(await board.Session.PlayerActions.ExecuteSkillAction(board.Hero, "recall-knowledge", board.Other.GridPosition),
            Is.EqualTo(ActionExecutionResult.Rejected), "the other foe is not the subject");
        Assert.That(new RecallKnowledgeAction().GetValidationErrorMessage(board.Hero, board.Other), Is.EqualTo(Fascinated));
        board.Runtime.Random.EnqueueD20(10);
        Assert.That(await board.Session.PlayerActions.ExecuteSkillAction(board.Hero, "recall-knowledge", board.Subject.GridPosition),
            Is.EqualTo(ActionExecutionResult.Completed), "Recall Knowledge about the subject");
    }
}
