using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.Rules;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>The class and skill feats of levels 1 to 5: what a slot offers and what each feat does.</summary>
public partial class ClassRulesHostTests
{
    private const string SkillSlot = FreeplayOptions.Skill;

    private static PF2eCharacter With(string hero, int level, string feat, int at) => Hero(hero, level, (at, ClassSlot, feat));

    [Test]
    public void EveryFeatSlotOffersAChoice()
    {
        var thin = new List<string>();
        foreach (var hero in FreeplayRoster.All)
        {
            var build = new FreeplayBuild { HeroId = hero.Id };
            foreach (var slot in FreeplayOptions.Slots(hero.Id, 5).Where(slot => slot.Kind is ClassSlot or SkillSlot))
            {
                var character = PresetCharacters.BuildFreeplay(build, slot.Level);
                var all = FreeplayOptions.Eligible(build, slot, character).Select(option => option.Id).ToArray();
                var starters = FreeplayOptions.Eligible(build, slot, character, FreeplayUnlocks.Starters).Select(option => option.Id).ToArray();
                if (all.Length < 2 || starters.Length < 1) thin.Add($"{hero.Id} {slot.Level} {slot.Kind}: {string.Join(" ", all)} / starters {string.Join(" ", starters)}");
            }
        }
        Assert.That(thin, Is.Empty);
    }

    // Champion

