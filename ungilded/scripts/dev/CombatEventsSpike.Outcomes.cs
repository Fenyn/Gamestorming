using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Grid;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Presets;
using Ungilded.Tutorial;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// R05 leftovers: bomb popups from damage outcomes, a spell captured on the runner's channel, a
/// target no one watched before the action, and the order of a forced move.
/// </summary>
public partial class CombatEventsSpike
{
    private const string BoltSpellId = "events-bolt";

    private async Task CheckBombOutcomes()
    {
        var hero = PrologueCast.BuildFriend();
        var primary = Foe();
        primary.DefenseProfile.AddWeakness(new DamageAffinity(DamageType.Acid, 2), this);
        var rat = DyingRat();
        var fight = await Fight.Start(Setup(hero, (primary, new PF2eVec(4, 2)), (rat, new PF2eVec(5, 2))));
        BombThrowResult? thrown = null;
        void Resolved(BombThrowResult result) => thrown = result;
        fight.Events.BombResolved += Resolved;
        try
        {
            if (!Ensure("Bomb: the alchemist's turn starts", fight.Started)) return;
            int primaryBefore = primary.Health.CurrentHP;
            fight.Runtime.Random.EnqueueD20(fight.Session.Query(() => TutorialHooks.D20For(hero, primary, DegreeOfSuccess.Success)) ?? 15);
            var status = await fight.Actions.ExecuteBombThrow(hero, BombActions.IdFor(AlchemicalItems.AcidFlaskLesser()), primary);
            Check("Bomb: the throw completes through the session", status == ActionExecutionResult.Completed);
            if (!Ensure("Bomb: the flask hits and splashes the rat", thrown is { Hit: true } && thrown.Splash.Any(s => s.Creature == rat))) return;

            var hits = fight.Presented.Where(e => e.Type == BattleEventType.DamageDealt).ToList();
            var direct = hits.FirstOrDefault(e => e.Target == primary);
            var splash = hits.FirstOrDefault(e => e.Target == rat);
            var directOutcome = direct?.Outcome as DamageOutcome;
            var splashOutcome = splash?.Outcome as DamageOutcome;
            Check("Bomb: each hit carries the outcome of its own damage instance",
                directOutcome?.Damage == thrown!.PrimaryDamage && splashOutcome?.Damage == thrown.Splash.Single(s => s.Creature == rat).Damage);
            Check($"Bomb: the direct popup shows the outcome's {directOutcome?.Amount} HP, the HP the target lost",
                direct != null && directOutcome != null && direct.IntValue == directOutcome.Amount
                && primaryBefore - primary.Health.CurrentHP == directOutcome.Amount);
            Check("Bomb: the direct log parts come from the throw and the outcome (direct, splash, weakness 2)",
                direct != null && direct.Get(BombEventKeys.Direct, 0) == thrown.DirectDamageAmount
                && direct.Get(BombEventKeys.Splash, 0) == thrown.PrimarySplashAmount
                && direct.Get(BombEventKeys.Weakness, 0) == 2 && directOutcome?.Damage?.WeaknessApplied == 2);
            Check("Bomb: the direct hit has no Splash label and keeps the throw's degree",
                direct != null && direct.Get<string>(BombEventKeys.PopupLabel) == null && direct.Degree == thrown.Degree);
            Check($"Bomb: the splash popup shows the outcome's {splashOutcome?.Amount} HP with the Splash label",
                splash != null && splashOutcome != null && splash.IntValue == splashOutcome.Amount
                && splash.Get(BombEventKeys.SplashOnly, false) && splash.Get<string>(BombEventKeys.PopupLabel) == "Splash"
                && splash.Get(BombEventKeys.Splash, 0) == splashOutcome.Damage!.PreMitigationDamage
                && splash.Get(BombEventKeys.Weakness, 0) == 0);
            Check($"Bomb: the throw, the direct hit, the splash, then the rat's death ({fight.Order()})", fight.Order() == "Atk,Dmg,Dmg,Died");
            CheckOnce("Bomb", fight);
        }
        finally
        {
            fight.Events.BombResolved -= Resolved;
            await fight.End();
        }
    }

