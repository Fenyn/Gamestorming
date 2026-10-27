using System;
using System.Threading.Tasks;
using Ungilded.Combat;
using Ungilded.Content;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.TurnManagement;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    private async Task CheckSuspendedSessionTeardown()
    {
        var session = new CombatSession();
        var release = new TaskCompletionSource();
        Task? run = null;
        int presented = 0, finished = 0;
        session.Setup(LifecycleSetup());
        var originalTurns = session.Runtime!.World.Turns;
        session.SetPresenter(evt => evt.Type == BattleEventType.EncounterStarted ? release.Task : Task.CompletedTask);
        session.EventPresented += _ => presented++;
        session.EncounterFinished += _ => finished++;
        try
        {
            run = session.RunAsync();
            Check("session presenter suspends before initiative", !run.IsCompleted && !originalTurns.IsEncounterActive);
            session.Teardown();
            Check("teardown stops a loop with a non-cooperative presenter", await CompletesNormally(run));

            var next = new CombatSession();
            try
            {
                next.Setup(LifecycleSetup());
                var nextTurns = next.Runtime!.World.Turns;
                var nextRegistry = next.Runtime.World.Registry;
                release.TrySetResult();
                Check("late old presenter leaves the old loop stopped", await CompletesNormally(run));
                Check("teardown prevents late events and victory callbacks", presented == 0 && finished == 0);
                Check("late old presenter cannot restart initiative", !originalTurns.IsEncounterActive);
                Check("late old presenter leaves the next encounter's services", ReferenceEquals(next.Runtime.World.Turns, nextTurns)
                    && ReferenceEquals(next.Runtime.World.Registry, nextRegistry) && nextRegistry.All.Count == 0);
            }
            finally { next.Teardown(); }
        }
        finally
        {
            release.TrySetResult();
            session.Teardown();
            if (run != null) await CompletesNormally(run);
        }
    }

    private async Task CheckParkedPlayerTeardown()
    {
        var session = new CombatSession();
        var started = new TaskCompletionSource();
        Task? run = null;
        int ended = 0, finished = 0, presentedAfterTeardown = 0;
        bool tornDown = false;
        session.Setup(LifecycleSetup());
        session.SetPresenter(_ => Task.CompletedTask);
        session.PlayerTurnStarted += _ => started.TrySetResult();
        session.PlayerTurnEnded += () => ended++;
        session.EncounterFinished += _ => finished++;
        session.EventPresented += _ => { if (tornDown) presentedAfterTeardown++; };
        try
        {
            run = session.RunAsync();
            Check("session parks on its player turn", await CompletesNormally(started.Task)
                && session.PlayerTurnActive && !run.IsCompleted);
            tornDown = true;
            session.Teardown();
            Check("teardown releases a parked player turn without a caller token", await CompletesNormally(run));
            Check("cancelled player turn publishes no completion or later events", ended == 0 && finished == 0
                && presentedAfterTeardown == 0);
            Check("cancelled player turn leaves no active input", !session.PlayerTurnActive);
        }
        finally
        {
            session.Teardown();
            if (run != null) await CompletesNormally(run);
        }
    }

    private async Task CheckPendingPlayerActionTeardown()
    {
        var setup = LifecycleSetup();
        var caster = (PF2eCharacter)setup.Party[0].Unit;
        caster.Spellcasting = new PF2e.CharacterComponents.Spellcasting(caster, caster.Stats);
        caster.Spellcasting.Sources.Add(new SpellcastingSource { CastingType = SpellcastingType.Prepared });
        var preparation = new SpellCastAction
        {
            SpellId = "lifecycle-preparation", ActionName = "Lifecycle preparation", ActionCostCount = 1,
            Traits = new TraitCollection(), TargetMode = TargetMode.Allies, CanTargetSelf = true,
            Area = new AreaDefinition { RangeInFeet = 30 },
            Spell = new SpellDefinition { SpellLevel = 1 },
        };
        caster.Spellcasting.LeveledSpells.Add(preparation);
        caster.Actions.RefillActions();
        var session = new CombatSession();
        var release = new TaskCompletionSource();
        Task<ActionExecutionResult>? pending = null;
        int actionFinished = 0, presented = 0;
        session.Setup(setup);
        session.SetPresenter(evt => evt.Type == BattleEventType.SpellCast ? release.Task : Task.CompletedTask);
        session.EventPresented += _ => presented++;
        var executor = session.PlayerActions;
        executor.ActionFinished = () => { actionFinished++; return Task.CompletedTask; };
        try
        {
            pending = executor.ExecuteCast(caster, preparation.SpellId, -1, caster.GridPosition);
            Check("player cast suspends before spending", !pending.IsCompleted && caster.Actions.TotalActionsRemaining == 3);
            session.Teardown();
            Check("teardown cancels a pending player cast", await CancelsPromptly(() => pending));
            Check("cancelled action does not run its success cleanup", actionFinished == 0 && presented == 0);
            Check("cancelled precommit cast preserves actions and preparation", caster.Actions.TotalActionsRemaining == 3
                && caster.Spellcasting.LeveledSpells.Contains(preparation));

            var next = new CombatSession();
            try
            {
                next.Setup(LifecycleSetup());
                var nextTurns = next.Runtime!.World.Turns;
                var origin = caster.GridPosition;
                Check("retained executor rejects synchronous spending after teardown", await CancelsPromptly(
                    () => executor.ExecuteStep(caster, new PF2eVec(origin.x + 1, origin.y))));
                release.TrySetResult();
                Check("late player presentation leaves the cast cancelled", await CancelsPromptly(() => pending));
                Check("stale player work changes no old resources or new owner", caster.Actions.TotalActionsRemaining == 3
                    && caster.GridPosition == origin && caster.Spellcasting.LeveledSpells.Contains(preparation)
                    && ReferenceEquals(next.Runtime.World.Turns, nextTurns) && actionFinished == 0 && presented == 0);
            }
            finally { next.Teardown(); }
        }
        finally
        {
            release.TrySetResult();
            session.Teardown();
            if (pending != null) await CancelsPromptly(() => pending);
        }
    }

    /// <summary>A foe that changed sides (Bind Undead sets its team to the caster's) stays in the enemy
    /// list but no longer keeps the encounter open.</summary>
    private void CheckSideChangeDecidesEncounter()
    {
        var session = new CombatSession();
        try
        {
            session.Setup(LifecycleSetup());
            var foe = (PF2eCharacter)session.Team2[0];
            Check("a standing foe keeps the encounter open", session.EvaluateEncounter() == BattleResult.InProgress);
            foe.TeamId = 1;
            Check("a foe on the party's side no longer holds the fight", System.Linq.Enumerable.Contains(session.Team2, foe)
                && session.EvaluateEncounter() == BattleResult.Team1Wins);
            foe.TeamId = 2;
        }
        finally { session.Teardown(); }
    }

    private static CombatSetup LifecycleSetup(int? seed = null)
    {
        var friend = PrologueCast.BuildFriend();
        var opponent = PrologueCast.BuildPlayer();
        opponent.TeamId = 2;
        return new CombatSetup
        {
            GridWidth = 6, GridHeight = 4, FixedInitiative = true, RngSeed = seed,
            Party = new() { (friend, new PF2eVec(1, 1)) },
            Enemies = new() { (opponent, new PF2eVec(4, 1)) },
        };
    }

    private static async Task<bool> CompletesNormally(Task task)
    {
        try { await task.WaitAsync(TimeSpan.FromSeconds(2)); return true; }
        catch (TimeoutException) { return false; }
        catch (OperationCanceledException) { return false; }
    }

    private static async Task<bool> CancelsPromptly(Func<Task> start)
    {
        try { await start().WaitAsync(TimeSpan.FromSeconds(2)); return false; }
        catch (OperationCanceledException) { return true; }
        catch (TimeoutException) { return false; }
    }
}
