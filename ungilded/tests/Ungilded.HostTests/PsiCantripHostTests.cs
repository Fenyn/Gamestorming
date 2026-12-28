using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.Rules;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>The psychic's unique psi cantrips, the later amps and the magus's studious spells.</summary>
public partial class ClassRulesHostTests
{
    private static int Value(ICharacter c, ConditionDefinition condition) => c.Conditions.GetConditionValue(condition);

    // Forbidden Thought

    [TestCase("strike", true)] [TestCase("stride", false)]
    public async Task ForbiddenThoughtAnswersOnlyTheLockedAction(string locked, bool hurts)
    {
        using var board = new Board(Hero("vasska", 5));
        Assert.That(await board.Use(ForbiddenThought.Id, board.Foe, locked), Is.EqualTo(ActionExecutionResult.Completed));
        board.Hero.Actions.RefillActions();
        Assert.That((board.Can(ForbiddenThought.Id, board.Foe), board.Can(ForbiddenThought.Id, board.Second)), Is.EqualTo((false, true)), "immune for a minute");
        await Commit(board, new StrikeAction());
        Assert.That(board.Lost(board.Foe), Is.Zero, "not yet the foe's turn");
        while (board.Session.CurrentActor != board.Foe) board.Runtime.World.Turns.EndTurn();
        board.D20(10, 10);
        await Commit(board, new StrikeAction());
        Assert.That(board.Lost(board.Foe) > 0, Is.EqualTo(hurts));
        int lost = board.Lost(board.Foe);
        await Commit(board, new StrikeAction());
        Assert.That(board.Lost(board.Foe), Is.EqualTo(lost), "once");
    }

    private static async Task Commit(Board board, BaseAction action)
    {
        board.Foe.Actions.RefillActions();
        action.Runtime = board.Runtime; action.CommitCost(board.Foe);
        await board.Runtime.Lifetime.DrainAsync();
    }

    [TestCase(ForbiddenThought.Id, 0)] [TestCase(ForbiddenThought.Amped, 1)]
    public async Task AnAmpedForbiddenThoughtStuns(string id, int stunned)
    {
        using var board = new Board(Hero("vasska", 5));
        await board.Use(id, board.Foe, "strike");
        while (board.Session.CurrentActor != board.Foe) board.Runtime.World.Turns.EndTurn();
        board.D20(2);
        await Commit(board, new StrikeAction());
        Assert.That(Value(board.Foe, ConditionDatabase.Instance.Stunned), Is.EqualTo(stunned));
    }

    // Shatter Mind

    [TestCase(5, false)] [TestCase(6, true)]
    public void ShatterMindArrivesAtSixthLevel(int level, bool known)
    {
        var hero = Hero("vasska", level);
        Assert.That(hero.Spellcasting.Cantrips.Count(s => s.SpellId == ShatterMind.Id), Is.EqualTo(known ? 1 : 0));
        Assert.That(hero.Spellcasting.LeveledSpells.Count(s => s.SpellId == ShatterMind.Amped), Is.EqualTo(known ? 1 : 0));
        Assert.That(FreeplaySpellbook.Assigned(hero, 0).Count(s => s.SpellId != ShatterMind.Id), Is.EqualTo(FreeplaySpellbook.Assigned(Hero("vasska", 1), 0).Count));
    }