    private async Task CheckSpellOnChannel()
    {
        var hero = Fighter();
        var caster = PrologueCast.BuildFriend();
        caster.Spellcasting = new PF2e.CharacterComponents.Spellcasting(caster, caster.Stats);
        caster.Spellcasting.Sources.Add(new SpellcastingSource { CastingType = SpellcastingType.Prepared });
        caster.Spellcasting.LeveledSpells.Add(new SpellCastAction
        {
            SpellId = BoltSpellId, ActionName = "Events bolt", ActionCostCount = 1, RequiresTarget = true,
            TargetMode = TargetMode.Enemies, Traits = new TraitCollection(), Area = new AreaDefinition { RangeInFeet = 30 },
            Spell = new SpellDefinition
            {
                SpellLevel = 1, DefenseType = SpellDefenseType.None,
                DamageFormula = new DiceFormula(1, 1, 3), DamageType = DamageType.Fire,
            },
        });
        var foe = Foe();
        var setup = Setup(hero, (foe, new PF2eVec(5, 3)));
        setup.Party.Add((caster, new PF2eVec(2, 3)));
        var fight = await Fight.Start(setup);
        int completions = 0;
        bool onChannel = false, offUnbound = false;
        void Completed(SpellCompletionEvent e) { if (e.Caster == caster) completions++; }
        void Casting(ICharacter who)
        {
            if (who != caster) return;
            onChannel = SpellActionsSubscribers(fight.Events) == 1;
            offUnbound = SpellActionsSubscribers(UnboundChannel()) == 0;
        }
        fight.Events.SpellResolved += Completed;
        fight.Events.SpellCasted += Casting;
        try
        {
            if (!Ensure("Spell channel: the hero's turn starts", fight.Started)) return;
            var result = await fight.Actions.ExecuteCast(caster, BoltSpellId, -1, foe.GridPosition);
            Check("Spell channel: the cast completes through the session", result == ActionExecutionResult.Completed);
            Check("Spell channel: the executor's capture is on the runner's channel during the cast, none on the unbound channel",
                onChannel && offUnbound);
            Check("Spell channel: no capture stays subscribed after the cast",
                SpellActionsSubscribers(fight.Events) == 0 && SpellActionsSubscribers(UnboundChannel()) == 0);
            Check("Spell channel: the channel reports the cast once", completions == 1);
            var hit = fight.Presented.SingleOrDefault(e => e.Type == BattleEventType.DamageDealt);
            var outcome = hit?.Outcome as DamageOutcome;
            Check($"Spell channel: one presented hit from the resolved spell ({fight.Order()})",
                hit != null && outcome != null && hit.IntValue == outcome.Amount && outcome.Action?.ActionId == BoltSpellId);
            CheckOnce("Spell channel", fight);
        }
        finally
        {
            fight.Events.SpellResolved -= Completed;
            fight.Events.SpellCasted -= Casting;
            await fight.End();
        }
    }

    private async Task CheckUnwatchedSkillTarget()
    {
        var grid = BattleGrid.CreateFlat(10, 8);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var actor = Fighter();
        actor.Equipment.StowShield(actor);
        var target = Foe();
        grid.PlaceCreature(actor, new PF2eVec(2, 2));
        grid.PlaceCreature(target, new PF2eVec(3, 2));
        scope.Registry.Register(actor);
        var runner = new BattleRunner(scope.Runtime);
        var presented = new List<BattleEvent>();
        var outcomes = new List<CombatOutcome>();
        runner.SetPresenter(evt => { presented.Add(evt); return Task.CompletedTask; });
        runner.Events.OnOutcome += outcomes.Add;
        var executor = new PlayerActionExecutor(runner, grid, PresetSpells.Get);
        scope.Registry.Register(target);
        actor.Actions.RefillActions();
        try
        {
            Check("Unwatched target: no one watches the foe before the action", !runner.IsWatching(target));
            int before = target.Health.CurrentHP;
            scope.Runtime.Random.EnqueueD20(20);
            scope.Runtime.Random.EnqueueDie(4);
            var result = await executor.ExecuteSkillAction(actor, "trip", target.GridPosition);
            Check("Unwatched target: the Trip completes", result == ActionExecutionResult.Completed);
            var damage = outcomes.OfType<DamageOutcome>().Where(o => o.Target == target).ToList();
            Check($"Unwatched target: the critical Trip's damage is an outcome ({before} → {target.Health.CurrentHP} HP)",
                runner.IsWatching(target) && damage.Count == 1 && damage[0].Amount == before - target.Health.CurrentHP && damage[0].Amount > 0);
            var shown = presented.Where(e => e.Type == BattleEventType.DamageDealt && e.Target == target).ToList();
            Check("Unwatched target: the damage presents once, carried by its outcome",
                shown.Count == 1 && damage.Count == 1 && ReferenceEquals(shown[0].Outcome, damage[0]) && shown[0].IntValue == damage[0].Amount
                && presented.SelectMany(e => e.Outcomes).Count(o => ReferenceEquals(o, damage[0])) == 1);
        }
        finally
        {
            runner.Events.OnOutcome -= outcomes.Add;
        }
    }