    [Test]
    public async Task DefensiveAdvanceRaisesTheShieldMovesAndStrikes()
    {
        using var board = new Board(With("aldric", 1, "defensive-advance", 1));
        board.Session.PlayerActions.ForcedMovementDestinationChooser = (_, _, squares) => Task.FromResult<PF2eVec?>(squares.First(s => s == new PF2eVec(5, 5)));
        board.D20(19);
        Assert.That(await board.Use("defensive-advance"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.Multiple(() =>
        {
            Assert.That(board.Hero.GridPosition, Is.EqualTo(new PF2eVec(5, 5)));
            Assert.That(board.Hero.Equipment.IsShieldRaised, Is.True);
            Assert.That(board.Asked, Is.EquivalentTo(new[] { board.Foe, board.Second }));
            Assert.That(board.Lost(board.Foe) + board.Lost(board.Second), Is.GreaterThan(0));
            Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(1));
        });
    }

    [Test]
    public async Task BackingOutOfDefensiveAdvanceCostsNothing()
    {
        using var board = new Board(With("aldric", 1, "defensive-advance", 1));
        board.Session.PlayerActions.ForcedMovementDestinationChooser = (_, _, _) => Task.FromResult<PF2eVec?>(null);
        Assert.That(await board.Use("defensive-advance"), Is.EqualTo(ActionExecutionResult.Rejected));
        Assert.That((board.Hero.Actions.TotalActionsRemaining, board.Hero.Equipment.IsShieldRaised), Is.EqualTo((3, false)));
    }

    [Test]
    public async Task APrayedFocusPointIsLostAtTheEndOfTheTurn()
    {
        using var board = new Board(With("aldric", 1, "desperate-prayer", 1));
        Assert.That(board.Can("desperate-prayer"), Is.False, "a Focus Point is left");
        board.Hero.Spellcasting.ConsumeFocusPoint();
        Assert.That(await board.Use("desperate-prayer"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(1));
        board.Runtime.World.Turns.EndTurn();
        await board.Runtime.Lifetime.DrainAsync();
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.Zero);
        Assert.That(board.Can("desperate-prayer"), Is.False, "once per day");
    }

    [Test]
    public async Task DivineHealthHelpsTheChampionAndTheAura()
    {
        using var board = new Board(With("aldric", 2, "divine-health", 2));
        var poison = new StrikeAction { ActionName = "Venom", Runtime = board.Runtime };
        poison.Traits.AddTrait(new TraitDefinition { TraitId = "poison", DisplayName = "Poison" });
        int Bonus(ICharacter who)
        {
            var save = new SavingThrowContext { Saver = who, SourceAction = poison };
            who.RuleEvents.Publish(save); return save.Modifiers.Total;
        }
        Assert.That((Bonus(board.Hero), Bonus(board.Ally), Bonus(board.Foe)), Is.EqualTo((2, 1, 0)));
        int dc = 10 + StatsCalculator.CalculateSave(board.Hero, SavingThrow.Fortitude);
        board.D20(10);
        Assert.That(await FeatureSaveResolver.ResolveAsync(board.Foe, board.Hero, SavingThrow.Fortitude, dc, poison), Is.EqualTo(DegreeOfSuccess.CriticalSuccess));
    }

    [TestCase("mercy", true)] [TestCase("heal", false)]
    public async Task MercyEndsTheChosenCondition(string way, bool ends)
    {
        using var board = new Board(With("aldric", 4, "mercy-mind", 4));
        Assert.That(((IOptionedAction)board.Action("lay-on-hands")).With("mercy").CanPerform(board.Hero, board.Ally), Is.False, "nothing to counteract");
        board.Ally.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, value: 2, source: board.Foe, sourceAction: new DemoralizeAction());
        board.D20(20);
        Assert.That(await board.Use("lay-on-hands", board.Ally, way), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Ally.Conditions.HasCondition(Condition.Frightened), Is.EqualTo(!ends));
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(ends ? 1 : 2));
    }

    [Test]
    public async Task SecurityShieldsOneAllyWithoutTheRaisedShield()
    {
        using var board = new Board(Hero("aldric", 4, (1, Feature, "shields-of-the-spirit"), (4, ClassSlot, "security")));
        int ac = StatsCalculator.CalculateAC(board.Ally);
        Assert.That(await board.Use("shields-of-the-spirit", option: "security"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Actions.TotalActionsRemaining, Is.EqualTo(1));
        board.Hero.Equipment.LowerShield(board.Hero);
        Assert.That(StatsCalculator.CalculateAC(board.Ally), Is.EqualTo(ac + 1));
        await board.Strike(board.Foe, board.Ally, 2);
        Assert.That(board.Lost(board.Foe), Is.InRange(1, 8));
    }

    // Monk

    [Test]
    public async Task TigerStanceStrikesWithClawsThatBleed()
    {
        using var board = new Board(With("josen", 1, "tiger-stance", 1));
        Assert.That(await board.Use("tiger-stance"), Is.EqualTo(ActionExecutionResult.Completed));
        var strike = await board.Strike(board.Hero, board.Foe, 20);
        Assert.Multiple(() =>
        {
            Assert.That(strike!.Weapon.ItemName, Is.EqualTo("Tiger Claw"));
            Assert.That(board.Foe.Conditions.HasCondition(Condition.PersistentDamage), Is.True);
            Assert.That(MovementActions.Of(board.Runtime)!.GetStepTiles(board.Hero), Does.Contain(new PF2eVec(4, 2)), "10 feet");
            Assert.That(board.Can("tiger-stance"), Is.False);
        });
    }

    [Test]
    public async Task CraneStanceGuardsAndLeavesOnlyTheWing()
    {
        using var board = new Board(With("josen", 1, "crane-stance", 1));
        Assert.That(MovementActions.Of(board.Runtime)!.GetStepTiles(board.Hero), Does.Not.Contain(new PF2eVec(4, 2)));
        await board.Use("crane-stance");
        Assert.That((await board.Strike(board.Foe, board.Hero, 2))!.TargetAC, Is.EqualTo(StatsCalculator.CalculateAC(board.Hero) + 1));
        Assert.That(StrikeWeaponChoiceRules.GetWeapons(board.Hero).Select(weapon => weapon.ItemName), Is.EqualTo(new[] { "Crane Wing" }));
        Assert.That((await board.Strike(board.Hero, board.Foe, 19))!.Weapon.ItemName, Is.EqualTo("Crane Wing"));
    }

    [Test]
    public async Task CrushingGrabHurtsWhatItHolds()
    {
        using var board = new Board(With("josen", 2, "crushing-grab", 2));
        board.D20(19);
        await new GrappleAction { ActionName = "Grapple", ActionCostCount = 1, Runtime = board.Runtime }.ExecuteWithResultAsync(board.Hero, board.Foe);
        await board.Runtime.Lifetime.DrainAsync();
        Assert.That(board.Lost(board.Foe), Is.EqualTo(3));
    }

    // Ranger

    [Test]
    public async Task HuntedShotLoosesTwoArrowsAtThePrey()
    {
        using var board = new Board(With("thistle", 1, "hunted-shot", 1));
        Assert.That(board.Can("hunted-shot", board.Foe), Is.False, "no prey");
        WayfarerFeature.State(board.Hero).Prey = board.Foe;
        board.D20(19, 19);
        Assert.That(await board.Use("hunted-shot", board.Foe), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That((board.Hero.Combat.AttacksMadeThisTurn, board.Hero.Actions.TotalActionsRemaining, board.Lost(board.Foe) > 0), Is.EqualTo((2, 2, true)));
        Assert.That(board.Can("hunted-shot", board.Foe), Is.False, "one flourish each turn");
    }

    // Swashbuckler

    [TestCase("torch", 1)] [TestCase("", 2)]
    public async Task ExtravagantParryGivesPanacheOnAMiss(string offHand, int guard)
    {
        using var board = new Board(PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "raven", OffHand = offHand, Picks = [new(1, ClassSlot, "extravagant-parry")] }, 1));
        await board.Use("extravagant-parry");
        Assert.That((await board.Strike(board.Foe, board.Hero, 2))!.TargetAC, Is.EqualTo(StatsCalculator.CalculateAC(board.Hero) + guard));
        Assert.That(WayfarerFeature.State(board.Hero).Panache, Is.True);
    }

    [Test]
    public async Task FlashyDodgeTurnsAHitIntoPanache()
    {
        using var board = new Board(With("raven", 1, "flashy-dodge", 1));
        int needed = StatsCalculator.CalculateAC(board.Hero) - (await board.Strike(board.Second, board.Ally, 10))!.EffectiveBonus;
        await board.Strike(board.Foe, board.Hero, needed);
        Assert.That((board.Lost(board.Hero), WayfarerFeature.State(board.Hero).Panache, board.Hero.Actions.ReactionAvailable), Is.EqualTo((0, true, false)));
    }

    [Test]
    public async Task CharmedLifeHelpsASave()
    {
        using var board = new Board(With("raven", 2, "charmed-life", 2));
        int dc = 10 + StatsCalculator.CalculateSave(board.Hero, SavingThrow.Will) + 2;
        board.D20(10);
        Assert.That(await FeatureSaveResolver.ResolveAsync(board.Foe, board.Hero, SavingThrow.Will, dc, new DemoralizeAction { Runtime = board.Runtime }), Is.EqualTo(DegreeOfSuccess.Success));
        Assert.That(WayfarerFeature.State(board.Hero).Panache, Is.True);
    }

    [Test]
    public async Task AnUnbalancingFinisherLeavesTheFoeOffGuard()
    {
        using var board = new Board(With("raven", 2, "unbalancing-finisher", 2));
        Assert.That(board.Can("unbalancing-finisher", board.Foe), Is.False, "no panache");
        Panache.Set(board.Hero, true);
        board.D20(19);
        await board.Use("unbalancing-finisher", board.Foe);
        Assert.That(board.Foe.Conditions.HasCondition(Condition.OffGuard), Is.True);
        Assert.That(WayfarerFeature.State(board.Hero).Panache, Is.False);
        Assert.That(board.Can("confident-finisher", board.Foe), Is.False, "one finisher each turn");
    }

    [TestCase(1, true)] [TestCase(1000, false)]
    public async Task AKillingFinisherKeepsPanache(int hp, bool panache)
    {
        using var board = new Board(With("raven", 2, "finishing-follow-through", 2));
        board.Foe.Health.SetCurrentHP(hp);
        Panache.Set(board.Hero, true);
        board.D20(19);
        await board.Use("confident-finisher", board.Foe);
        Assert.That(WayfarerFeature.State(board.Hero).Panache, Is.EqualTo(panache));
    }

    [Test]
    public async Task EvenTheOddsNeedsFlankingFoes()
    {
        using var board = new Board(With("raven", 4, "even-the-odds", 4));
        Assert.That(board.Can("even-the-odds"), Is.False, "nobody flanks her");
        board.Second.GridPosition = new PF2eVec(3, 3); board.Foe.GridPosition = new PF2eVec(5, 5);
        Assert.That(await board.Use("even-the-odds"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(WayfarerFeature.State(board.Hero).Panache, Is.True);
    }

    // Thaumaturge

    [Test]
    public async Task DivineDisharmonyOpensTheFoeToHazelAlone()
    {
        using var board = new Board(With("hazel", 1, "divine-disharmony", 1));
        board.D20(20);
        Assert.That(await board.Use("divine-disharmony", board.Foe, "Deception"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(OffGuardHelper.IsOffGuardTo(board.Foe, board.Hero), Is.True);
        Assert.That(OffGuardHelper.IsOffGuardTo(board.Foe, board.Ally), Is.False);
    }

    // Skill feats

    [TestCase(true)] [TestCase(false)]
    public async Task AssuranceReplacesTheRollWhenThePlayerTakesIt(bool take)
    {
        using var board = new Board(Hero("aldric", 2, (2, SkillSlot, "assurance-athletics")));
        var ask = board.Session.ReactionPromptHandler!;
        string? offered = null;
        board.Session.ReactionPromptHandler = view => view.ReactionName == "Assurance" ? Task.FromResult((offered = view.AcceptLabel) != null && take) : ask(view);
        board.D20(2);
        var check = await SkillCheckResolver.ResolveAsync(board.Hero, board.Foe, Skill.Athletics, SavingThrow.Reflex, true, new TripAction { Runtime = board.Runtime });
        Assert.That(offered, Is.EqualTo("Take 14"));
        Assert.That(check.Total, take ? Is.EqualTo(14) : Is.LessThan(14));
    }

    [TestCase(20, 3, 0)] [TestCase(1, 0, 2)]
    public async Task BonMotLowersWill(int d20, int foe, int self)
    {
        using var board = new Board(Hero("wynn", 2, (2, SkillSlot, "bon-mot")));
        int Will(ICharacter who) => StatsCalculator.CalculateSave(who, SavingThrow.Will);
        var before = (Will(board.Foe), Will(board.Hero));
        board.D20(d20);
        Assert.That(await board.Use("bon-mot", board.Foe), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That((before.Item1 - Will(board.Foe), before.Item2 - Will(board.Hero)), Is.EqualTo((foe, self)));
    }

    [Test]
    public async Task NoCauseForAlarmCalmsTheParty()
    {
        using var board = new Board(Hero("wynn", 2, (2, SkillSlot, "no-cause-for-alarm")));
        Assert.That(board.Can("no-cause-for-alarm"), Is.False, "nobody is afraid");
        board.Ally.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, value: 2);
        board.D20(20);
        await board.Use("no-cause-for-alarm");
        Assert.That(board.Ally.Conditions.HasCondition(Condition.Frightened), Is.False);
    }

    [TestCase(false)] [TestCase(true)]
    public void TitanWrestlerReachesTwoSizesUp(bool feat)
    {
        var hero = feat ? Hero("aldric", 2, (2, SkillSlot, "titan-wrestler")) : Hero("aldric", 2);
        using var board = new Board(hero, Monster("cloud-giant"));
        Assert.That(ManeuverSizeRules.Allows(hero, board.Foe), Is.EqualTo(feat));
    }

    [Test]
    public void StifleFlamesEasesOnlyFire()
    {
        var hero = Hero("thistle", 2, (2, SkillSlot, "stifle-flames"));
        int Bonus(DamageType type) { var check = new PersistentRecoveryContext { Creature = hero, Type = type }; hero.RuleEvents.Publish(check); return check.Modifiers.Total; }
        Assert.That((Bonus(DamageType.Fire), Bonus(DamageType.Bleed)), Is.EqualTo((5, 0)));
    }
}