    [Test]
    public async Task ShatterMindSparesAlliesInTheCone()
    {
        using var board = new Board(Hero("vasska", 6));
        board.Runtime.MovementPolicy.Grid.MoveCreature(board.Ally, new PF2eVec(6, 4));
        board.D20(2, 2, 2, 2);
        var result = await board.Session.PlayerActions.Spells.ExecuteCast(board.Hero, ShatterMind.Id, -1, new PF2eVec(5, 4));
        await board.Runtime.Lifetime.DrainAsync();
        Assert.That(result, Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Lost(board.Foe), Is.InRange(3, 24));
        Assert.That(board.Lost(board.Ally), Is.Zero);
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(3));
    }

    [TestCase(0, 9)] [TestCase(1, 4)]
    public async Task TheAmpWidensTheConeAndLeavesFoesStupefied(int cone, int reach)
    {
        using var board = new Board(Hero("vasska", 6));
        board.Runtime.MovementPolicy.Grid.MoveCreature(board.Second, new PF2eVec(13, 4));
        var tiles = board.Session.PlayerActions.Spells;
        board.D20(5, 5);
        Assert.That(await tiles.ExecuteCast(board.Hero, ShatterMind.Amped, cone, new PF2eVec(5, 4)), Is.EqualTo(ActionExecutionResult.Completed));
        await board.Runtime.Lifetime.DrainAsync();
        Assert.That(board.Lost(board.Second) > 0, Is.EqualTo(reach >= 9));
        Assert.That(Value(board.Foe, ConditionDatabase.Instance.Stupefied), Is.InRange(1, 2));
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(2));
    }

    // Contagious Idea

    [TestCase(ContagiousIdea.Id, 5, 0)] [TestCase(ContagiousIdea.Amped, 10, 10)]
    public async Task APleasantThoughtSpreads(string id, int second, int third)
    {
        using var board = new Board(Hero("vasska", 10));
        board.Picks[board.Action(id).ActionName] = "Spread the thought";
        var order = new Queue<ICharacter>([board.Foe, board.Second]);
        board.Session.PlayerActions.FighterFeatTargetChooser = (_, offered) => { board.Asked = offered; return Task.FromResult(order.Dequeue()); };
        Assert.That(await board.Use(id, board.Ally, "pleasant"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That((board.Ally.Health.TempHP, board.Foe.Health.TempHP, board.Second.Health.TempHP), Is.EqualTo((second, second, third)));
        Assert.That(board.Asked, Has.No.Member(board.Hero).And.No.Member(board.Ally));
    }

    [TestCase(20, 0, true)] [TestCase(2, 2, false)]
    public async Task ATerrifyingThoughtFrightensOrLeavesImmunity(int d20, int atLeast, bool immune)
    {
        using var board = new Board(Hero("vasska", 10));
        board.Picks["Contagious Idea"] = "Stop here";
        board.D20(d20);
        await board.Use(ContagiousIdea.Id, board.Foe, "terrifying");
        Assert.That(Value(board.Foe, ConditionDatabase.Instance.Frightened), Is.GreaterThanOrEqualTo(atLeast));
        Assert.That(TemporaryImmunityRules.IsImmune(board.Foe, ContagiousIdea.Id), Is.EqualTo(immune));
        Assert.That(board.Lost(board.Second), Is.Zero);
        Assert.That(Value(board.Second, ConditionDatabase.Instance.Frightened), Is.Zero);
    }

    [Test]
    public async Task BackingOutOfTheSecondCreatureCostsNothing()
    {
        using var board = new Board(Hero("vasska", 10));
        board.Picks["Contagious Idea"] = "Spread the thought";
        board.Session.PlayerActions.FighterFeatTargetChooser = (_, _) => Task.FromResult<ICharacter>(null!);
        Assert.That(await board.Use(ContagiousIdea.Id, board.Foe, "terrifying"), Is.EqualTo(ActionExecutionResult.Rejected));
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(3));
    }

    // Amped Message

    [Test]
    public void AttacksJoinTheMessageAtFourthRank()
        => Assert.That((PsychicActions.MessagesOf(Hero("vasska", 6)).Count, PsychicActions.MessagesOf(Hero("vasska", 7)).Count), Is.EqualTo((2, 5)));

    [TestCase("strike")] [TestCase("shove")] [TestCase("trip")]
    public async Task AnAmpedMessageLetsTheAllyAttackWithoutPenalty(string way)
    {
        using var board = new Board(Hero("vasska", 7));
        board.Runtime.MovementPolicy.Grid.MoveCreature(board.Ally, new PF2eVec(5, 5));
        board.Ally.Combat.SetAttackCount(2);
        board.D20(20, 20);
        Assert.That(await board.Use("amped-message", board.Ally, way), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Asked, Is.EquivalentTo(new[] { board.Foe, board.Second }));
        Assert.That((board.Ally.Combat.AttacksMadeThisTurn, board.Ally.Actions.ReactionAvailable, board.Ally.Actions.TotalActionsRemaining), Is.EqualTo((2, false, 3)));
        var hit = board.Asked![^1];
        Assert.That(way switch
        {
            "strike" => board.Lost(hit) > 0,
            "trip" => hit.Conditions.HasCondition(Condition.Prone),
            _ => AreaCalculator.GetPF2eDistance(board.Ally.GridPosition, 1, hit.GridPosition, 1) > 1,
        }, Is.True);
    }

    // Studious Spells

    [TestCase(6, "blur", 1)] [TestCase(7, "blur", 0)] [TestCase(7, "force-barrage", 1)]
    public void ArcaneCascadeIsFreeAfterAStudiousSpell(int level, string spell, int cost)
    {
        using var board = new Board(Hero("sera", level));
        Assert.That(PF2e.Spellcasting.Catalog.SpellCatalog.TryCreate(spell, out var cast), Is.True);
        cast.Runtime = board.Runtime;
        board.Hero.Spellcasting.LearnSpell(cast); board.Hero.Spellcasting.PrepareSpells([cast]);
        board.Hero.Actions.RefillActions();
        cast.Execute(board.Hero, spell == "blur" ? board.Hero : board.Foe);
        var cascade = board.Action("arcane-cascade");
        Assert.That(SpellCastHistory.LastAction(board.Hero), Is.Not.Null);
        Assert.That(cascade.CostNow(board.Hero).ActionCount, Is.EqualTo(cost));
        int before = board.Hero.Actions.TotalActionsRemaining;
        Assert.That(board.Use("arcane-cascade").Result, Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(before - board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(cost));
        Assert.That(cascade.CostNow(board.Hero).ActionCount, Is.EqualTo(1));
    }

    [Test]
    public void TheMagusMayPrepareItsStudiousSpells()
    {
        var pool = FreeplaySpellbook.Pool(Hero("sera", 7), 2).Select(s => s.SpellId).ToList();
        Assert.That(pool, Has.Member("blur").And.Member("gecko-grip"));
    }
}