    private async Task CheckForcedMoveOrder()
    {
        var hero = Fighter();
        hero.Equipment.StowShield(hero);
        var foe = Foe();
        var fight = await Fight.Start(Setup(hero, (foe, new PF2eVec(3, 2))));
        long reported = 0;
        void Mark(BattleEvent evt) { if (evt.Type == BattleEventType.ActionUsed && reported == 0) reported = fight.Events.LastSequence; }
        fight.Session.EventPresented += Mark;
        try
        {
            if (!Ensure("Shove: the hero's turn starts", fight.Started)) return;
            var from = foe.GridPosition;
            var heroFrom = hero.GridPosition;
            fight.Actions.ForcedMovementDestinationChooser = (_, _, options) => Task.FromResult<PF2eVec?>(options[^1]);
            fight.Runtime.Random.EnqueueD20(15);
            var result = await fight.Actions.ExecuteSkillAction(hero, "shove", foe.GridPosition);
            Check("Shove completes through the session", result == ActionExecutionResult.Completed);
            if (!Ensure("Shove: the foe was pushed", foe.GridPosition != from)) return;

            var moves = fight.Outcomes.OfType<MovementOutcome>().Where(m => m.Target == foe).ToList();
            var slide = fight.Presented.SingleOrDefault(e => e.Type == BattleEventType.MovementStarted && e.Source == foe);
            Check($"Shove: one movement outcome per grid move of the foe ({moves.Count})", moves.Count >= 1
                && moves[0].Path[0] == from && moves[^1].Path[^1] == foe.GridPosition);
            Check("Shove: the move is recorded at the engine change, before the action's report is presented",
                moves.Count > 0 && reported > 0 && moves.All(m => m.Sequence < reported));
            Check("Shove: the move belongs to the hero's Shove", moves.All(m => m.Action?.ActionId == "shove" && m.Source == hero));
            Check("Shove: the presented slide carries the engine's movement outcomes",
                slide != null && slide.Outcomes.OfType<MovementOutcome>().SequenceEqual(moves));
            var follow = fight.Outcomes.OfType<MovementOutcome>().Where(m => m.Target == hero).ToList();
            var presentedMoves = fight.Presented.Where(e => e.Type == BattleEventType.MovementStarted).Select(e => e.Source).ToList();
            Check("Shove: the hero follows after the push, in the engine and on the board",
                hero.GridPosition != heroFrom && follow.Count == 1 && moves.Count > 0 && follow[0].Sequence > moves[^1].Sequence
                && presentedMoves.SequenceEqual(new ICharacter[] { foe, hero }));
            var shown = fight.Presented.SelectMany(e => e.Outcomes).Where(o => o is MovementOutcome or DamageOutcome or HealingOutcome or DeathOutcome).ToList();
            Check("Shove: presented HP and movement outcomes follow engine order",
                shown.Select(o => o.Sequence).SequenceEqual(shown.Select(o => o.Sequence).OrderBy(s => s)));
        }
        finally
        {
            fight.Session.EventPresented -= Mark;
            await fight.End();
        }
    }

    /// <summary>SpellResolved subscribers that <see cref="SpellActions"/> added to this channel.</summary>
    private static int SpellActionsSubscribers(EncounterEvents channel)
    {
        var field = typeof(EncounterEvents).GetField(nameof(EncounterEvents.SpellResolved), BindingFlags.Instance | BindingFlags.NonPublic);
        var handlers = (field?.GetValue(channel) as Delegate)?.GetInvocationList() ?? Array.Empty<Delegate>();
        return handlers.Count(h => h.Method.DeclaringType?.FullName?.Contains(nameof(SpellActions)) == true);
    }

    private static EncounterEvents UnboundChannel()
        => (EncounterEvents)typeof(EncounterEvents).GetField("legacy", BindingFlags.Static | BindingFlags.NonPublic)!.GetValue(null)!;
}
