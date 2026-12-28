using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// The forecast while a feat's picker is open: the Strike from the hovered square (Skirmish Strike), nothing
/// after the Strike resolved, the Sneak before Underhanded Assault's Strike, and Dimensional Assault's landing.
/// </summary>
[TestFixture, NonParallelizable]
public class FeatPickerForecastHostTests
{
    [OneTimeSetUp]
    public void LoadPacks() => HostData.EnsureLoaded();

    /// <summary>One encounter whose runtime stays entered for the test until disposal.</summary>
    private sealed class Board : IDisposable
    {
        public readonly BattleGrid Grid = BattleGrid.CreateFlat(9, 5);
        public readonly EngineEncounterScope Scope;
        public readonly PlayerActionExecutor Executor;
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Rat;
        private readonly IDisposable _entered;

        public Board(PF2eCharacter hero, PF2eVec heroAt, PF2eVec ratAt, PF2eVec? allyAt)
        {
            Scope = new EngineEncounterScope(Grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
            _entered = Scope.Runtime.Enter();
            Hero = hero;
            Rat = PrologueCast.BuildFriend(teamId: 2);
            Grid.PlaceCreature(Hero, heroAt);
            Grid.PlaceCreature(Rat, ratAt);
            Scope.Registry.Register(Hero);
            Scope.Registry.Register(Rat);
            if (allyAt is { } at)
            {
                var ally = PrologueCast.BuildFriend(teamId: 1);
                Grid.PlaceCreature(ally, at);
                Scope.Registry.Register(ally);
            }
            Rat.Health.GrantTempHP(1000);
            Executor = new PlayerActionExecutor(new BattleRunner(Scope.Runtime), Grid, PresetSpells.Get);
            Hero.Actions.RefillActions();
        }

        public void Dispose()
        {
            _entered.Dispose();
            Scope.Dispose();
        }
    }

    private static async Task<StrikeContext?> Recording(Func<Task> run)
    {
        StrikeContext? strike = null;
        void Record(StrikeStatEvent e) => strike ??= e.Context;
        StrikeResolver.OnStrikeResolved += Record;
        try { await run(); }
        finally { StrikeResolver.OnStrikeResolved -= Record; }
        return strike;
    }

    [Test]
    public async Task SkirmishStrike_DestinationHoverForecastsTheHoveredSquare()
    {
        var hero = PrologueCast.BuildPlayer();
        hero.Features.GrantFeature(RogueFeatCatalog.Create("skirmish-strike"));
        using var board = new Board(hero, new PF2eVec(0, 2), new PF2eVec(2, 2), new PF2eVec(3, 2));
        var flank = new PF2eVec(1, 2);
        var side = new PF2eVec(1, 1);
        var action = hero.Features.GetAllGrantedActions().OfType<SkirmishStrikeAction>().First();
        var core = CombatPreviewCalculator.CalculateOpeningStrikePreview(hero, board.Rat, action, side);

        Forecast? onFlank = null, onSide = null;
        int asked = 0;
        Task<string> Order(ICharacter _, string __, IReadOnlyList<string> ___) => Task.FromResult("Step then Strike");
        Task<PF2eVec?> Destination(ICharacter actor, ICharacter target, IReadOnlyList<PF2eVec> squares)
        {
            asked++;
            onFlank = board.Executor.GetFeatChoicePreview(actor, flank, null);
            onSide = board.Executor.GetFeatChoicePreview(actor, side, null);
            return Task.FromResult<PF2eVec?>(side);
        }
        board.Scope.Runtime.Choices.OptionRequested += Order;
        board.Scope.Runtime.Choices.DestinationRequested += Destination;
        StrikeContext? strike;
        try
        {
            board.Scope.Runtime.Random.EnqueueD20(8);
            strike = await Recording(async () => Assert.That(
                await board.Executor.ExecuteSkillAction(hero, "skirmish-strike", board.Rat.GridPosition), Is.EqualTo(ActionExecutionResult.Completed)));
        }
        finally
        {
            board.Scope.Runtime.Choices.OptionRequested -= Order;
            board.Scope.Runtime.Choices.DestinationRequested -= Destination;
        }

        Assert.That(asked, Is.EqualTo(1));
        Assert.That(onFlank, Is.Not.Null);
        Assert.That(onSide, Is.Not.Null);
        Assert.That(Mods(onFlank!).Any(m => m.Label.StartsWith("Off-guard (Flanking")), Is.True, Text(onFlank));
        Assert.That(Mods(onSide!).Any(m => m.Label.StartsWith("Off-guard (Flanking")), Is.False, Text(onSide));
        Assert.That(onSide.Deciding!.RollBonus, Is.EqualTo(core.TotalAttackBonus));
        Assert.That(hero.GridPosition, Is.EqualTo(side));
        Assert.That(strike, Is.Not.Null);
        Assert.That(onSide.Deciding.RollBonus, Is.EqualTo(strike!.EffectiveBonus), "the hovered square's forecast is the Strike made from it");
        Assert.That(Mods(onSide).Count, Is.EqualTo(strike.AttackBreakdown.Count + strike.DefenseBreakdown.Count));
    }

