using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.Rules;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>What the class actions, reactions and hexes of levels 1 to 5 do on a board, and what they ask the player.</summary>
[TestFixture, NonParallelizable]
public partial class ClassRulesHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static PF2eCharacter Hero(string id, int level, params (int Level, string Kind, string Id)[] picks)
        => PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = id, Picks = picks.Select(p => new FreeplayPick(p.Level, p.Kind, p.Id)).ToList() }, level);

    private static ICharacter Monster(string slug)
    {
        string file = Directory.EnumerateFiles(HostData.PacksRoot, slug + ".json", SearchOption.AllDirectories).First();
        return CreatureFactory.Create(PF2e.Import.CreatureImporter.Import(file), 2);
    }

    /// <summary>The hero at (4,4), a foe at (5,4), a second foe at (4,5) and an ally at (3,4).</summary>
    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero, Ally = PresetCharacters.BuildRecruit(3);
        public readonly ICharacter Foe;
        public readonly PF2eCharacter Second = PresetCharacters.BuildRecruit(1, teamId: 2);
        public readonly List<ReactionPromptView> Prompts = new();
        /// <summary>The option each prompt gets, by title. Prompts without an entry take the first option.</summary>
        public readonly Dictionary<string, string> Picks = new();
        /// <summary>The creatures the last target prompt offered. The answer is the last of them.</summary>
        public IReadOnlyList<ICharacter>? Asked;
        private readonly IDisposable _entered;
        public EncounterRuntime Runtime => Session.Runtime!;

        public Board(PF2eCharacter hero, ICharacter? foe = null)
        {
            Hero = hero; Foe = foe ?? PresetCharacters.BuildRecruit(1, teamId: 2);
            Session.Setup(new() { GridWidth = 14, GridHeight = 10, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                Party = { (Hero, new PF2eVec(4, 4)), (Ally, new PF2eVec(3, 4)) }, RngSeed = 7, Enemies = { (Foe, new PF2eVec(5, 4)), (Second, new PF2eVec(4, 5)) } });
            _entered = Runtime.Enter();
            EncounterCompanions.StartEncounterWithFixedOrder(Runtime.World.Turns, new List<ICharacter> { Hero, Ally, Foe, Second }, new List<ICharacter>());
            Session.PlayerActions.FighterFeatTargetChooser = (_, foes) => { Asked = foes; return Task.FromResult(foes[^1]); };
            foreach (var c in new ICharacter[] { Hero, Ally, Foe, Second }) c.Actions.RefillActions();
            // The foes are fighters: without this their Reactive Strikes would disrupt the hero's actions.
            Foe.Actions.TryConsumeReaction(); Second.Actions.TryConsumeReaction();
            foreach (var c in new[] { Foe, Second }) { c.Health.OverrideMaxHP(1000); c.Health.SetCurrentHP(1000); }
            Session.ReactionPromptHandler = view =>
            {
                Prompts.Add(view);
                if (view.Options is { Count: > 0 } options)
                    view.Choice.Index = Picks.TryGetValue(view.Title, out var pick) ? options.ToList().IndexOf(pick) : 0;
                return Task.FromResult(true);
            };
        }

        public void D20(params int[] rolls) { foreach (int roll in rolls) Runtime.Random.EnqueueD20(roll); }

        public BaseAction Action(string id) => Hero.Features.GetAllGrantedActions().Single(a => a.ActionId == id);

        public async Task<ActionExecutionResult> Use(string id, ICharacter? target = null, string? option = null)
        {
            var action = Action(id);
            if (option != null) action = ((IOptionedAction)action).With(option);
            action.Runtime = Runtime;
            var result = await action.ExecuteWithResultAsync(Hero, target!);
            await Runtime.Lifetime.DrainAsync();
            return result;
        }

        public async Task<StrikeContext?> Strike(ICharacter by, ICharacter at, int d20)
        {
            StrikeContext? strike = null;
            void Record(StrikeStatEvent e) { if (e.Context.Attacker == by) strike ??= e.Context; }
            StrikeResolver.OnStrikeResolved += Record;
            try
            {
                D20(d20);
                await StrikeResolver.ExecuteStrike(by, at, new StrikeAction { Runtime = Runtime });
                await Runtime.Lifetime.DrainAsync();
            }
            finally { StrikeResolver.OnStrikeResolved -= Record; }
            return strike;
        }

        public bool Can(string id, ICharacter? target = null) => Action(id).CanPerform(Hero, target!);
        public int Lost(ICharacter c) => c.Health.MaxHP - c.Health.CurrentHP;
        public void Dispose() { _entered.Dispose(); Session.Teardown(); }
    }

    private const string ClassSlot = FreeplayOptions.Class, Feature = FreeplayOptions.Feature;

    // Champion

    [Test]
    public async Task LayOnHandsHealsAnAllyAndGuardsItsArmor()
    {
        using var board = new Board(Hero("aldric", 3));
        board.Ally.Health.SetCurrentHP(1);
        int ac = StatsCalculator.CalculateAC(board.Ally);
        Assert.That(await board.Use("lay-on-hands", board.Ally), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Ally.Health.CurrentHP, Is.EqualTo(Math.Min(13, board.Ally.Health.MaxHP)));
        Assert.That(StatsCalculator.CalculateAC(board.Ally), Is.EqualTo(ac + 2));
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.Zero);
    }

    [TestCase(20, false)] [TestCase(1, true)]
    public async Task LayOnHandsHarmsAnUndeadFoeOnly(int save, bool weakened)
    {
        using var board = new Board(Hero("aldric", 3), Monster("zombie-shambler"));
        int ac = StatsCalculator.CalculateAC(board.Foe);
        Assert.That(board.Can("lay-on-hands", board.Second), Is.False, "a living foe");
        board.D20(save);
        Assert.That(await board.Use("lay-on-hands", board.Foe), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(StatsCalculator.CalculateAC(board.Foe), Is.EqualTo(ac - (weakened ? 2 : 0)));
        if (weakened) Assert.That(board.Lost(board.Foe), Is.GreaterThan(0));
    }

    [Test]
    public async Task ShieldsOfTheSpiritGuardAlliesAndBurnAttackers()
    {
        using var board = new Board(Hero("aldric", 1, (1, Feature, "shields-of-the-spirit")));
        int ac = (await board.Strike(board.Second, board.Ally, 2))!.TargetAC;
        Assert.That(board.Hero.Features.GetAllGrantedActions().Any(a => a.ActionId == "lay-on-hands"), Is.False, "one devotion spell");
        Assert.That(await board.Use("shields-of-the-spirit"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Equipment.IsShieldRaised, Is.True);
        Assert.That((await board.Strike(board.Foe, board.Ally, 2))!.TargetAC, Is.EqualTo(ac + 1));
        Assert.That(board.Lost(board.Foe), Is.InRange(1, 4));
        board.Hero.Equipment.LowerShield(board.Hero);
        Assert.That((await board.Strike(board.Second, board.Ally, 2))!.TargetAC, Is.EqualTo(ac), "the shield is down");
    }

    [Test]
    public void ABlessedShieldIsToughAndASwiftChampionIsFast()
    {
        var plain = Hero("aldric", 3, (3, Feature, "blessing-swiftness")); var shield = Hero("aldric", 3, (3, Feature, "blessing-shield"));
        Assert.That(shield.Equipment.EquippedShield.MaxHP, Is.EqualTo(plain.Equipment.EquippedShield.MaxHP + 44));
        Assert.That(shield.Equipment.EquippedShield.Hardness, Is.EqualTo(plain.Equipment.EquippedShield.Hardness + 3));
        Assert.That(StatsCalculator.GetEffectiveSpeed(plain, MovementMode.Land), Is.EqualTo(StatsCalculator.GetEffectiveSpeed(shield, MovementMode.Land) + 5));
    }

    [Test]
    public async Task AFearsomeArmamentFrightensOnACriticalHit()
    {
        using var board = new Board(Hero("aldric", 3, (3, Feature, "blessing-fearsome")));
        await board.Strike(board.Hero, board.Foe, 20);
        Assert.That(board.Foe.Conditions.HasCondition(Condition.Frightened), Is.True);
    }

    // Monk

    [Test]
    public async Task FlurryAsksForItsSecondTarget()
    {
        using var board = new Board(Hero("josen", 1));
        board.D20(19, 19);
        Assert.That(await board.Use("flurry-of-blows", board.Foe), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Combat.AttacksMadeThisTurn, Is.EqualTo(2));
        Assert.That(board.Asked, Is.EquivalentTo(new[] { board.Foe, board.Second }));
        Assert.That((board.Lost(board.Foe) > 0, board.Lost(board.Second) > 0), Is.EqualTo((true, true)));
        Assert.That(board.Can("flurry-of-blows", board.Foe), Is.False, "one flourish each turn");
    }

    [Test]
    public async Task TwoFlurryHitsOnOneFoeMeetItsResistanceOnce()
    {
        int Dealt(int resistance)
        {
            using var board = new Board(Hero("josen", 1));
            board.Second.Health.SetCurrentHP(0);
            board.Foe.DefenseProfile.AddResistance(new DamageAffinity(DamageType.Bludgeoning, resistance), "test");
            board.D20(19, 19);
            board.Use("flurry-of-blows", board.Foe).GetAwaiter().GetResult();
            return board.Lost(board.Foe);
        }
        await Task.CompletedTask;
        Assert.That(Dealt(0) - Dealt(2), Is.EqualTo(2));
    }

    // Swashbuckler

    [TestCase(19, true, 0)] [TestCase(6, true, 1)] [TestCase(1, false, 0)]
    public async Task ABoastGivesPanacheThatFadesOnAFailure(int d20, bool panache, int expires)
    {
        using var board = new Board(Hero("raven", 1));
        int speed = StatsCalculator.GetEffectiveSpeed(board.Hero, MovementMode.Land);
        board.D20(d20);
        await board.Use("braggarts-boast", board.Foe);
        var state = WayfarerFeature.State(board.Hero);
        Assert.Multiple(() =>
        {
            Assert.That(state.Panache, Is.EqualTo(panache));
            Assert.That(state.PanacheExpires - (expires == 0 ? 0 : state.Turns), Is.EqualTo(expires));
            Assert.That(StatsCalculator.GetEffectiveSpeed(board.Hero, MovementMode.Land), Is.EqualTo(speed + (panache ? 5 : 0)));
        });
    }

    private static PF2eCharacter Athlete(PF2eCharacter hero) { hero.Skills.SetProficiency(Skill.Athletics, ProficiencyLevel.Expert); return hero; }

    [TestCase("Strike")] [TestCase("Disarm")]
    public async Task RavenAnswersACriticalMissHerWay(string way)
    {
        using var board = new Board(Athlete(Hero("raven", 3))) { Picks = { ["Opportune Riposte"] = way } };
        board.D20(1, 19);
        await StrikeResolver.ExecuteStrike(board.Foe, board.Hero, new StrikeAction { Runtime = board.Runtime });
        await board.Runtime.Lifetime.DrainAsync();
        Assert.Multiple(() =>
        {
            Assert.That(board.Prompts.Any(p => p.Options?.SequenceEqual(new[] { "Strike", "Disarm" }) == true), Is.True, "she chooses");
            Assert.That(board.Hero.Actions.ReactionAvailable, Is.False);
            Assert.That(board.Lost(board.Foe) > 0, Is.EqualTo(way == "Strike"));
            Assert.That(WayfarerFeature.State(board.Hero).Panache, Is.True);
        });
    }

    // Witch

    [TestCase("lesson-protection", "blood-ward", true)] [TestCase("lesson-dreams", "veil-of-dreams", false)]
    [TestCase("lesson-vengeance", "needle-of-vengeance", false)] [TestCase("lesson-elements", "elemental-betrayal", false)]
    public async Task ALessonGivesItsHex(string lesson, string hex, bool helps)
    {
        using var board = new Board(Hero("spore", 3, (2, ClassSlot, lesson)));
        Assert.That(board.Hero.Features.GetAllGrantedActions().Any(a => a.ActionId == "life-boost"), Is.False, "one lesson");
        Assert.That(board.Hero.Spellcasting.MaxFocusPoints, Is.EqualTo(2));
        board.D20(2);
        Assert.That(await board.Use(hex, helps ? board.Ally : board.Foe), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(1));
        Assert.That(board.Can(hex, helps ? board.Ally : board.Foe), Is.False, "one hex each turn");
    }

    [Test]
    public async Task TheNeedlePunishesAnAttackOnTheNamedAlly()
    {
        using var board = new Board(Hero("spore", 3, (2, ClassSlot, "lesson-vengeance")));
        await board.Use("needle-of-vengeance", board.Foe, board.Ally.UniqueId.ToString());
        await board.Strike(board.Foe, board.Hero, 2);
        Assert.That(board.Lost(board.Foe), Is.Zero, "the witch is not the named creature");
        board.D20(2, 2);
        await StrikeResolver.ExecuteStrike(board.Foe, board.Ally, new StrikeAction { Runtime = board.Runtime });
        await board.Runtime.Lifetime.DrainAsync();
        Assert.That(board.Lost(board.Foe), Is.GreaterThanOrEqualTo(4));
    }

    [Test]
    public async Task ElementalBetrayalWeakensTheFoeToTheChosenElement()
    {
        using var board = new Board(Hero("spore", 3, (2, ClassSlot, "lesson-elements")));
        await board.Use("elemental-betrayal", board.Foe, "fire");
        Assert.That(board.Foe.DefenseProfile.GetWeakness(DamageType.Fire), Is.EqualTo(2));
    }

    // Bard

    [Test]
    public async Task CounterPerformanceReplacesAWorseSave()
    {
        using var board = new Board(Hero("wynn", 1));
        Assert.That(board.Hero.Spellcasting.MaxFocusPoints, Is.EqualTo(2));
        var shout = new DemoralizeAction { ActionName = "Shout", Runtime = board.Runtime };
        shout.Traits.AddTrait(new TraitDefinition { TraitId = "auditory", DisplayName = "Auditory" });
        board.D20(19, 2);
        var degree = await FeatureSaveResolver.ResolveAsync(board.Foe, board.Ally, SavingThrow.Will, 15, shout);
        Assert.Multiple(() =>
        {
            Assert.That(board.Prompts.Any(p => p.Title.Contains("Counter Performance")), Is.True);
            Assert.That(degree, Is.GreaterThanOrEqualTo(DegreeOfSuccess.Success));
            Assert.That(board.Hero.Spellcasting.CurrentFocusPoints, Is.EqualTo(1));
            Assert.That(board.Hero.Actions.ReactionAvailable, Is.False);
        });
    }

    // Psychic

    [Test]
    public async Task ThePsycheNeedsASpellLastTurnAndAFreshTurn()
    {
        using var board = new Board(Hero("vasska", 5));
        var state = WayfarerFeature.State(board.Hero);
        Assert.That(board.Hero.Spellcasting.MaxFocusPoints, Is.EqualTo(3));
        Assert.That(board.Can("unleash-psyche"), Is.False);
        state.CastLastTurn = true;
        Assert.That(board.Can("calculate-threats"), Is.False, "the psyche is quiet");
        Assert.That(await board.Use("unleash-psyche"), Is.EqualTo(ActionExecutionResult.Completed));
        int ac = StatsCalculator.CalculateAC(board.Hero);
        Assert.That(await board.Use("calculate-threats"), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(StatsCalculator.CalculateAC(board.Hero), Is.EqualTo(ac + 2));
        board.Hero.Conditions.AddCondition(ConditionDatabase.Instance.Unconscious);
        Assert.That(state.PsycheTurns, Is.Zero);
        Assert.That(board.Hero.Conditions.GetConditionValue(ConditionDatabase.Instance.Stupefied), Is.EqualTo(1));
    }

    [TestCase("stride", 2)] [TestCase("step", 1)]
    public async Task AnAmpedMessageMovesTheAllyWhereThePlayerPicks(string way, int distance)
    {
        using var board = new Board(Hero("vasska", 1));
        var goal = new PF2eVec(3 - distance, 4);
        board.Session.PlayerActions.ForcedMovementDestinationChooser = (_, _, squares) => Task.FromResult<PF2eVec?>(squares.Contains(goal) ? goal : null);
        Assert.That(await board.Use("amped-message", board.Ally, way), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Ally.GridPosition, Is.EqualTo(goal));
        Assert.That(board.Ally.Actions.ReactionAvailable, Is.False);
    }

    // Thaumaturge

    [TestCase("Mortal", 5)] [TestCase("Personal", 3)]
    public async Task ExploitOffersTheWeaknessOrTheAntithesis(string pick, int extra)
    {
        using var board = new Board(Hero("hazel", 3));
        board.Foe.DefenseProfile.AddWeakness(new DamageAffinity(DamageType.Cold, 5), "test");
        board.Picks["Exploit Vulnerability"] = pick == "Mortal" ? "Mortal weakness: Cold 5" : "Personal antithesis: 3";
        board.D20(20);
        await board.Use("exploit-vulnerability", board.Foe);
        Assert.That(board.Can("exploit-vulnerability", board.Second), Is.False, "once each round");
        Assert.That(ThaumaturgeActions.Weakness(board.Hero, board.Foe, [DamageType.Slashing]), Is.EqualTo(extra));
        Assert.That(ThaumaturgeActions.Weakness(board.Hero, board.Second, [DamageType.Slashing]), Is.Zero);
    }

    [Test]
    public async Task AFumbledExploitLeavesTheHeroOffGuard()
    {
        using var board = new Board(Hero("hazel", 1));
        board.D20(1);
        await board.Use("exploit-vulnerability", board.Foe);
        Assert.That(board.Hero.Conditions.HasCondition(Condition.OffGuard), Is.True);
        Assert.That(WayfarerFeature.State(board.Hero).Prey, Is.Null);
    }

    [Test]
    public async Task TheChaliceIsDrainedOnceAndThenHoldsSips()
    {
        using var board = new Board(Hero("hazel", 4));
        board.Ally.Health.SetCurrentHP(1);
        await board.Use("chalice", board.Ally, "sip");
        Assert.That((board.Ally.Health.TempHP, board.Ally.Health.CurrentHP), Is.EqualTo((4, 1)));
        Assert.That(board.Can("chalice", board.Ally), Is.False, "once each round");
        var state = WayfarerFeature.State(board.Hero);
        state.ChaliceUsed = false;
        await board.Use("chalice", board.Ally, "drain");
        Assert.That(board.Ally.Health.CurrentHP, Is.EqualTo(13));
        Assert.That(((IOptionedAction)board.Action("chalice")).Options(board.Hero).Select(o => o.Key), Is.EqualTo(new[] { "sip" }));
    }

    [Test]
    public async Task TheAmuletCutsTheExploitedFoesDamage()
    {
        using var board = new Board(Hero("hazel", 5, (5, Feature, "implement-amulet")));
        WayfarerFeature.State(board.Hero).Prey = board.Foe;
        board.Ally.Health.OverrideMaxHP(100); board.Ally.Health.SetCurrentHP(100);
        await board.Runtime.Reactions.DeliverDamage(board.Foe, board.Ally, new DamageResult { TotalDamage = 20, DamageType = DamageType.Slashing, Source = board.Foe, Cause = DamageCause.Strike });
        Assert.That(board.Lost(board.Ally), Is.EqualTo(13));
        await board.Runtime.Reactions.DeliverDamage(board.Second, board.Ally, new DamageResult { TotalDamage = 20, DamageType = DamageType.Slashing, Source = board.Second, Cause = DamageCause.Strike });
        Assert.That(board.Lost(board.Ally), Is.EqualTo(33));
    }

    // Druid

    [Test]
    public async Task TheCornucopiaFeedsWhoeverStandsBesideTheDruid()
    {
        using var board = new Board(Hero("grub", 3));
        await board.Use("cornucopia");
        Assert.That(WayfarerFeature.State(board.Hero).Food, Is.EqualTo(2));
        board.Ally.Health.SetCurrentHP(1);
        var eat = new EatFoodAction { Runtime = board.Runtime };
        Assert.That(eat.CanPerform(board.Hero), Is.False, "the druid is not hurt");
        Assert.That(await eat.ExecuteWithResultAsync(board.Ally), Is.EqualTo(ActionExecutionResult.Completed));
        Assert.That(board.Ally.Health.CurrentHP, Is.InRange(11, 21));
        Assert.That(WayfarerFeature.State(board.Hero).Food, Is.Zero);
        Assert.That(eat.CanPerform(board.Ally), Is.False);
    }

    // Choices kept in a build

    [Test]
    public void EveryClassFeatureOptionBuildsAndReplacesTheDefault() => Assert.Multiple(() =>
    {
        foreach (var option in FreeplayOptions.All.Where(o => o.Slot == Feature))
        {
            // An adept benefit needs its implement from level 5.
            (int, string, string)[] earlier = option.Id is "adept-amulet" or "adept-weapon" ? [(5, Feature, option.Id.Replace("adept", "implement"))] : [];
            var hero = Hero(option.Heroes.Single(), option.Level, [.. earlier, (option.Level, Feature, option.Id)]);
            Assert.That(RosterFeats.Has(hero, option.Id), option.Id);
            int count = hero.Features.ActiveFeatures.Count(f => FreeplayOptions.All.Any(o => o.Slot == Feature && o.Level == option.Level && o.Id == f.FeatureId));
            Assert.That(count, Is.EqualTo(1), option.Id);
        }
    });

    [Test]
    public void AnOldBuildWithoutTheNewChoicesStillHasTheirDefaults()
    {
        Assert.That(RosterFeats.Has(Hero("aldric", 5), "lay-on-hands"));
        Assert.That(RosterFeats.Has(Hero("aldric", 5), "blessing-swiftness"));
        Assert.That(RosterFeats.Has(Hero("hazel", 5), "implement-amulet"));
    }

    [TestCase("oskar")] [TestCase("wynn")] [TestCase("vasska")] [TestCase("flick")] [TestCase("hilde")]
    public void ASpontaneousCasterPicksItsSignatureSpell(string id)
    {
        PF2eCharacter Build(params FreeplaySignature[] picks) => PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = id, Signatures = picks.ToList() }, 5);
        string Signature(PF2eCharacter hero) => WayfarerCasting.BaseId(hero.Spellcasting.GetSignatureSpell(1));
        var plain = Build();
        string other = plain.Spellcasting.LeveledSpells.Where(s => s.Spell.SpellLevel == 1 && !s.Spell.IsFocusSpell).Select(WayfarerCasting.BaseId).First(s => s != Signature(plain));
        Assert.That(Signature(Build(new FreeplaySignature(1, other))), Is.EqualTo(other));
    }

    // ---- familiars

    [TestCase("spore", 1, 3)] [TestCase("spore", 6, 4)] [TestCase("grub", 1, 3)]
    public void AFamiliarHasItsNumberOfAbilities(string id, int level, int count)
    {
        var bond = PF2e.Companions.FamiliarBond.For(Hero(id, level))!;
        Assert.That(bond.Abilities, Has.Count.EqualTo(count));
        Assert.That(bond.Creature.Health.IsFullHealth);
        Assert.That(bond.Has("plant"), Is.EqualTo(id == "grub"));
        Assert.That(bond.ReturnsAtDailyPreparations, Is.EqualTo(id == "spore"));
    }

    [Test]
    public void SavedFamiliarPicksReplaceTheDefaultsAndWoundsComeBack()
    {
        var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "spore", Familiar = ["flier", "fast-movement:fly", "no-such-ability"] }, 3);
        var bond = PF2e.Companions.FamiliarBond.For(hero)!;
        Assert.That(bond.Abilities.Select(a => a.ToString()).Take(2), Is.EqualTo(new[] { "flier", "fast-movement:fly" }));
        Assert.That(bond.Abilities, Has.Count.EqualTo(3));
        bond.Creature.Health.SetCurrentHP(4);
        var saved = System.Text.Json.JsonSerializer.Deserialize<FreeplayResources>(System.Text.Json.JsonSerializer.Serialize(FreeplayResources.Capture(hero)))!;
        var again = Hero("spore", 3);
        saved.Restore(again);
        Assert.That(PF2e.Companions.FamiliarBond.For(again)!.Creature.Health.CurrentHP, Is.EqualTo(4));
        Assert.That(PF2e.Companions.FamiliarBond.For(again)!.Has("flier"), Is.False, "the build owns the abilities");
    }

    [Test]
    public async Task AHexAndItsSustainFormIceAroundTheFamiliar()
    {
        using var board = new Board(Hero("spore", 3, (2, FreeplayOptions.Class, "lesson-elements")));
        var bond = board.Session.Familiars.Single();
        bond.JoinEncounter(board.Runtime.World.Turns);
        var zones = PF2e.Spellcasting.Zones.SpellZoneRegistry.For(board.Runtime);
        await board.Use("elemental-betrayal", board.Foe, "fire");
        Assert.That(board.Prompts.Select(p => p.ReactionName), Does.Contain("Familiar of Freezing Rime"));
        Assert.That(zones.Zones.Single().Tiles, Has.Count.EqualTo(9));
        Assert.That(zones.ExtraMovementCostAt(bond.Creature.GridPosition), Is.GreaterThan(0));
        zones.End(zones.Zones.Single());
        foreach (var entry in board.Hero.Spellcasting.SustainedSpells.GetActiveSpells()) entry.SustainedThisTurn = false;
        var sustain = new SustainSpellAction { Runtime = board.Runtime };
        Assert.That(await sustain.ExecuteWithResultAsync(board.Hero), Is.EqualTo(ActionExecutionResult.Completed));
        await board.Runtime.Lifetime.DrainAsync();
        Assert.That(zones.Zones, Has.Count.EqualTo(1));
    }
}
