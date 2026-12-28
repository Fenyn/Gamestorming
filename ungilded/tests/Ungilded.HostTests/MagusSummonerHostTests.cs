using PF2e.Actions;
using PF2e.Companions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Presets;
using Ungilded.Rules;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>The Magus and the Summoner play by the rules of Pathfinder Impossible Magic.</summary>
[TestFixture, NonParallelizable]
public class MagusSummonerHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly BattleGrid Grid = BattleGrid.CreateFlat(16, 9);
        public readonly EngineEncounterScope Scope;
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Foe;
        public readonly EidolonLink? Link;
        private readonly IDisposable _entered;

        public Board(string hero, int level, PF2eVec heroAt, PF2eVec foeAt)
        {
            Scope = new EngineEncounterScope(Grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
            _entered = Scope.Runtime.Enter();
            Hero = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find(hero)!, level);
            Grid.PlaceCreature(Hero, heroAt);
            Scope.Registry.Register(Hero);
            Foe = AddFoe(foeAt);
            if (hero == "hilde")
            {
                Link = new EidolonLink(Hero, Grid, new BattleRunner(Scope.Runtime));
                Scope.SharedHealth.Register(Link);
                Scope.Registry.Register(Link.Eidolon);
            }
            Hero.Actions.RefillActions();
        }

        public PF2eCharacter AddFoe(PF2eVec at)
        {
            var foe = PrologueCast.BuildFriend(teamId: 2);
            foe.Health.OverrideMaxHP(1000);
            foe.Health.SetCurrentHP(1000);
            Grid.PlaceCreature(foe, at);
            Scope.Registry.Register(foe);
            return foe;
        }

        public ClassAction Action(string id) => Hero.Features.GetAllGrantedActions().OfType<ClassAction>().Single(a => a.Spec.Id == id);

        public async Task<ActionExecutionResult> Use(string id, ICharacter? target = null)
        {
            var action = Action(id);
            action.Runtime = Scope.Runtime;
            return await action.ExecuteWithResultAsync(Hero, target!);
        }

        public async Task<StrikeContext> StrikeOf(string id, int d20, ICharacter? target = null)
        {
            StrikeContext? strike = null;
            void Record(StrikeStatEvent e) => strike ??= e.Context;
            StrikeResolver.OnStrikeResolved += Record;
            try
            {
                Scope.Runtime.Random.EnqueueD20(d20);
                Assert.That(await Use(id, target ?? Foe), Is.EqualTo(ActionExecutionResult.Completed), id);
            }
            finally { StrikeResolver.OnStrikeResolved -= Record; }
            Assert.That(strike, Is.Not.Null, id);
            return strike!;
        }

        public void Dispose() { Link?.Dispose(); _entered.Dispose(); Scope.Dispose(); }
    }

    private static Board Sera(int level = 1) => new("sera", level, new(4, 4), new(5, 4));
    /// <summary>The eidolon stands at (3,3), the first free square beside Hilde.</summary>
    private static Board Hilde(int level = 1, PF2eVec? foe = null) => new("hilde", level, new(4, 4), foe ?? new(2, 3));

    [TestCase("sera")] [TestCase("hilde")]
    public void SlotsFollowTheClassTable(string id) => Assert.Multiple(() =>
    {
        foreach (var (level, slots) in new (int, int[])[] { (1, [1, 0]), (2, [2, 0]), (3, [2, 1, 0]), (5, [2, 2, 1, 0]), (10, [2, 2, 2, 2, 2, 0]) })
        {
            var casting = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find(id)!, level).Spellcasting;
            Assert.That(Enumerable.Range(1, slots.Length).Select(casting.GetMaxSlots), Is.EqualTo(slots), $"level {level}");
        }
    });

    [Test]
    public async Task Spellstrike_AddsIgnitionToTheStrike_CountsAsTwoAttacks_AndNeedsARecharge()
    {
        using var board = Sera();
        var hit = await board.StrikeOf("spellstrike", 19);
        Assert.That(hit.DamageResult!.TotalDamage, Is.GreaterThanOrEqualTo(1 + 4 + 2), "longsword, Strength and 2d6 fire");
        Assert.That(board.Hero.Combat.AttacksMadeThisTurn, Is.EqualTo(2));
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(1));
        Assert.That(board.Action("spellstrike").CanPerform(board.Hero, board.Foe), Is.False);
        Assert.That(await board.Use("recharge-spellstrike"), Is.EqualTo(ActionExecutionResult.Completed));
        board.Hero.Actions.RefillActions();
        Assert.That(board.Action("spellstrike").CanPerform(board.Hero, board.Foe), Is.True);
    }

    [TestCase(20, true)] [TestCase(12, false)]
    public async Task OnlyACriticalSpellstrikeLeavesTheFoeBurning(int d20, bool burns)
    {
        using var board = Sera();
        var strike = await board.StrikeOf("spellstrike", d20);
        Assert.That(strike.Degree, Is.EqualTo(burns ? DegreeOfSuccess.CriticalSuccess : DegreeOfSuccess.Success));
        Assert.That(board.Foe.Conditions.HasCondition(Condition.PersistentDamage), Is.EqualTo(burns));
    }

    [Test]
    public async Task ArcaneCascade_AddsSpeedDamageAndSpellResistance_AndNoneOfThemOutsideTheStance()
    {
        using var board = Sera(7);
        var hero = board.Hero;
        int speed = MovementActions.SpeedInTiles(hero);
        int Spell(int damage)
        {
            int before = hero.Health.CurrentHP;
            hero.Health.TakeDamage(new DamageResult { TotalDamage = damage, DamageType = DamageType.Fire, Source = board.Foe, Cause = DamageCause.Spell });
            return before - hero.Health.CurrentHP;
        }
        Assert.That(Spell(10), Is.EqualTo(10));
        Assert.That(await board.Use("arcane-cascade"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(ArcaneCascadeFeature.IsActive(hero), Is.True);
        Assert.That(board.Action("arcane-cascade").CanPerform(hero), Is.False, "already in the stance");
        Assert.That(MovementActions.SpeedInTiles(hero), Is.EqualTo(speed + 1), "+5 feet in armor");
        Assert.That(Spell(10), Is.EqualTo(8), "resistance 2 from 7th level");
        Assert.That(MagusActions.CascadeTypes(hero), Is.EqualTo(new[] { DamageType.Force }), "no spell cast this turn");
    }

    [Test]
    public async Task ForceFang_DealsForceWithoutARoll_AndRechargesSpellstrike()
    {
        using var board = Sera(5);
        WayfarerFeature.State(board.Hero).SpellstrikeReady = false;
        int before = board.Foe.Health.CurrentHP, focus = board.Hero.Spellcasting.CurrentFocusPoints;
        Assert.That(await board.Use("force-fang", board.Foe), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(before - board.Foe.Health.CurrentHP, Is.InRange(4, 10), "2d4+2 at rank 3");
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(focus - 1));
        Assert.That(WayfarerFeature.State(board.Hero).SpellstrikeReady, Is.True);
        Assert.That(board.Hero.Combat.AttacksMadeThisTurn, Is.Zero);
    }

    [Test]
    public void TheEidolonHasItsOwnBodyAndSharesHildesPools()
    {
        using var board = Hilde();
        var eidolon = board.Link!.Eidolon;
        Assert.That(eidolon.GridPosition, Is.EqualTo(new PF2eVec(3, 3)));
        Assert.That(StatsCalculator.CalculateAC(eidolon), Is.EqualTo(17));
        Assert.That(eidolon.Health, Is.SameAs(board.Hero.Health));
        Assert.That(eidolon.Actions, Is.SameAs(board.Hero.Actions));
        Assert.That(eidolon.Combat, Is.SameAs(board.Hero.Combat));
        Assert.That(eidolon.Skills.GetProficiency(Skill.Intimidation), Is.EqualTo(board.Hero.Skills.GetProficiency(Skill.Intimidation)));
        Assert.That(HasRetort(1), Is.False);
        Assert.That(HasRetort(6), Is.True);
    }

    private static bool HasRetort(int level)
    {
        using var board = Hilde(level);
        return board.Link!.Eidolon.Features.GetFeatureById("eidolons-retort") is ReactiveStrikeFeature;
    }

    [TestCase(true)] [TestCase(false)]
    public async Task AnAreaSpellOnBothBodiesCountsOnceForTheSharedPool(bool healing)
    {
        using var board = Hilde();
        board.Hero.Health.OverrideMaxHP(100);
        board.Hero.Health.SetCurrentHP(50);
        var spell = new SpellCastAction { Runtime = board.Scope.Runtime, SpellId = "linked", ActionName = "linked", ActionCostCount = 1, CanTargetSelf = true,
            TargetMode = TargetMode.Allies, Traits = new TraitCollection(),
            Spell = new SpellDefinition { SpellLevel = 0, DefenseType = SpellDefenseType.None, DamageType = DamageType.Force } };
        if (healing) spell.Spell.HealingFormula = new DiceFormula(1, 1, 2); else spell.Spell.DamageFormula = new DiceFormula(1, 1, 2);
        await spell.ExecuteAreaWithResultAsync(board.Hero, new AreaTargetResult { AffectedCharacters = new() { board.Hero, board.Link!.Eidolon } });
        Assert.That(board.Hero.Health.CurrentHP, Is.EqualTo(healing ? 53 : 47));
    }

    [Test]
    public async Task ActTogether_CastsAndStrikesForTwoActions_OncePerTurn()
    {
        using var board = Hilde();
        var strike = await board.StrikeOf("act-together", 19);
        Assert.That(strike.Attacker, Is.SameAs(board.Link!.Eidolon));
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(1));
        board.Hero.Actions.RefillActions();
        Assert.That(board.Action("act-together").CanPerform(board.Hero, board.Foe), Is.False);
    }

    [Test]
    public async Task TheEidolonsThreeAttacksShareThePenalty_AndTheJabIsAgile()
    {
        using var board = Hilde();
        var fist = await board.StrikeOf("eidolon-strike", 10);
        var jab = await board.StrikeOf("eidolon-jab", 10);
        Assert.That(fist.EffectiveBonus - jab.EffectiveBonus, Is.EqualTo(4));
        var slash = await board.StrikeOf("advanced-weaponry", 20);
        Assert.That(fist.EffectiveBonus - slash.EffectiveBonus, Is.EqualTo(10));
        Assert.That(slash.DamageResult!.DamageType, Is.EqualTo(DamageType.Slashing));
    }

    [TestCase(9, 3, 1)] [TestCase(5, 3, 0)]
    public async Task BeastsCharge_EndsBesideTheFoe_AndOnlyAStraightTwentyFeetHelpsTheAttack(int x, int y, int bonus)
    {
        using var board = Hilde(foe: new PF2eVec(x, y));
        var eidolon = board.Link!.Eidolon;
        board.Grid.MoveCreature(board.Hero, new PF2eVec(3, 7));
        var charge = await board.StrikeOf("beasts-charge", 10);
        Assert.That(ReachRules.IsWithinReach(eidolon, board.Foe, 1), Is.True);
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(1));
        board.Hero.Combat.ResetTurnState();
        var plain = await board.StrikeOf("eidolon-strike", 10);
        Assert.That(charge.EffectiveBonus - plain.EffectiveBonus, Is.EqualTo(bonus));
    }

    [Test]
    public async Task PrimalRoar_RollsOnceForEveryEnemy()
    {
        using var board = Hilde(7);
        var far = board.AddFoe(new PF2eVec(14, 8));
        board.Scope.Runtime.Random.EnqueueD20(20);
        board.Scope.Runtime.Random.EnqueueD20(1);
        Assert.That(await board.Use("primal-roar"), Is.EqualTo(ActionExecutionResult.Completed));
        foreach (var foe in new[] { board.Foe, far })
            Assert.That(foe.Conditions.GetConditionValue(Condition.Frightened), Is.EqualTo(2), $"{foe.GridPosition}");
        Assert.That(board.Scope.Runtime.Random.RollD20(), Is.EqualTo(1), "the second die is unused");
        using var young = Hilde(6);
        Assert.That(young.Hero.Features.GetAllGrantedActions().OfType<ClassAction>().Any(a => a.Spec.Id == "primal-roar"), Is.False);
    }

    [Test]
    public async Task ReinforceAndBoostReplaceEachOther()
    {
        using var board = Hilde(2);
        var eidolon = board.Link!.Eidolon;
        int ac = StatsCalculator.CalculateAC(eidolon);
        await board.Use("boost-eidolon");
        Assert.That(eidolon.Modifiers.GetModifierTotal(StatType.DamageDealt), Is.EqualTo(2));
        var reinforce = new RosterFeatAction("reinforce-eidolon") { Runtime = board.Scope.Runtime };
        await reinforce.ExecuteWithResultAsync(board.Hero);
        Assert.That(StatsCalculator.CalculateAC(eidolon), Is.EqualTo(ac + 1));
        Assert.That(eidolon.Modifiers.GetModifierTotal(StatType.DamageDealt), Is.Zero);
        await board.Use("boost-eidolon");
        Assert.That(StatsCalculator.CalculateAC(eidolon), Is.EqualTo(ac));
    }

    [Test]
    public void AtZeroHitPointsTheEidolonLeaves_AndComesBackWithOneActionOfItsOwn()
    {
        using var board = Hilde();
        var (link, hero, turns) = (board.Link!, board.Hero, board.Scope.Turns);
        EncounterCompanions.StartEncounterWithFixedOrder(turns, new() { hero, board.Foe }, new[] { (ICharacter)link.Eidolon });
        hero.Health.TakeDamage(new DamageResult { TotalDamage = hero.Health.CurrentHP, DamageType = DamageType.Bludgeoning });
        Assert.That(link.IsManifested, Is.False);
        Assert.That(turns.Registry.All, Does.Not.Contain(link.Eidolon));
        Assert.That(link.CanManifest, Is.False);
        hero.Health.Heal(10);
        hero.Actions.RefillActions();
        Assert.That(link.Manifest(), Is.True);
        hero.Actions.TryConsumeActions(hero.Actions.BaseActionsRemaining);
        Assert.That(hero.Actions.HasActionsFor(1, board.Action("eidolon-strike").Traits), Is.True);
        Assert.That(hero.Actions.HasActionsFor(1), Is.False);
        turns.EndEncounter();
    }

    [TestCase(1)] [TestCase(8)]
    public async Task BothPlayAFightOnAutobattle(int level)
    {
        var session = new CombatSession();
        var sera = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find("sera")!, level);
        var hilde = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find("hilde")!, level);
        var foes = Enumerable.Range(0, 3).Select(_ => PresetCharacters.BuildRecruit(level, teamId: 2)).ToArray();
        var setup = new CombatSetup { GridWidth = 14, GridHeight = 9, AmbientLight = LightLevel.BrightLight, RngSeed = 5,
            Party = { (sera, new PF2eVec(2, 3)), (hilde, new PF2eVec(2, 6)) } };
        for (int i = 0; i < foes.Length; i++) setup.Enemies.Add((foes[i], new PF2eVec(9, 2 + 2 * i)));
        session.Setup(setup);
        var eidolon = EidolonLink.For(hilde)!.Eidolon;
        session.Run(() => { foreach (var c in new[] { sera, hilde }) c.Health.GrantTempHP(500); });
        var acted = new HashSet<ICharacter>();
        session.SetPresenter(evt =>
        {
            if (evt.Type == BattleEventType.AttackRolled && evt.Source != null) acted.Add(evt.Source);
            return Task.CompletedTask;
        });
        session.SetAiToggle(sera, true);
        session.SetAiToggle(hilde, true);
        try { await session.RunAsync().WaitAsync(TimeSpan.FromSeconds(40)); }
        finally { session.Teardown(); }
        Assert.That(acted, Does.Contain(sera));
        Assert.That(acted, Does.Contain(eidolon));
        Assert.That(EidolonLink.For(hilde), Is.Null);
    }
}
