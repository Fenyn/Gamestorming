using System;
using System.Threading.Tasks;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Rules;
using Ungilded.Tutorial;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>The host reaches engine services through the scope and the runtime it was given.</summary>
public partial class EncounterLifecycleSpike
{
    private void CheckHostScopeServices()
    {
        CheckTutorialDiceUseSessionRuntime();
        CheckStaleExecutorQuery();
        CheckExecutorRuntimeMatch();
        CheckEnteredRuntimeDoesNotBlockScope();
        CheckExplicitPickUpRuntime();
        CheckPickUpUsesActorEncounter();
        CheckRosterFeatUsesActorEncounter();
        CheckStandStillUsesManagerRuntime();
    }

    private void CheckTutorialDiceUseSessionRuntime()
    {
        var hooks = new TutorialHooks();
        var session = new CombatSession();
        try
        {
            session.Setup(LifecycleSetup(), tutorial: hooks);
            var owner = session.Runtime;
            using var other = new EncounterRuntime(31);
            int leftovers = hooks.LeftoverDiceCount;
            using (other.Enter())
            {
                hooks.ClearForcedDice();
                hooks.ForceNextD20(17);
                hooks.ForceNextDice(4);
            }
            Check("tutorial forced dice skip the runtime the caller entered", !other.Random.HasD20Overrides && !other.Random.HasDieOverrides);
            Check("tutorial forced dice reach the session's runtime", owner != null && owner.Random.RollD20() == 17
                && owner.Random.RollDie(6) == 4);
            hooks.ForceNextD20(9);
            using (other.Enter()) hooks.DiscardForcedDice("lifecycle check");
            Check("discarding forced dice reads and empties the session's queue", hooks.LeftoverDiceCount == leftovers + 1
                && owner != null && !owner.Random.HasD20Overrides);
        }
        finally { session.Teardown(); }

        bool refused = false;
        try { hooks.ForceNextD20(5); }
        catch (InvalidOperationException) { refused = true; }
        hooks.ClearForcedDice();
        Check("hooks released by teardown refuse forced dice and clear nothing", refused);
    }

