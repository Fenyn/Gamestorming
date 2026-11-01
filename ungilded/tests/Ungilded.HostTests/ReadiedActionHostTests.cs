using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

[TestFixture, NonParallelizable]
public class ReadiedActionHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();
    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Enemy;
        public readonly List<ReactionPromptView> Prompts = new();
        public readonly List<BattleEvent> Events = new();
        public EncounterRuntime Runtime => Session.Runtime!;
        private readonly IDisposable entered;
        public Board(bool cleric = false)
        {
            Hero = cleric ? PresetCharacters.BuildTharr(6) : PresetCharacters.BuildPlayer(6);
            Enemy = PresetCharacters.BuildRecruit(1, teamId: 2); Enemy.Name = "Trigger enemy";
            Session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                Party = { (Hero, new PF2eVec(2, 2)) }, Enemies = { (Enemy, new PF2eVec(3, 2)) } });
            entered = Runtime.Enter();
            Hero.Health.GrantTempHP(1000); Enemy.Health.GrantTempHP(1000);
            Session.SetPresenter(evt => { Events.Add(evt); return Task.CompletedTask; });
            Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { Hero, Enemy });
        }
        public void Choose(string action, string? target = null)
        {
            Session.ReactionPromptHandler = view =>
            {
                Prompts.Add(view);
                if (view.ReactionName == "Ready action") view.Choice.Index = view.Options.ToList().IndexOf(action);
                else if (view.ReactionName == "Ready trigger") view.Choice.Index = 2;
                else if (view.ReactionName == "Readied target") view.Choice.Index = view.Options.ToList().IndexOf(target ?? Enemy.Name);
                else return Task.FromResult(view.ReactionName == "Readied action");
                return Task.FromResult(view.Choice.Index >= 0);
            };
        }
        public void Dispose() { Session.Teardown(); entered.Dispose(); }
    }

    [Test]
    public void OptionsAreFreshNativeActionsAndIncludeOneActionSpellVariants()
    {
        using var board = new Board(cleric: true);
        board.Hero.Features.GrantFeature(new ExactingStrikeFeature());
        var options = ReadyRules.Choices(board.Runtime).Options(board.Hero);
        Assert.That(options.Any(option => option.Name == "Stride"), Is.True);
        Assert.That(options.Any(option => option.Name == "Step"), Is.True);
        Assert.That(options.Any(option => option.Name.StartsWith("Heal (")), Is.True);
        foreach (var option in options)
        {
            var action = option.CreateAction(); var second = option.CreateAction();
            Assert.That(action, Is.Not.SameAs(second));
            Assert.That(action.SupportsExplicitExecutionResults, Is.True);
            Assert.That(action is IRequiresOwnTurnAction || action.Traits?.HasTraitById("press") == true, Is.False);
            Assert.That(action.IsFreeAction || action.Cost.ActionCount == 1, Is.True);
        }
    }

    [Test]
    public async Task RealEnemyActionPromptsAndExecutesAReadiedStrikeAtItsCapturedMap()
    {
        using var board = new Board(); board.Choose("Strike");
        board.Runtime.Random.EnqueueD20(10); board.Runtime.Random.EnqueueDie(3);
        await new StrikeAction().ExecuteWithResultAsync(board.Hero, board.Enemy);
        var strikes = new List<StrikeContext>(); board.Runtime.Events.StrikeResolved += resolved => strikes.Add(resolved.Context);
        Assert.That(await new ReadyAction().ExecuteWithResultAsync(board.Hero), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.Zero);
        board.Runtime.Random.EnqueueD20(15, 1); board.Runtime.Random.EnqueueDie(3);
        await new StrikeAction().ExecuteWithResultAsync(board.Enemy, board.Hero);
        var ready = strikes.Single(strike => strike.Attacker == board.Hero);
        Assert.That(ready.MAP, Is.EqualTo(-5));
        Assert.That(ready.SourceAction.IsReaction, Is.True);
        Assert.That(board.Hero.Actions.ReactionAvailable, Is.False);
        Assert.That(board.Prompts.Select(view => view.ReactionName), Does.Contain("Ready action"));
        Assert.That(board.Prompts.Select(view => view.ReactionName), Does.Contain("Ready trigger"));
        Assert.That(board.Prompts.Select(view => view.ReactionName), Does.Contain("Readied target"));
        Assert.That(board.Events.Any(evt => evt.Type == BattleEventType.AttackRolled && evt.Source == board.Hero), Is.True);
    }

    [Test]
    public async Task ReadiedHealUsesItsAllocatedFontSlotAndReactionWithoutNormalActions()
    {
        using var board = new Board(cleric: true); board.Choose("Heal (Touch)", board.Hero.Name);
        board.Hero.Health.SetCurrentHP(board.Hero.Health.MaxHP - 15);
        int font = board.Hero.Spellcasting.DivineFont.CurrentSlots;
        Assert.That(await new ReadyAction().ExecuteWithResultAsync(board.Hero), Is.EqualTo(ActionExecutionResult.Completed));
        int actions = board.Hero.Actions.TotalActionsRemaining;
        board.Runtime.Random.EnqueueDie(3, 3, 3); board.Runtime.Random.EnqueueD20(1);
        await new StrikeAction().ExecuteWithResultAsync(board.Enemy, board.Hero);
        Assert.That(board.Hero.Spellcasting.DivineFont.CurrentSlots, Is.EqualTo(font - 1));
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(actions));
        Assert.That(board.Hero.Actions.ReactionAvailable, Is.False);
        Assert.That(SpellCastHistory.Last(board.Hero).Action.IsReaction, Is.True);
        Assert.That(SpellCastHistory.Last(board.Hero).Rank, Is.EqualTo(3));
        Assert.That(board.Events.Any(evt => evt.Type == BattleEventType.SpellCast && evt.Source == board.Hero), Is.True);
        Assert.That(board.Events.Any(evt => evt.Type == BattleEventType.Healed && evt.Target == board.Hero), Is.True);
        Assert.That(board.Hero.Spellcasting.LeveledSpells.Where(spell => spell.Spell.Identity == DivineSpellCatalog.HealIdentity)
            .All(spell => !spell.IsReaction), Is.True, "the canonical prepared spells remain unchanged");
    }

    [Test]
    public async Task ReadiedStrideChoosesItsDestinationAtTheTriggerAndPresentsNativeMovement()
    {
        using var board = new Board(); board.Choose("Stride");
        var destination = new PF2eVec(4, 3);
        board.Session.PlayerActions.ForcedMovementDestinationChooser = (_, _, tiles) =>
        { Assert.That(tiles, Does.Contain(destination)); return Task.FromResult<PF2eVec?>(destination); };
        Assert.That(await new ReadyAction().ExecuteWithResultAsync(board.Hero), Is.EqualTo(ActionExecutionResult.Completed));
        await new StrikeAction().ExecuteWithResultAsync(board.Enemy, board.Hero);
        Assert.That(board.Hero.GridPosition, Is.EqualTo(destination));
        Assert.That(board.Hero.Actions.ReactionAvailable, Is.False);
        Assert.That(board.Events.Any(evt => evt.Type == BattleEventType.MovementCompleted && evt.Source == board.Hero), Is.True);
    }

    [Test]
    public async Task EdictQualificationIsAnExplicitPlayerDecision()
    {
        using var board = new Board(cleric: true);
        var choices = ReadyRules.Choices(board.Runtime);
        board.Session.ReactionPromptHandler = view =>
        { Assert.That(view.ReactionName, Is.EqualTo("Swear Oath")); Assert.That(view.Description, Is.Not.Empty); return Task.FromResult(false); };
        Assert.That(await choices.QualifiesForEdict(board.Hero, new StrikeAction()), Is.False);
        board.Session.ReactionPromptHandler = _ => Task.FromResult(true);
        Assert.That(await choices.QualifiesForEdict(board.Hero, new StrikeAction()), Is.True);
    }

    [Test]
    public async Task BasicReadyIsAPlayableHostCommandAndAdvancesExactlyOnceAfterCommandCompletion()
    {
        using var board = new Board(); board.Choose("Strike");
        var ready = board.Session.PlayerActions.GetSkillEntries(board.Hero).Single(entry => entry.ActionId == "ready");
        Assert.That(ready.Castable, Is.True); Assert.That(ready.ActionCost, Is.EqualTo(2));
        var command = new TaskCompletionSource<ActionExecutionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
        var enemyStarted = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        bool selected = false;
        async Task Execute()
        {
            try { command.TrySetResult(await board.Session.PlayerActions.ExecuteSelfSkill(board.Hero, "ready")); }
            catch (Exception error) { command.TrySetException(error); }
        }
        board.Session.PlayerTurnStarted += actor => { if (actor == board.Hero && !selected) { selected = true; _ = Execute(); } };
        board.Session.EventPresented += evt => { if (evt.Type == BattleEventType.TurnStarted && evt.Source == board.Enemy) enemyStarted.TrySetResult(true); };
        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await command.Task.WaitAsync(TimeSpan.FromSeconds(5)), Is.EqualTo(ActionExecutionResult.Completed));
            Assert.That(await enemyStarted.Task.WaitAsync(TimeSpan.FromSeconds(5)), Is.True);
            Assert.That(board.Events.Where(evt => evt.Type == BattleEventType.TurnStarted).Take(2).Select(evt => evt.Source),
                Is.EqualTo(new ICharacter[] { board.Hero, board.Enemy }));
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    [Test]
    public async Task HostSwearOathCastsAndItsNextTurnSustainChipRefundsFocus()
    {
        using var board = new Board(cleric: true); board.Choose("Strike");
        var oath = PF2e.Spellcasting.Catalog.Spells.Domains.EarthDutyDomainSpells.SwearOath();
        FocusSpellGrantRules.Grant(board.Hero, oath, this);
        int focus = board.Hero.Spellcasting.CurrentFocusPoints;
        var choose = board.Session.ReactionPromptHandler!;
        board.Session.ReactionPromptHandler = view => view.ReactionName == "Swear Oath" ? Task.FromResult(true) : choose(view);
        Assert.That(await board.Session.PlayerActions.ExecuteCast(board.Hero, oath.SpellId, 0, null), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(focus - 1));
        board.Runtime.World.Turns.EndTurn();
        var chip = board.Session.PlayerActions.GetSkillEntries(board.Hero).Single(entry => entry.ActionId == "sustain-swear-oath");
        Assert.That(chip.Castable, Is.True); Assert.That(chip.ActionCost, Is.EqualTo(1));
        Assert.That(await board.Session.PlayerActions.ExecuteSelfSkill(board.Hero, chip.ActionId), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(focus));
        Assert.That(board.Session.PlayerActions.GetSkillEntries(board.Hero).Any(entry => entry.ActionId == "sustain-swear-oath"), Is.False);
    }

    [Test]
    public async Task TeardownCancelsAnUnansweredPromptAndRemovesOnlyItsOwnChoiceHandlers()
    {
        using var first = new Board();
        var choices = ReadyRules.Choices(first.Runtime); int actions = first.Hero.Actions.TotalActionsRemaining;
        var answer = new TaskCompletionSource<bool>(); first.Session.ReactionPromptHandler = _ => answer.Task;
        var pending = new ReadyAction().ExecuteWithResultAsync(first.Hero);
        Assert.That(pending.IsCompleted, Is.False);
        first.Session.Teardown();
        Assert.That(async () => await pending, Throws.InstanceOf<OperationCanceledException>());
        answer.SetResult(true);
        Assert.That(choices.Options, Is.Null); Assert.That(choices.SelectTarget, Is.Null);
        Assert.That(first.Hero.Actions.TotalActionsRemaining, Is.EqualTo(actions));
        using var second = new Board();
        Assert.That(ReadyRules.Choices(second.Runtime).Options(second.Hero), Is.Not.Empty);
    }
}
