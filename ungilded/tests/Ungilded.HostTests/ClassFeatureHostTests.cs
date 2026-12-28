using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>The class features the printed classes give by level, read from the heroes the game builds.</summary>
[TestFixture, NonParallelizable]
public class ClassFeatureHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static PF2eCharacter Hero(string id, int level) => PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = id }, level);

    private static DegreeOfSuccess AfterSave(PF2eCharacter hero, SavingThrow save)
    {
        var ctx = new DegreeAdjustmentContext { CheckType = DegreeCheckType.SavingThrow, Actor = hero, SaveType = save,
            OriginalDegree = DegreeOfSuccess.Success, AdjustedDegree = DegreeOfSuccess.Success };
        hero.RuleEvents.Publish(ctx);
        return ctx.AdjustedDegree;
    }

    [TestCase("player", 9, SavingThrow.Fortitude, ProficiencyLevel.Master)]
    [TestCase("elara", 7, SavingThrow.Reflex, ProficiencyLevel.Master)]
    [TestCase("elara", 9, SavingThrow.Fortitude, ProficiencyLevel.Expert)]
    [TestCase("tharr", 9, SavingThrow.Will, ProficiencyLevel.Master)]
    [TestCase("arkus", 7, SavingThrow.Fortitude, ProficiencyLevel.Master)]
    [TestCase("josen", 7, SavingThrow.Will, ProficiencyLevel.Master)]
    [TestCase("oskar", 7, SavingThrow.Will, ProficiencyLevel.Master)]
    [TestCase("hazel", 7, SavingThrow.Will, ProficiencyLevel.Master)]
    [TestCase("thistle", 7, SavingThrow.Reflex, ProficiencyLevel.Master)]
    [TestCase("raven", 7, SavingThrow.Reflex, ProficiencyLevel.Master)]
    [TestCase("wynn", 9, SavingThrow.Will, ProficiencyLevel.Master)]
    [TestCase("aldric", 9, SavingThrow.Fortitude, ProficiencyLevel.Master)]
    [TestCase("sera", 9, SavingThrow.Will, ProficiencyLevel.Master)]
    public void ASaveMasteryArrivesAtItsLevel(string id, int level, SavingThrow save, ProficiencyLevel rank)
    {
        var before = Hero(id, level - 1); var after = Hero(id, level);
        Assert.Multiple(() =>
        {
            Assert.That(AfterSave(before, save), Is.EqualTo(DegreeOfSuccess.Success), "one level early");
            Assert.That(AfterSave(after, save), Is.EqualTo(DegreeOfSuccess.CriticalSuccess));
            Assert.That(after.Stats.CharacterClass.GetSaveProficiency(save, level), Is.EqualTo(rank));
        });
    }

    /// <summary>Perception, the three saves, martial weapons and spells at level 1, from the printed class tables.</summary>
    [TestCase("arkus", "EETE T-")] [TestCase("flick", "TTTE -T")] [TestCase("aldric", "TETE TT")] [TestCase("spore", "TTTE -T")]
    [TestCase("josen", "TEEE --")] [TestCase("thistle", "EEET T-")] [TestCase("grub", "TTTE -T")] [TestCase("sera", "TETE TT")]
    [TestCase("oskar", "TTTE -T")] [TestCase("hazel", "EETE T-")] [TestCase("wynn", "ETTE TT")] [TestCase("vasska", "TTTE -T")]
    [TestCase("hilde", "TETE -T")] [TestCase("raven", "ETEE T-")]
    public void StartingRanksFollowTheClassTables(string id, string ranks)
    {
        var c = Hero(id, 1).Stats.CharacterClass;
        var found = new[] { c.PerceptionProficiency, c.FortitudeProficiency, c.ReflexProficiency, c.WillProficiency, c.MartialWeaponProficiency, c.SpellProficiency };
        var printed = ranks.Replace(" ", "").Select(r => r switch { 'E' => ProficiencyLevel.Expert, 'T' => ProficiencyLevel.Trained, _ => ProficiencyLevel.Untrained });
        Assert.That(found, Is.EqualTo(printed));
    }

    [Test]
    public void PerceptionRanksFollowTheClassTables() => Assert.Multiple(() =>
    {
        foreach (var (id, level, rank) in new[] { ("player", 6, ProficiencyLevel.Expert), ("player", 7, ProficiencyLevel.Master),
            ("elara", 7, ProficiencyLevel.Master), ("tharr", 4, ProficiencyLevel.Trained), ("tharr", 5, ProficiencyLevel.Expert) })
            Assert.That(Hero(id, level).Stats.CharacterClass.GetPerceptionProficiency(level), Is.EqualTo(rank), $"{id} {level}");
        Assert.That(Hero("vasska", 5).Stats.CharacterClass.GetSaveProficiency(SavingThrow.Will, 5), Is.EqualTo(ProficiencyLevel.Expert),
            "the Psychic's Will stays expert");
    });

    [TestCase("player", 3)] [TestCase("elara", 2)]
    public void WeaponSpecializationAddsDamageByRank(string id, int bonus)
    {
        int Added(int level)
        {
            using var board = new Board(Hero(id, level));
            var strike = board.Strike(d20: 19);
            return strike.DamageResult.BonusDamageEntries?.Where(e => e.Source == "Weapon Specialization").Sum(e => e.FlatBonus) ?? 0;
        }
        Assert.Multiple(() => { Assert.That(Added(6), Is.Zero); Assert.That(Added(7), Is.EqualTo(bonus)); });
    }

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero, Enemy;
        public readonly List<ReactionPromptView> Prompts = new();
        public int? Pick = 0;

        public Board(PF2eCharacter hero, PF2eCharacter? enemy = null)
        {
            Hero = hero;
            Enemy = enemy ?? PresetCharacters.BuildRecruit(1, teamId: 2);
            Session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                Party = { (Hero, new PF2eVec(2, 2)) }, Enemies = { (Enemy, new PF2eVec(3, 2)) } });
            Session.Run(() => { Enemy.Health.OverrideMaxHP(500); Enemy.Health.SetCurrentHP(500); });
            Session.ReactionPromptHandler = view =>
            {
                Prompts.Add(view);
                if (Pick is not { } pick) return Task.FromResult(false);
                if (view.Options is { Count: > 0 }) view.Choice.Index = pick;
                return Task.FromResult(true);
            };
        }

        public StrikeContext Strike(int d20) => StrikeAsync(Hero, Enemy, d20).GetAwaiter().GetResult();

        public async Task<StrikeContext> StrikeAsync(ICharacter by, ICharacter target, int d20)
        {
            using var _ = Session.Runtime!.Enter();
            StrikeContext? strike = null;
            Session.Runtime.Random.EnqueueD20(d20);
            await StrikeResolver.ExecuteStrike(by, target, new StrikeAction { Runtime = Session.Runtime }, onHit: hit => strike = hit);
            await Session.Runtime.Lifetime.DrainAsync();
            Assert.That(strike, Is.Not.Null, "the Strike hits");
            return strike!;
        }

        public void Dispose() => Session.Teardown();
    }

    private static int Speed(Board board)
    {
        using var _ = board.Session.Runtime!.Enter();
        return StatsCalculator.GetEffectiveSpeed(board.Enemy, MovementMode.Land);
    }

    [TestCase(0, 1, 0)] [TestCase(1, 0, 10)] [TestCase(null, 0, 0)]
    public async Task ElaraPicksHerDebilitation(int? pick, int enfeebled, int slowed)
    {
        using var board = new Board(Hero("elara", 9)) { Pick = pick };
        int speed = Speed(board);
        using (board.Session.Runtime!.Enter()) board.Enemy.Conditions.AddCondition(ConditionDatabase.Instance.OffGuard);
        await board.StrikeAsync(board.Hero, board.Enemy, 19);
        Assert.Multiple(() =>
        {
            Assert.That(board.Prompts.Single(p => p.Title == "Debilitating Strike").Options, Is.EqualTo(new[] { "Enfeebled 1", "Speed -10 feet" }));
            Assert.That(board.Enemy.Conditions.GetConditionValue(ConditionDatabase.Instance.Enfeebled), Is.EqualTo(enfeebled));
            Assert.That(speed - Speed(board), Is.EqualTo(slowed));
        });
    }

    [Test]
    public async Task ElaraNeedsAnOffGuardFoeToDebilitate()
    {
        using var board = new Board(Hero("elara", 9));
        await board.StrikeAsync(board.Hero, board.Enemy, 19);
        Assert.That(board.Prompts.Where(p => p.Title == "Debilitating Strike"), Is.Empty);
    }

    /// <summary>Fury resists weapon damage only. Every instinct needs Rage, and level 9.</summary>
    [TestCase("fury", "", DamageType.Slashing, "", true)]
    [TestCase("fury", "", DamageType.Slashing, "unarmed", false)]
    [TestCase("fury", "", DamageType.Fire, "", false)]
    [TestCase("animal", "bear", DamageType.Piercing, "unarmed", true)]
    [TestCase("animal", "bear", DamageType.Bludgeoning, "", false)]
    [TestCase("giant", "fire", DamageType.Fire, "", true)]
    [TestCase("giant", "fire", DamageType.Cold, "", false)]
    [TestCase("giant", "", DamageType.Cold, "", true)]
    [TestCase("spirit", "", DamageType.Void, "", true)]
    public void RagingResistanceFollowsTheInstinct(string instinct, string choice, DamageType type, string trait, bool resists)
    {
        int Resisted(int level, bool rage)
        {
            var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "arkus", Instinct = instinct, InstinctChoice = choice }, level);
            using var board = new Board(hero);
            using var _ = board.Session.Runtime!.Enter();
            if (rage) hero.Combat.Rage.Begin();
            return hero.DefenseProfile.GetResistance(type, new DamageResult { DamageType = type, TotalDamage = 20, Cause = DamageCause.Strike,
                EffectTraits = trait == "" ? [] : [trait] });
        }
        int con = Hero("arkus", 9).StatProvider.GetAbilityModifier(AbilityScore.Constitution);
        Assert.Multiple(() =>
        {
            Assert.That(Resisted(9, true), Is.EqualTo(resists ? 3 + con : 0));
            Assert.That(Resisted(9, false), Is.Zero, "not raging");
            Assert.That(Resisted(8, true), Is.Zero, "level 8");
        });
    }

    [TestCase("arcane-occult", "arcane", true)] [TestCase("arcane-occult", "divine", false)] [TestCase("divine-primal", "divine", true)]
    public void SuperstitionResistsItsTwoTraditions(string choice, string tradition, bool resists)
    {
        var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "arkus", Instinct = "superstition", InstinctChoice = choice }, 9);
        using var board = new Board(hero);
        using var _ = board.Session.Runtime!.Enter();
        hero.Combat.Rage.Begin();
        int resistance = hero.DefenseProfile.GetResistance(DamageType.Fire,
            new DamageResult { DamageType = DamageType.Fire, TotalDamage = 20, Cause = DamageCause.Spell, EffectTraits = [tradition] });
        Assert.That(resistance > 0, Is.EqualTo(resists));
    }
}
