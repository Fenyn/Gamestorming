using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Presets;
using Ungilded.Rules;
using Ungilded.Tutorial;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class CombatEventsSpike
{
    private async Task CheckAwaitedShieldBlock()
    {
        var hero = Fighter();
        var attacker = Attacker();
        var fight = await Fight.Start(Setup(hero, (attacker, new PF2eVec(3, 2))));
        try
        {
            if (!Ensure("Shield Block: the hero's turn starts", fight.Started)) return;
            Check("Shield Block: the hero raises the shield", await fight.Actions.ExecuteRaiseShield(hero) == ActionExecutionResult.Completed);
            fight.Mark();
            var opened = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            var answer = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            fight.Session.ReactionPromptHandler = _ => { opened.TrySetResult(); return answer.Task; };
            attacker.Actions.RefillActions();
            fight.Runtime.Random.EnqueueD20(fight.Session.Query(() => TutorialHooks.D20For(attacker, hero, DegreeOfSuccess.Success)) ?? 15);
            fight.Runtime.Random.EnqueueDie(8);

            var strike = fight.Actions.ExecuteStrike(attacker, hero);
            bool prompted = await Completes(opened.Task);
            var waiting = fight.Outcomes.LastOrDefault() as ReactionDecisionOutcome;
            Check("Shield Block: the engine waits on the prompt, and the wait is the last recorded outcome", prompted
                && waiting is { Phase: ReactionDecisionPhase.Awaiting, Awaited: true } && ReferenceEquals(waiting.Target, hero));
            Check("Shield Block: no damage is recorded or presented while the prompt waits",
                !fight.Outcomes.OfType<DamageOutcome>().Any() && !fight.Presented.Any(e => e.Type == BattleEventType.DamageDealt));
            answer.SetResult(true);
            Check("Shield Block: the strike completes after the answer", await Completes(strike) && strike.Result == ActionExecutionResult.Completed);

            var accepted = fight.Outcomes.OfType<ReactionDecisionOutcome>().FirstOrDefault(d => d.Phase == ReactionDecisionPhase.Accepted);
            var block = fight.Outcomes.OfType<ShieldBlockOutcome>().FirstOrDefault();
            var damage = fight.Outcomes.OfType<DamageOutcome>().FirstOrDefault();
            Check("Shield Block: awaiting, accepted, block and damage come in engine order", waiting != null && accepted != null
                && block != null && damage != null && waiting.Sequence < accepted.Sequence && accepted.Sequence < block.Sequence
                && block.Sequence < damage.Sequence);
            var shown = fight.Presented.Where(e => e.Type == BattleEventType.DamageDealt).ToList();
            Check($"Shield Block: one hit presents the blocked amount ({damage?.Amount} after {block?.Blocked} blocked)",
                shown.Count == 1 && ReferenceEquals(shown[0].Outcome, damage) && shown[0].IntValue == damage?.Amount);
            Check($"Shield Block: the roll, then the hit ({fight.Order()})", fight.Order() == "Atk,Dmg");
            CheckOnce("Shield Block", fight);
        }
        finally { await fight.End(); }
    }

    private async Task CheckReactionKill()
    {
        var hero = Fighter();
        var mover = DyingRat();
        var bystander = Foe();
        var fight = await Fight.Start(Setup(hero, (mover, new PF2eVec(3, 2)), (bystander, new PF2eVec(8, 6))));
        try
        {
            if (!Ensure("Reaction kill: the hero's turn starts", fight.Started)) return;
            mover.Actions.RefillActions();
            fight.Runtime.Random.EnqueueD20(fight.Session.Query(() => TutorialHooks.D20For(hero, mover, DegreeOfSuccess.Success)) ?? 15);
            await fight.Actions.ExecuteStride(mover, new PF2eVec(5, 2));

            Check("Reaction kill: the Reactive Strike killed the mover", mover.Health.IsDead);
            var damage = fight.Outcomes.OfType<DamageOutcome>().FirstOrDefault(d => ReferenceEquals(d.Target, mover));
            var death = fight.Outcomes.OfType<DeathOutcome>().FirstOrDefault(d => ReferenceEquals(d.Target, mover));
            var reaction = damage?.Action;
            Check("Reaction kill: the hit belongs to the hero's reaction, triggered by the mover's Stride",
                reaction is { IsReaction: true } && ReferenceEquals(reaction.Actor, hero)
                && reaction.Parent?.ActionId == "stride" && ReferenceEquals(reaction.Parent.Actor, mover));
            Check("Reaction kill: the death follows the hit under the same reaction", death != null && damage != null
                && death.Sequence > damage.Sequence && ReferenceEquals(death.Action, reaction));
            Check($"Reaction kill: the roll, the hit, then one death ({fight.Order()})", fight.Order() == "Atk,Dmg,Died");
            CheckOnce("Reaction kill", fight);
        }
        finally { await fight.End(); }
    }

    private async Task CheckSharedHealth()
    {
        var summoner = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find("hilde")!, 1);
        var attacker = Attacker();
        var fight = await Fight.Start(Setup(summoner, (attacker, new PF2eVec(8, 6))));
        try
        {
            if (!Ensure("Shared HP: the summoner's turn starts", fight.Started)) return;
            var eidolon = EidolonLink.For(summoner)?.Eidolon;
            if (!Ensure("Shared HP: the summoner has an eidolon", eidolon != null)) return;
            var grid = fight.Session.Grid;
            var tile = new[] { new PF2eVec(1, 0), new PF2eVec(0, 1), new PF2eVec(-1, 0), new PF2eVec(0, -1) }
                .Select(step => eidolon!.GridPosition + step)
                .FirstOrDefault(t => grid.GetTile(t) is { IsBlocked: false } && grid.GetGroundOccupant(t) == null);
            fight.Session.Run(() => grid.MoveCreature(attacker, tile));
            attacker.Actions.RefillActions();
            fight.Runtime.Random.EnqueueD20(fight.Session.Query(() => TutorialHooks.D20For(attacker, eidolon!, DegreeOfSuccess.Success)) ?? 15);
            fight.Runtime.Random.EnqueueDie(8);

            Check("Shared HP: the strike on the eidolon completes", await fight.Actions.ExecuteStrike(attacker, eidolon!) == ActionExecutionResult.Completed);
            var damage = fight.Outcomes.OfType<DamageOutcome>().ToList();
            Check("Shared HP: one damage outcome for the shared pool, named for the summoner",
                damage.Count == 1 && ReferenceEquals(damage[0].Target, summoner) && ReferenceEquals(damage[0].Pool, eidolon!.Health));
            Check($"Shared HP: one presented hit for two bodies ({fight.Order()})", fight.Order() == "Atk,Dmg");
            CheckOnce("Shared HP", fight);
        }
        finally { await fight.End(); }
    }

    private async Task CheckStrideSteps()
    {
        var hero = Fighter();
        var fight = await Fight.Start(Setup(hero, (Foe(), new PF2eVec(8, 6))));
        try
        {
            if (!Ensure("Stride: the hero's turn starts", fight.Started)) return;
            Check("Stride completes through the session", await fight.Actions.ExecuteStride(hero, new PF2eVec(4, 2)) == ActionExecutionResult.Completed);
            var steps = fight.Presented.Where(e => e.Type == BattleEventType.MovementStep).Select(e => e.Outcome as MovementOutcome).ToList();
            Check($"Stride: each presented step carries a movement outcome ({steps.Count} steps)", steps.Count == 2 && steps.All(s => s != null));
            Check("Stride: the steps belong to one Stride occurrence and come in engine order", steps.Count == 2
                && steps.All(s => s!.Action?.ActionId == "stride" && ReferenceEquals(s.Action, steps[0]!.Action))
                && steps[0]!.Sequence < steps[1]!.Sequence && steps[1]!.Path[^1] == new PF2eVec(4, 2));
        }
        finally { await fight.End(); }
    }

    private static PF2eCharacter Attacker() => PrologueCast.BuildPlayer(teamId: 2);

    private static async Task<bool> Completes(Task task)
    {
        try { await task.WaitAsync(TimeSpan.FromSeconds(5)); return true; }
        catch (TimeoutException) { return false; }
    }
}