    [Test]
    public async Task SkirmishStrike_StepAfterTheStrikeForecastsNothing()
    {
        var hero = PrologueCast.BuildPlayer();
        hero.Features.GrantFeature(RogueFeatCatalog.Create("skirmish-strike"));
        using var board = new Board(hero, new PF2eVec(1, 2), new PF2eVec(2, 2), null);
        Forecast? afterStrike = null;
        bool asked = false;
        Task<string> Order(ICharacter _, string __, IReadOnlyList<string> ___) => Task.FromResult("Strike then Step");
        Task<PF2eVec?> Destination(ICharacter actor, ICharacter target, IReadOnlyList<PF2eVec> squares)
        {
            asked = true;
            // (1,1) is next to the rat, so only the resolved Strike stops a forecast there.
            Assert.That(squares, Does.Contain(new PF2eVec(1, 1)));
            afterStrike = board.Executor.GetFeatChoicePreview(actor, new PF2eVec(1, 1), null);
            return Task.FromResult<PF2eVec?>(null);
        }
        board.Scope.Runtime.Choices.OptionRequested += Order;
        board.Scope.Runtime.Choices.DestinationRequested += Destination;
        try
        {
            board.Scope.Runtime.Random.EnqueueD20(8);
            await board.Executor.ExecuteSkillAction(hero, "skirmish-strike", board.Rat.GridPosition);
        }
        finally
        {
            board.Scope.Runtime.Choices.OptionRequested -= Order;
            board.Scope.Runtime.Choices.DestinationRequested -= Destination;
        }
        Assert.That(asked, Is.True, "the Step after the Strike asks for a square");
        Assert.That(afterStrike, Is.Null, "the Strike already resolved");
    }

    [Test]
    public void UnderhandedAssault_ForecastLeadsWithTheSneak()
    {
        var hero = PrologueCast.BuildPlayer();
        hero.Skills.SetProficiency(Skill.Stealth, ProficiencyLevel.Trained);
        hero.Features.GrantFeature(RogueFeatCatalog.Create("underhanded-assault"));
        using var board = new Board(hero, new PF2eVec(0, 2), new PF2eVec(3, 2), new PF2eVec(4, 2));
        var spatial = board.Scope.Runtime.Spatial;
        var previous = spatial.GetTileCover;
        spatial.GetTileCover = (_, _, _) => CoverLevel.Standard;
        try
        {
            var forecast = board.Executor.GetAbilityTargetPreview(hero, "underhanded-assault", board.Rat.GridPosition);
            Assert.That(forecast, Is.Not.Null);
            var sneak = forecast!.Rolls[0];
            var chips = sneak.Ledger.Mods.Select(m => $"{m.Label} {ForecastText.Signed(m.Value)}").ToList();
            Assert.That(forecast.Rolls.Count, Is.EqualTo(2));
            Assert.That(sneak.Label, Is.EqualTo("Sneak"));
            Assert.That(sneak.Ledger.RollLabel, Is.EqualTo("Stealth"));
            Assert.That(forecast.Rolls[1].GatedBy, Is.EqualTo("Sneak"));
            Assert.That(forecast.Rolls[1].Ledger.Gate?.Label, Is.EqualTo("Sneak"));
            Assert.That(chips, Does.Contain("Underhanded Assault -2"), string.Join(", ", chips));
            Assert.That(chips, Does.Contain("Cover +2"), string.Join(", ", chips));
        }
        finally { spatial.GetTileCover = previous; StealthRules.Reveal(hero); }
    }

    [Test]
    public async Task DimensionalAssault_ForecastsAndStrikesFromTheLandingSquare()
    {
        var magus = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find("sera")!, 1);
        // Two squares beside the rat are nearest. The first is (4,1); the ally on it moves the landing to (4,2),
        // across the rat from a second ally, so the landing flanks and the start does not.
        using var board = new Board(magus, new PF2eVec(2, 2), new PF2eVec(5, 2), new PF2eVec(4, 1));
        var flanker = PrologueCast.BuildFriend(teamId: 1);
        board.Grid.PlaceCreature(flanker, new PF2eVec(6, 2));
        board.Scope.Registry.Register(flanker);
        var forecast = board.Executor.GetAbilityTargetPreview(magus, "dimensional-assault", board.Rat.GridPosition);
        Assert.That(forecast, Is.Not.Null);
        Assert.That(forecast!.Hover, Does.Contain("the square the action moves you to"));
        Assert.That(Mods(forecast).Any(m => m.Label.StartsWith("Off-guard (Flanking")), Is.True, Text(forecast));
        Assert.That(magus.GridPosition, Is.EqualTo(new PF2eVec(2, 2)), "the forecast does not move the magus");

        board.Scope.Runtime.Random.EnqueueD20(8);
        var strike = await Recording(async () => Assert.That(
            await board.Executor.ExecuteSkillAction(magus, "dimensional-assault", board.Rat.GridPosition), Is.EqualTo(ActionExecutionResult.Completed)));
        Assert.That(magus.GridPosition, Is.EqualTo(new PF2eVec(4, 2)), "the magus lands on the forecast square");
        Assert.That(strike, Is.Not.Null);
        Assert.That(forecast.Deciding!.RollBonus, Is.EqualTo(strike!.EffectiveBonus));
        Assert.That(Mods(forecast).Count, Is.EqualTo(strike.AttackBreakdown.Count + strike.DefenseBreakdown.Count));
    }

    /// <summary>The Strike row's ledger modifiers.</summary>
    private static IReadOnlyList<LedgerMod> Mods(Forecast forecast) => forecast.Deciding!.Ledger.Mods;

    private static string Text(Forecast forecast)
        => string.Join(", ", Mods(forecast).Select(m => $"{m.Label} {ForecastText.Signed(m.Value)}"));
}