    private void CheckStaleExecutorQuery()
    {
        var firstGrid = BattleGrid.CreateFlat(6, 4);
        var first = new EngineEncounterScope(firstGrid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        var actor = PrologueCast.BuildFriend();
        PlayerActionExecutor stale;
        try
        {
            firstGrid.PlaceCreature(actor, new PF2eVec(1, 1));
            first.Registry.Register(actor);
            stale = new PlayerActionExecutor(new BattleRunner(first.Runtime), firstGrid, _ => null);
        }
        finally { first.Dispose(); }

        using var next = CreateScope();
        var intruder = PrologueCast.BuildPlayer();
        intruder.TeamId = 2;
        intruder.GridPosition = new PF2eVec(2, 1);
        next.Registry.Register(actor);
        next.Registry.Register(intruder);
        bool threw = false;
        System.Collections.Generic.List<ICharacter>? targets = null;
        try { targets = stale.GetStrikeTargets(actor); }
        catch (Exception) { threw = true; }
        Check("a stale executor's query does not throw", !threw);
        Check("a stale executor's query does not read a newer scope's registry", targets != null && !targets.Contains(intruder));
    }

    private void CheckExecutorRuntimeMatch()
    {
        using var scope = CreateScope();
        using var other = new EncounterRuntime(37);
        bool rejected = false;
        try { _ = new PlayerActionExecutor(other, new BattleRunner(scope.Runtime), BattleGrid.CreateFlat(4, 4), _ => null); }
        catch (ArgumentException) { rejected = true; }
        var executor = new PlayerActionExecutor(scope.Runtime, new BattleRunner(scope.Runtime), BattleGrid.CreateFlat(4, 4), _ => null);
        Check("an executor refuses a runner of another runtime", rejected);
        Check("an executor exposes the runtime it was given", ReferenceEquals(executor.Runtime, scope.Runtime));
    }

    private void CheckEnteredRuntimeDoesNotBlockScope()
    {
        using var external = new EncounterRuntime(41);
        using (external.Enter())
        {
            var manager = new ReactionManager(external, new CombatantRegistry());
            manager.Subscribe();
            bool accepted = false;
            try
            {
                using var scope = CreateScope();
                accepted = ReferenceEquals(scope.Runtime.Reactions.Manager, scope.Reactions)
                    && ReferenceEquals(external.Reactions.Manager, manager);
            }
            catch (InvalidOperationException) { }
            finally { manager.Unsubscribe(); }
            Check("a runtime the caller entered does not block a scope or share its manager", accepted);
        }
    }

    private void CheckExplicitPickUpRuntime()
    {
        using var scope = CreateScope();
        using var other = new EncounterRuntime(43);
        var actor = ArmedTarget(1);
        actor.Actions.RefillActions();
        var weapon = actor.Equipment!.MainHandWeapon!;
        scope.Runtime.DropWeapon(actor, weapon);
        var pickUp = new PickUpAction { Runtime = scope.Runtime };
        bool explicitSees, ambientSees;
        using (other.Enter())
        {
            explicitSees = pickUp.CanPerform(actor);
            ambientSees = PickUpAction.HasDroppedItems(actor);
        }
        Check("Pick Up with a runtime reads that runtime's dropped items", explicitSees && !ambientSees);
        Check("the dropped item is recovered from the explicit runtime", scope.Runtime.RecoverDroppedItems(actor) == 1
            && ReferenceEquals(actor.Equipment.MainHandWeapon, weapon) && !scope.Runtime.DroppedItems.HasDroppedItems(actor));
    }

    private void CheckPickUpUsesActorEncounter()
    {
        using var scope = CreateScope();
        using var foreign = new EncounterRuntime(47);
        var actor = ArmedTarget(1);
        actor.Actions.RefillActions();
        scope.Registry.Register(actor);
        var weapon = actor.Equipment!.MainHandWeapon!;
        scope.Runtime.DropWeapon(actor, weapon);
        int ownLines = 0, foreignLines = 0;
        void Own(CombatLogEntry _) => ownLines++;
        void Foreign(CombatLogEntry _) => foreignLines++;
        scope.Runtime.Events.LogEntry += Own;
        foreign.Events.LogEntry += Foreign;
        bool threw = false;
        try
        {
            using (foreign.Enter())
            {
                try { new PickUpAction().Execute(actor); }
                catch (Exception) { threw = true; }
            }
        }
        finally { scope.Runtime.Events.LogEntry -= Own; foreign.Events.LogEntry -= Foreign; }
        Check("Pick Up without a runtime recovers from its actor's encounter, not the entered one", !threw
            && ReferenceEquals(actor.Equipment.MainHandWeapon, weapon) && !scope.Runtime.DroppedItems.HasDroppedItems(actor));
        Check("Pick Up logs on its actor's encounter", ownLines == 1 && foreignLines == 0);
    }

    private void CheckRosterFeatUsesActorEncounter()
    {
        using var scope = CreateScope();
        using var foreign = new EncounterRuntime(53);
        var member = ArmedTarget(1);
        var stranger = ArmedTarget(1);
        scope.Registry.Register(member);
        var parry = new RosterFeatAction("spell-parry");
        bool memberThrew = false, strangerRejected = false, cancelledStops = false;
        using (foreign.Enter())
        {
            try { parry.Execute(member); }
            catch (Exception) { memberThrew = true; }
            try { parry.Execute(stranger); }
            catch (InvalidOperationException) { strangerRejected = true; }
        }
        Check("a roster feat action tracks on its actor's encounter, not the entered runtime",
            !memberThrew && ReferenceEquals(parry.RuntimeFor(member), scope.Runtime));
        Check("a roster feat action outside every encounter throws instead of using the entered runtime", strangerRejected);
        // Core's contract: gameplay under a cancelled entered runtime stops instead of borrowing the
        // actor's encounter (BaseAction.RuntimeFor throws before it looks the actor up).
        foreign.Cancel();
        using (foreign.EnterForCleanup())
        {
            try { parry.Execute(member); }
            catch (OperationCanceledException) { cancelledStops = true; }
        }
        Check("a roster feat action under a cancelled entered runtime is cancelled", cancelledStops);
    }

    private void CheckStandStillUsesManagerRuntime()
    {
        using var scope = CreateScope();
        using var foreign = new EncounterRuntime(59);
        var reactor = ArmedTarget(1);
        var mover = ArmedTarget(2);
        var features = new PF2e.RuleEvents.FeatureHolder();
        reactor.Features = features;
        features.Initialize(reactor);
        var standStill = new StandStillFeat();
        features.GrantFeature(standStill);
        reactor.GridPosition = new PF2eVec(1, 1);
        mover.GridPosition = new PF2eVec(2, 1);
        reactor.Actions.RefillActions();
        scope.Registry.Register(reactor);
        scope.Registry.Register(mover);
        int own = 0, other = 0;
        scope.Runtime.Reactions.ReactionStrike = (_, _, _, _, _, _, _) => own++;
        foreign.Reactions.ReactionStrike = (_, _, _, _, _, _, _) => other++;

        var args = new BeforeMoveEventArgs(mover, mover.GridPosition, new PF2eVec(3, 1));
        var offered = scope.Runtime.Reactions.CheckMovementReactions(args);
        Check("the reaction manager hands Stand Still its runtime", offered.IsCompletedSuccessfully
            && ReferenceEquals(standStill.Runtime, scope.Runtime) && own == 1);

        reactor.Actions.RefillActions();
        using (foreign.Enter()) standStill.Execute(reactor, mover, args);
        Check("Stand Still strikes through the handed runtime, not the entered one", own == 2 && other == 0);
    }
}
