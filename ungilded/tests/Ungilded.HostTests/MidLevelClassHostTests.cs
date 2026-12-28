using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.Rules;

namespace Ungilded.HostTests;

/// <summary>The class features and actions of levels 6 to 10.</summary>
public partial class ClassRulesHostTests
{
    // Monk, ranger, swashbuckler, champion

    [TestCase(8, 0)] [TestCase(9, 5)]
    public async Task MetalStrikesFindsAWeaknessToSilver(int level, int extra)
    {
        using var board = new Board(Hero("josen", level));
        var plain = await board.Strike(board.Hero, board.Foe, 15);
        board.Foe.DefenseProfile.AddWeakness(new DamageAffinity(DamageType.Untyped, 5) { Material = DamageMaterial.Silver }, "test");
        board.Hero.Combat.ResetTurnState();
        var silvered = await board.Strike(board.Hero, board.Foe, 15);
        Assert.That((plain!.DamageResult.WeaknessApplied, silvered!.DamageResult.WeaknessApplied), Is.EqualTo((0, extra)));
    }

    [TestCase(8, false)] [TestCase(9, true)]
    public void NaturesEdgeNeedsDifficultTerrain(int level, bool offGuard)
    {
        using var board = new Board(Hero("thistle", level));
        bool OffGuard(ICharacter foe, ICharacter by) => OffGuardHelper.IsOffGuardTo(foe, by, AttackType.Ranged);
        Assert.That(OffGuard(board.Foe, board.Hero), Is.False);
        board.Runtime.MovementPolicy.Grid.GetTile(board.Foe.GridPosition)!.BaseMovementCost = 2;
        Assert.That((OffGuard(board.Foe, board.Hero), OffGuard(board.Foe, board.Ally), OffGuard(board.Second, board.Hero)), Is.EqualTo((offGuard, false, false)));
    }

