using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Utilities;
using PF2e.Spellcasting.Catalog;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>A rat swarm on a hero's square: each action takes the creature it can target, and the player can choose either one.</summary>
[TestFixture, NonParallelizable]
public class SharedSquareHostTests
{
    private static readonly PF2eVec Both = new(4, 4), SwarmOnly = new(5, 5);
    private static EnemyDefinition _swarm = null!;

    [OneTimeSetUp]
    public void Load()
    {
        HostData.EnsureLoaded();
        var loader = new PackLoader(HostData.PacksRoot);
        loader.LoadAll();
        _swarm = loader.Creatures.First(c => c.CreatureName == "Rat Swarm");
    }

    private sealed class Board : IDisposable
    {
        public readonly BattleGrid Grid = BattleGrid.CreateFlat(12, 10);
        public readonly EngineEncounterScope Scope;
        public readonly PF2eCharacter Under, Beside, Swarm;
        public readonly PlayerActionExecutor Executor;
        public readonly PlayerTurnController Controller;
        private readonly IDisposable _entered;

        public Board()
        {
            Scope = new EngineEncounterScope(Grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
            _entered = Scope.Runtime.Enter();
            Under = Place(PrologueCast.BuildFriend(teamId: 1), Both);
            Beside = Place(PrologueCast.BuildPlayer(teamId: 1), new PF2eVec(3, 4));
            Swarm = Place(CreatureFactory.Create(_swarm, 2), Both);
            var fireball = SpellCatalog.Create("fireball");
            Executor = new PlayerActionExecutor(new BattleRunner(Scope.Runtime), Grid, id => id == "fireball" ? fireball : null);
            Controller = new PlayerTurnController(Executor);
            Beside.Actions!.RefillActions();
        }

        private PF2eCharacter Place(PF2eCharacter creature, PF2eVec at)
        {
            Grid.PlaceCreature(creature, at);
            Scope.Registry.Register(creature);
            return creature;
        }

        public void Dispose()
        {
            _entered.Dispose();
            Scope.Dispose();
        }
    }

    [Test]
    public void PointingAtASpriteChoosesItAndTheKeySwitches()
    {
        using var board = new Board();
        var shared = board.Executor.Shared;
        shared.Point(Both, null);
        Assert.That(shared.At(Both), Is.EqualTo(board.Under), "the ground means the hero");
        shared.Point(Both, board.Swarm);
        Assert.That(shared.At(Both), Is.EqualTo(board.Swarm));
        shared.Point(Both, null);
        Assert.That(shared.At(Both), Is.EqualTo(board.Swarm), "the choice stays while the pointer is on the square");
        Assert.That((shared.Switch(), shared.At(Both)), Is.EqualTo((true, (ICharacter)board.Under)));
        Assert.That((shared.Switch(), shared.At(Both)), Is.EqualTo((true, (ICharacter)board.Swarm)));
        shared.Point(SwarmOnly, null);
        Assert.That((shared.Switch(), shared.At(SwarmOnly)), Is.EqualTo((false, (ICharacter)board.Swarm)));
        shared.Point(Both, null);
        Assert.That(shared.At(Both), Is.EqualTo(board.Under), "leaving the square drops the choice");
    }

    [Test]
    public void AStrikeOnTheSharedSquareAimsAtTheSwarmEvenOverTheHeroesSprite()
    {
        using var board = new Board();
        Forecast? shown = null;
        board.Controller.AttackPreviewChanged += forecast => shown = forecast;
        board.Controller.BeginTurn(board.Beside);
        board.Executor.Shared.Point(Both, board.Under);
        board.Controller.TileHovered(Both);
        Assert.That(board.Controller.CreatureAt(Both), Is.EqualTo(board.Under));
        Assert.That(board.Controller.CanSwitchCreature, Is.True);

        board.Controller.BeginStrike();
        board.Controller.TileHovered(Both);

        Assert.That(board.Controller.Mode, Is.EqualTo(PlayerTurnMode.SelectingStrike));
        Assert.That(board.Controller.CreatureAt(Both), Is.EqualTo(board.Swarm));
        Assert.That(board.Controller.CanSwitchCreature, Is.False, "a Strike has one target there");
        Assert.That(shown, Is.Not.Null);
    }

    [Test]
    public async Task AStrikeClickedOnTheSharedSquareHitsTheSwarm()
    {
        using var board = new Board();
        ICharacter? struck = null;
        void Record(StrikeStatEvent e) => struck ??= e.Target;
        StrikeResolver.OnStrikeResolved += Record;
        try
        {
            var done = new TaskCompletionSource();
            board.Controller.ActionCompleted += () => done.TrySetResult();
            board.Controller.BeginTurn(board.Beside);
            board.Controller.BeginStrike();
            board.Executor.Shared.Point(Both, board.Under);
            board.Controller.TileClicked(Both);
            await done.Task.WaitAsync(TimeSpan.FromSeconds(10));
        }
        finally { StrikeResolver.OnStrikeResolved -= Record; }
        Assert.That(struck, Is.EqualTo(board.Swarm));
    }

    [Test]
    public void AnAreaOnTheSquareCountsBothCreatures()
    {
        using var board = new Board();
        var forecast = board.Executor.GetSpellTargetPreview(board.Beside, "fireball", -1, SwarmOnly);
        Assert.That(forecast, Is.Not.Null);
        Assert.That(forecast!.OtherTargets, Is.EqualTo(2), "the hero, the caster and the swarm are all in a 20-foot burst");
    }

    [Test]
    public void AHeroInTheSwarmsSpaceCanStrikeIt()
    {
        using var board = new Board();
        board.Under.Actions!.RefillActions();
        Assert.That(board.Executor.GetStrikeTargets(board.Under), Is.EqualTo(new[] { board.Swarm }));
        board.Controller.BeginTurn(board.Under);
        board.Controller.BeginStrike();
        Assert.That(board.Controller.StrikePreview(board.Swarm), Is.Not.Null);
    }

    [Test]
    public async Task ASwallowedHeroCanStrikeTheMonsterAroundThem()
    {
        using var board = new Board();
        // The engine keeps the taking itself to its own monsters' actions.
        var effect = Activator.CreateInstance(typeof(SwallowRules).Assembly.GetType("PF2e.Utilities.SwallowEffect")!, nonPublic: true)!;
        effect.GetType().GetProperty("Name", Any)!.SetValue(effect, "Swallow Whole");
        effect.GetType().GetProperty("Damage", Any)!.SetValue(effect, Array.Empty<(DiceFormula, DamageType)>());
        await (Task<bool>)typeof(SwallowRules).GetMethod("TakeAsync", Any)!.Invoke(null, [board.Swarm, board.Beside, effect, null])!;
        Assert.That(SwallowRules.SwallowerOf(board.Beside), Is.EqualTo(board.Swarm));
        board.Beside.Actions!.RefillActions();
        board.Beside.Equipment!.DropMainHand();
        Assert.That(board.Executor.GetStrikeTargets(board.Beside), Is.EqualTo(new[] { board.Swarm }));
    }

    private const System.Reflection.BindingFlags Any = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.Static
        | System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic;
}
