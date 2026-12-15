using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Freeplay;
using Ungilded.Tutorial;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// R05 typed combat events through a running <see cref="CombatSession"/>. Each case starts a fight,
/// acts during the hero's player turn and checks the presented sequence: every HP outcome (damage,
/// healing, death) reaches the presenter exactly once, carried by its event, and each HP pool shows
/// its outcomes in engine order. Cases: Double Slice, Swipe, Double Shot, Triple Shot, an awaited
/// Shield Block, a Reactive Strike kill, shared eidolon HP, a heal spell, Lay on Hands, a drunk
/// elixir, a persistent damage tick, the movement outcomes of a Stride, a bomb with a direct hit, a weakness
/// and a lethal splash, a spell captured on the runner's channel, a skill action on a target no one
/// watched before, and the order of a Shove and its follow.
/// </summary>
public partial class CombatEventsSpike : SpikeBase
{
    private DataManager _data = null!;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        _data = data;
        await CheckDoubleSlice();
        await CheckSwipe();
        await CheckVolley(shots: 2);
        await CheckVolley(shots: 3);
        await CheckAwaitedShieldBlock();
        await CheckReactionKill();
        await CheckSharedHealth();
        await CheckHealSpell();
        await CheckLayOnHands();
        await CheckElixir();
        await CheckPersistentTick();
        await CheckStrideSteps();
        await CheckBombOutcomes();
        await CheckSpellOnChannel();
        await CheckUnwatchedSkillTarget();
        await CheckForcedMoveOrder();
    }

    // ---------------------------------------------------------------- Multi-hit actions

    private async Task CheckDoubleSlice()
    {
        var hero = Fighter();
        hero.Equipment.StowShield(hero);
        hero.Equipment.DrawOffHand(new WeaponDefinition { ItemName = "Spike shortsword", DamageDice = new PF2e.Data.DiceFormula(1, 6, 0) });
        hero.Features.GrantFeature(FreeplayOptions.Find("double-slice-fighter").Factory());
        var foe = Foe();
        var fight = await Fight.Start(Setup(hero, (foe, new PF2eVec(3, 2))));
        try
        {
            if (!Ensure("Double Slice: the hero's turn starts", fight.Started)) return;
            fight.Runtime.Random.EnqueueD20(20, 20);
            var result = await fight.Actions.ExecuteSkillAction(hero, "double-slice", foe.GridPosition);
            Check("Double Slice completes through the session", result == ActionExecutionResult.Completed);
            string order = fight.Order();
            Check($"Double Slice: two rolls, the action, then one combined hit ({order})", order == "Atk,Atk,Use,Dmg");
            CheckIdentity("Double Slice", fight, "double-slice", hits: 1);
            CheckOnce("Double Slice", fight);
        }
        finally { await fight.End(); }
    }

    private async Task CheckSwipe()
    {
        var hero = Fighter();
        hero.Features.GrantFeature(FreeplayOptions.Find("swipe-fighter").Factory());
        var first = Foe();
        var second = Foe();
        var fight = await Fight.Start(Setup(hero, (first, new PF2eVec(3, 2)), (second, new PF2eVec(3, 3))));
        try
        {
            if (!Ensure("Swipe: the hero's turn starts", fight.Started)) return;
            fight.Actions.FighterFeatTargetChooser = (_, options) => Task.FromResult(options.Contains(second) ? second : options[0]);
            fight.Runtime.Random.EnqueueD20(20);
            var result = await fight.Actions.ExecuteSkillAction(hero, "swipe", first.GridPosition);
            Check("Swipe completes through the session", result == ActionExecutionResult.Completed);
            string order = fight.Order();
            Check($"Swipe: one roll per target, the action, then each target's hit ({order})", order == "Atk,Atk,Use,Dmg,Dmg");
            var strikes = fight.Outcomes.OfType<StrikeOutcome>().ToList();
            var hits = fight.Outcomes.OfType<DamageOutcome>().ToList();
            Check("Swipe: both Strikes resolve before either hit lands, as the engine applies them",
                strikes.Count == 2 && hits.Count == 2 && strikes.Max(s => s.Sequence) < hits.Min(h => h.Sequence));
            var hit = fight.Presented.Where(e => e.Type == BattleEventType.DamageDealt).Select(e => e.Target).ToList();
            Check("Swipe: the hits land on the first target, then the second", hit.SequenceEqual(new ICharacter[] { first, second }));
            CheckIdentity("Swipe", fight, "swipe", hits: 2);
            CheckOnce("Swipe", fight);
        }
        finally { await fight.End(); }
    }

    private async Task CheckVolley(int shots)
    {
        string id = shots == 3 ? "triple-shot" : "double-shot";
        string label = shots == 3 ? "Triple Shot" : "Double Shot";
        var hero = Fighter();
        hero.Stats.Level = 6;
        hero.Features.GrantFeature(FreeplayOptions.Find("double-shot-fighter").Factory());
        if (shots == 3) hero.Features.GrantFeature(FreeplayOptions.Find("triple-shot-fighter").Factory());
        hero.Equipment.StowShield(hero);
        hero.Equipment.StowMainHand();
        hero.Equipment.DrawMainHand(new WeaponDefinition { ItemName = "Spike bow", RangeFeet = 60, Reload = 0 });
        var first = Foe();
        var second = Foe();
        var fight = await Fight.Start(Setup(hero, (first, new PF2eVec(5, 2)), (second, new PF2eVec(5, 4))));
        try
        {
            if (!Ensure($"{label}: the hero's turn starts", fight.Started)) return;
            fight.Actions.FighterFeatTargetChooser = (_, options) => Task.FromResult(options.Contains(second) ? second : options[0]);
            fight.Runtime.Random.EnqueueD20(20, 20, 20, 20);
            var result = await fight.Actions.ExecuteSkillAction(hero, id, first.GridPosition);
            Check($"{label} completes through the session", result == ActionExecutionResult.Completed);
            string order = fight.Order();
            string expected = string.Join(",", Enumerable.Repeat("Atk,Dmg", shots)) + ",Use";
            Check($"{label}: every shot's roll is followed by its hit before the next shot ({order})", order == expected);
            CheckIdentity(label, fight, id, hits: shots);
            CheckOnce(label, fight);
        }
        finally { await fight.End(); }
    }

    // ---------------------------------------------------------------- Checks

    /// <summary>Every HP outcome of the case presents exactly once, every presented HP event carries
    /// its outcome, and each pool shows its outcomes in engine order.</summary>
    private void CheckOnce(string label, Fight fight)
    {
        var hp = fight.Outcomes.Where(o => o is DamageOutcome or HealingOutcome or DeathOutcome).ToList();
        var shown = fight.Presented.SelectMany(e => e.Outcomes).ToList();
        int notOnce = hp.Count(o => shown.Count(s => ReferenceEquals(s, o)) != 1);
        Check($"{label}: each of {hp.Count} HP outcomes presents exactly once ({notOnce} do not)",
            hp.Count > 0 && notOnce == 0 && shown.Distinct().Count() == shown.Count);
        int bare = fight.Presented.Count(e => e.Type is BattleEventType.DamageDealt or BattleEventType.Healed
            or BattleEventType.CreatureDied && e.Outcomes.Count == 0);
        Check($"{label}: every presented HP event carries its outcome ({bare} without)", bare == 0);
        bool ordered = shown.Where(o => Pool(o) != null).GroupBy(Pool)
            .All(pool => pool.Select(o => o.Sequence).SequenceEqual(pool.Select(o => o.Sequence).OrderBy(s => s)));
        Check($"{label}: each HP pool presents in engine order", ordered);
    }

    private bool Ensure(string label, bool ok)
    {
        Check(label, ok);
        return ok;
    }

    private void CheckIdentity(string label, Fight fight, string actionId, int hits)
    {
        var damage = fight.Outcomes.OfType<DamageOutcome>().ToList();
        Check($"{label}: {hits} damage outcomes recorded ({damage.Count})", damage.Count == hits);
        Check($"{label}: every hit carries the action identity '{actionId}' and one occurrence",
            damage.Count > 0 && damage.All(d => d.Action?.ActionId == actionId) && damage.Select(d => d.Action).Distinct().Count() == 1);
    }

    private static Health? Pool(CombatOutcome outcome) => outcome switch
    {
        DamageOutcome damage => damage.Pool,
        HealingOutcome healing => healing.Pool,
        DeathOutcome death => death.Pool,
        _ => null,
    };

    // ---------------------------------------------------------------- Harness

    private static PF2eCharacter Fighter() => PrologueCast.BuildPlayer();

    private static PF2eCharacter Foe(int hp = 1000)
    {
        var foe = PrologueCast.BuildFriend(teamId: 2);
        foe.Health.OverrideMaxHP(hp);
        return foe;
    }

    /// <summary>A giant rat at 1 HP. A creature dies at 0 HP; a PC foe would only start dying.</summary>
    private PF2eCharacter DyingRat()
    {
        var rat = CreatureFactory.Create(_data.ResolveCreature(Ungilded.Data.EncounterTables.GiantRat)!, teamId: 2);
        rat.Health.SetCurrentHP(1);
        return rat;
    }

    private static CombatSetup Setup(ICharacter hero, params (ICharacter Unit, PF2eVec Tile)[] enemies) => new()
    {
        GridWidth = 10, GridHeight = 8, FixedInitiative = true,
        Party = new() { (hero, new PF2eVec(2, 2)) },
        Enemies = enemies.ToList(),
    };

    /// <summary>A session parked on the hero's first player turn. Outcomes and presented events
    /// are recorded from that point.</summary>
    private sealed class Fight
    {
        private Task? _run;
        private int _presentedMark, _outcomeMark;
        private readonly List<BattleEvent> _presented = new();
        private readonly List<CombatOutcome> _outcomes = new();
        public CombatSession Session { get; } = new();
        public EncounterEvents Events { get; private set; } = null!;
        public EncounterRuntime Runtime => Session.Runtime!;
        public bool Started { get; private set; }
        public PlayerActionExecutor Actions => Session.PlayerActions;
        public IReadOnlyList<BattleEvent> Presented => _presented.Skip(_presentedMark).ToList();
        public IReadOnlyList<CombatOutcome> Outcomes => _outcomes.Skip(_outcomeMark).ToList();

        public static async Task<Fight> Start(CombatSetup setup, TutorialHooks? hooks = null, bool waitForHero = true)
        {
            var fight = new Fight();
            var heroTurn = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            fight.Session.Setup(setup, null, hooks);
            fight.Events = fight.Runtime.Events;
            fight.Events.OnOutcome += fight._outcomes.Add;
            fight.Session.SetPresenter(_ => Task.CompletedTask);
            fight.Session.EventPresented += fight._presented.Add;
            fight.Session.PlayerTurnStarted += _ => heroTurn.TrySetResult();
            fight._run = fight.Session.RunAsync();
            if (!waitForHero) return fight;
            try { await heroTurn.Task.WaitAsync(TimeSpan.FromSeconds(5)); fight.Started = true; }
            catch (TimeoutException) { }
            fight.Mark();
            return fight;
        }

        public Task Run => _run ?? Task.CompletedTask;

        public void Mark()
        {
            _presentedMark = _presented.Count;
            _outcomeMark = _outcomes.Count;
        }

        /// <summary>Attack rolls, hits, heals, deaths and action reports, in presented order.</summary>
        public string Order() => string.Join(",", Presented.Select(e => e.Type switch
        {
            BattleEventType.AttackRolled => "Atk",
            BattleEventType.DamageDealt => "Dmg",
            BattleEventType.Healed => "Heal",
            BattleEventType.CreatureDied => "Died",
            BattleEventType.ActionUsed => "Use",
            _ => null,
        }).Where(s => s != null));

        public async Task End()
        {
            Session.Teardown();
            try { await Run.WaitAsync(TimeSpan.FromSeconds(5)); }
            catch (TimeoutException) { }
            catch (OperationCanceledException) { }
        }
    }
}