    [Test]
    public async Task DeadlyAimIsAFlourish()
    {
        using var board = new Board(Hero("thistle", 8, (8, ClassSlot, "deadly-aim")));
        WayfarerFeature.State(board.Hero).Prey = board.Foe;
        Assert.That(await board.Use("deadly-aim", board.Foe), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That((board.Hero.Actions.TotalActionsRemaining, board.Can("deadly-aim", board.Foe)), Is.EqualTo((2, false)));
    }

    [TestCase(8, 18, false)] [TestCase(9, 18, true)] [TestCase(9, 1, false)]
    public async Task AFinisherThatHitsEndsTheImmunityToDemoralize(int level, int d20, bool ends)
    {
        using var board = new Board(Hero("raven", level));
        string immunity = "demoralize-" + board.Hero.UniqueId;
        TemporaryImmunityRules.Apply(board.Foe, immunity, TimeSpan.FromMinutes(10));
        TemporaryImmunityRules.Apply(board.Foe, "other", TimeSpan.FromMinutes(10));
        Panache.Set(board.Hero, true);
        board.D20(d20);
        await board.Use("confident-finisher", board.Foe);
        Assert.That((TemporaryImmunityRules.IsImmune(board.Foe, immunity), TemporaryImmunityRules.IsImmune(board.Foe, "other")), Is.EqualTo((!ends, true)));
    }

    [TestCase(8, 18, false)] [TestCase(9, 18, true)] [TestCase(9, 1, false)]
    public async Task RelentlessReactionLeavesPersistentSpiritDamage(int level, int d20, bool burns)
    {
        using var board = new Board(Hero("aldric", level));
        board.D20(d20);
        await board.Runtime.Reactions.DeliverDamage(board.Foe, board.Ally, Slash(board.Foe, 5));
        await board.Runtime.Lifetime.DrainAsync();
        Assert.That(board.Foe.Conditions.FindPersistentDamage(DamageType.Spirit) != null, Is.EqualTo(burns));
        if (burns) Assert.That(board.Foe.Conditions.FindPersistentDamage(DamageType.Spirit).PersistentDamage.DamageDice.Modifier, Is.EqualTo((board.Hero.Stats.Charisma - 10) / 2));
    }

    private static DamageResult Slash(ICharacter by, int amount, bool critical = false, DamageType type = DamageType.Slashing)
        => new() { TotalDamage = amount, DamageType = type, Source = by, Cause = DamageCause.Strike, WasCritical = critical };

    // Thaumaturge

    [TestCase(true, 14, 35)] [TestCase(false, 7, 21)]
    public async Task TheAdeptChaliceGivesMoreToACreatureThatBled(bool critical, int sip, int drain)
    {
        foreach (var (option, expected) in new[] { ("sip", sip), ("drain", drain) })
        {
            using var board = new Board(Hero("hazel", 7));
            board.Ally.Health.OverrideMaxHP(200); board.Ally.Health.SetCurrentHP(100);
            board.Hero.Actions.TryConsumeReaction();
            await board.Runtime.Reactions.DeliverDamage(board.Foe, board.Ally, Slash(board.Foe, 10, critical));
            await board.Use("chalice", board.Ally, option);
            Assert.That(option == "sip" ? board.Ally.Health.TempHP : board.Ally.Health.CurrentHP - 90, Is.EqualTo(expected), option);
        }
    }

    [Test]
    public async Task TheAdeptAmuletLeavesAResistanceOfTheChosenType()
    {
        using var board = new Board(Hero("hazel", 7, (5, Feature, "implement-amulet"), (7, Feature, "adept-amulet")));
        WayfarerFeature.State(board.Hero).Prey = board.Foe;
        board.Ally.Health.OverrideMaxHP(200); board.Ally.Health.SetCurrentHP(200);
        board.Picks["Amulet's Abeyance"] = "Fire";
        var blow = Slash(board.Foe, 40);
        blow.TypedDamageBreakdown = new() { [DamageType.Slashing] = 20, [DamageType.Fire] = 20 };
        await board.Runtime.Reactions.DeliverDamage(board.Foe, board.Ally, blow);
        Assert.That(board.Lost(board.Ally), Is.EqualTo(22), "9 off each type, and the new resistance does not count twice");
        await board.Runtime.Reactions.DeliverDamage(board.Second, board.Ally, Slash(board.Second, 10, type: DamageType.Fire));
        await board.Runtime.Reactions.DeliverDamage(board.Second, board.Ally, Slash(board.Second, 10));
        Assert.That(board.Lost(board.Ally), Is.EqualTo(37));
    }

    [TestCase(DegreeOfSuccess.Failure, 6)] [TestCase(DegreeOfSuccess.CriticalFailure, 0)]
    public void TheAdeptWeaponGrazesOnANearMiss(DegreeOfSuccess degree, int damage)
    {
        using var board = new Board(Hero("hazel", 7, (5, Feature, "implement-weapon"), (7, Feature, "adept-weapon")));
        WayfarerFeature.State(board.Hero).Prey = board.Foe;
        void Miss(bool reaction) => board.Hero.RuleEvents.Publish(new AttackResolvedContext { Attacker = board.Hero, Target = board.Foe, Degree = degree,
            SourceAction = new StrikeAction { IsReaction = reaction }, Strike = new StrikeContext { Attacker = board.Hero, Defender = board.Foe, Weapon = board.Hero.Equipment.MainHandWeapon } });
        Miss(reaction: false);
        Assert.That(board.Lost(board.Foe), Is.Zero);
        Miss(reaction: true);
        Assert.That(board.Lost(board.Foe), Is.EqualTo(damage));
    }

    [Test]
    public void TheAdeptChoiceFollowsTheSecondImplement()
    {
        string[] Offers(string implement)
        {
            var build = new FreeplayBuild { HeroId = "hazel", Picks = [new(5, Feature, implement)] };
            return FreeplayOptions.Eligible(build, new(7, Feature), PresetCharacters.BuildFreeplay(build, 7)).Select(o => o.Id).ToArray();
        }
        Assert.That(Offers("implement-weapon"), Does.Contain("adept-weapon").And.Not.Contain("adept-amulet"));
        Assert.That(Offers("implement-amulet"), Does.Contain("adept-amulet").And.Not.Contain("adept-weapon"));
        Assert.That(RosterFeats.Has(Hero("hazel", 7, (5, Feature, "implement-weapon"), (7, Feature, "adept-amulet")), "adept-chalice"), "the default takes over");
        Assert.That(RosterFeats.Has(Hero("hazel", 7), "adept-chalice"));
    }

    [Test]
    public async Task IntensifyVulnerabilityStrengthensOneImplementUntilTheNextTurn()
    {
        using var board = new Board(Hero("hazel", 9, (5, Feature, "implement-weapon")));
        Assert.That(board.Can("intensify-vulnerability"), Is.False, "no exploited foe");
        var state = WayfarerFeature.State(board.Hero);
        state.Prey = board.Foe;
        state.ExploitUsed = true;
        Assert.That(board.Can("intensify-vulnerability"), Is.False, "Exploit Vulnerability this round");
        state.ExploitUsed = false;
        int Bonus(ICharacter foe) { var roll = new AttackRollContext { Attacker = board.Hero, Defender = foe }; board.Hero.RuleEvents.Publish(roll); return roll.Modifiers.Total; }
        Assert.That(((IOptionedAction)board.Action("intensify-vulnerability")).Options(board.Hero).Select(o => o.Key), Is.EqualTo(new[] { "weapon", "chalice" }));
        Assert.That(await board.Use("intensify-vulnerability", null, "weapon"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That((Bonus(board.Foe), Bonus(board.Second), board.Hero.Actions.TotalActionsRemaining), Is.EqualTo((2, 0, 2)));
        Assert.That(board.Can("intensify-vulnerability"), Is.False, "once each round");
        state.IntensifyUsed = false;
        await board.Use("intensify-vulnerability", null, "chalice");
        board.Ally.Health.SetCurrentHP(1);
        await board.Use("chalice", board.Ally, "sip");
        Assert.That((Bonus(board.Foe), board.Ally.Health.TempHP), Is.EqualTo((0, 18)));
    }

    [Test]
    public void TheIntensifiedAmuletGuardsAgainstTheExploitedFoe()
    {
        using var board = new Board(Hero("hazel", 9, (5, Feature, "implement-amulet")));
        var state = WayfarerFeature.State(board.Hero);
        (state.Prey, state.Intensified) = (board.Foe, "amulet");
        (int, int) Against(ICharacter foe)
        {
            var roll = new AttackRollContext { Attacker = foe, Defender = board.Hero };
            var save = new SavingThrowContext { Saver = board.Hero, Source = foe };
            board.Hero.RuleEvents.Publish(roll); board.Hero.RuleEvents.Publish(save);
            return (roll.DefenderACBonus, save.Modifiers.Total);
        }
        Assert.That((Against(board.Foe), Against(board.Second)), Is.EqualTo(((2, 2), (0, 0))));
    }
}
