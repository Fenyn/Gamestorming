using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Rules;
using PF2e.AI;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.TurnManagement;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    [Export] public PackedScene HostedCombatScene { get; set; } = null!;

    private async Task CheckHostedPlayerTurnMenu()
    {
        Check("hosted menu fixture has its combat scene", HostedCombatScene != null);
        if (HostedCombatScene == null) return;
        var setup = LifecycleSetup();
        var secondHero = PrologueCast.BuildPlayer();
        setup.Party.Add((secondHero, new PF2eVec(1, 2)));
        var scene = HostedCombatScene.Instantiate<CombatScene>();
        scene.EncounterIntroEnabled = false;
        AddChild(scene);
        try
        {
            scene.StartEncounter(setup);
            var session = scene.Session!;
            // Keep actual scene wiring, but omit presentation delays from this turn-boundary check.
            session.SetPresenter(_ => Task.CompletedTask);
            var firstStarted = new TaskCompletionSource();
            void NoteFirst(ICharacter _) => firstStarted.TrySetResult();
            session.PlayerTurnStarted += NoteFirst;
            if (session.PlayerTurnActive) firstStarted.TrySetResult();
            bool firstReady = await CompletesNormally(firstStarted.Task);
            session.PlayerTurnStarted -= NoteFirst;
            Check("non-tutorial hosted fixture reaches its first player turn", firstReady
                && session.Tutorial == null && ReferenceEquals(session.CurrentActor, setup.Party[0].Unit));
            if (!firstReady) return;

            var secondStarted = new TaskCompletionSource();
            bool correctActor = false, moveEnabledAtStart = false;
            // Registered after WireSession: inspect its immediate result, before a later frame,
            // tutorial hint, or another controller refresh can repair stale disabled buttons.
            void NoteSecond(ICharacter actor)
            {
                correctActor = ReferenceEquals(actor, secondHero);
                moveEnabledAtStart = session.PlayerTurnActive && scene.CommandBar.IsCommandEnabled("Move");
                secondStarted.TrySetResult();
            }
            session.PlayerTurnStarted += NoteSecond;
            session.RequestEndPlayerTurn();
            bool secondReady = await CompletesNormally(secondStarted.Task);
            session.PlayerTurnStarted -= NoteSecond;
            Check("hosted scene hands control to the next ally", secondReady && correctActor);
            Check("Move is enabled immediately when the next player turn starts", secondReady && moveEnabledAtStart);
        }
        finally
        {
            scene.EndHostedEncounter();
            scene.QueueFree();
        }
    }

    private async Task CheckFaultedSessionTeardown()
    {
        var setup = LifecycleSetup();
        var summoner = (PF2eCharacter)setup.Party[0].Unit;
        summoner.Features.GrantFeature(new WayfarerFeature("Summoner", "Lifecycle summoner"));
        var session = new CombatSession();
        var started = new TaskCompletionSource();
        Task? run = null;
        session.Setup(setup);
        var owner = session.Runtime!;
        var turns = owner.World.Turns;
        var registry = owner.World.Registry;
        var link = EidolonLink.For(summoner);
        var failure = new InvalidOperationException("Lifecycle encounter-end failure");
        void FailEnd() => throw failure;
        session.SetPresenter(_ => Task.CompletedTask);
        session.PlayerTurnStarted += _ => started.TrySetResult();
        try
        {
            Check("faulted teardown fixture has an encounter-owned eidolon", link != null);
            if (link == null) return;
            run = session.RunAsync();
            Check("faulted teardown fixture reaches an active player turn", await CompletesNormally(started.Task)
                && turns.IsEncounterActive);
            turns.OnEncounterEnd += FailEnd;
            bool reported = false;
            try { session.Teardown(); }
            catch (InvalidOperationException error) when (ReferenceEquals(error, failure)) { reported = true; }
            Check("session teardown reports the encounter-end callback fault", reported);
            Check("faulted teardown still removes the eidolon binding and grid occupant", EidolonLink.For(summoner) == null
                && session.Grid.GetGroundOccupant(link.Eidolon.GridPosition) != link.Eidolon);
            Check("faulted teardown still clears owned world and reactions", owner.Cancellation.IsCancellationRequested
                && owner.World.Registry == null && owner.World.Turns == null && registry.All.Count == 0
                && !owner.Reactions.HasDamageReactionSubscriber);
            Check("faulted teardown releases the parked loop", await CompletesNormally(run));
            using var next = CreateScope();
            Check("a new scope can start after faulted session teardown", ReferenceEquals(next.Runtime.World.Registry, next.Registry)
                && !next.Cancellation.IsCancellationRequested);
        }
        finally
        {
            turns.OnEncounterEnd -= FailEnd;
            session.Teardown();
            if (run != null) await CompletesNormally(run);
        }
    }

    private async Task CheckSessionWorldTeardownUnderAnotherRuntime()
    {
        var setup = LifecycleSetup();
        var character = setup.Party[0].Unit;
        var session = new CombatSession();
        var started = new TaskCompletionSource();
        Task? run = null;
        session.Setup(setup);
        var owner = session.Runtime!;
        var ownerTurns = owner.World.Turns;
        var ownerRegistry = owner.World.Registry;
        session.SetPresenter(_ => Task.CompletedTask);
        session.PlayerTurnStarted += _ => started.TrySetResult();
        using var other = new EncounterRuntime();
        var otherRegistry = new CombatantRegistry();
        var otherTurns = new TurnManager(other, otherRegistry);
        var otherKnowledge = new LifecycleKnowledge();
        var otherQueries = new LifecycleQueries();
        Func<ICharacter, AIProfile, AIProfile> otherProfile = (_, profile) => profile;
        var sentinel = MakeTarget();
        otherRegistry.Register(sentinel);
        other.World.Registry = otherRegistry;
        other.World.Turns = otherTurns;
        other.World.Knowledge = otherKnowledge;
        other.Planning.CombatQueries = otherQueries;
        other.Planning.ProfileOverride = otherProfile;
        int modifierCallbacks = 0, endCallbacks = 0;
        bool callbacksOwned = true;
        // A character in no registry acts in the entered runtime, so it shows which runtime a callback
        // runs in. Teardown runs under the cancelled owner's cleanup scope, where RuntimeOf throws by
        // contract and CleanupRuntimeOf names the entered runtime.
        var stranger = MakeTarget();
        void ObserveOwnership()
        {
            callbacksOwned &= EncounterRuntime.IsCleanupContext
                && ReferenceEquals(CharacterEncounter.CleanupRuntimeOf(stranger), owner)
                && owner.Cancellation.IsCancellationRequested;
        }
        void ModifierRemoved(StatType _) { modifierCallbacks++; ObserveOwnership(); }
        void EncounterEnded() { endCallbacks++; ObserveOwnership(); }
        try
        {
            run = session.RunAsync();
            Check("foreign teardown fixture parks the session on a player turn", await CompletesNormally(started.Task)
                && session.PlayerTurnActive && !run.IsCompleted);
            character.Modifiers.AddModifier(new ConditionModifier
            {
                Source = "Lifecycle cleanup fixture", SourceInstanceId = FeatEncounter.State(character).BuffId,
                TargetStat = StatType.AC, Type = ModifierType.Circumstance, Value = 1,
            });
            character.Modifiers.OnModifiersChanged += ModifierRemoved;
            ownerTurns.OnEncounterEnd += EncounterEnded;
            using var binding = other.Enter();
            owner.Cancel();
            session.Teardown();
            Check("cancelled character binding cleanup runs under its original owner", modifierCallbacks > 0
                && endCallbacks == 1 && callbacksOwned);
            Check("session teardown restores the foreign runtime", ReferenceEquals(CharacterEncounter.RuntimeOf(stranger), other)
                && !other.Cancellation.IsCancellationRequested);
            Check("session teardown preserves foreign world contents", ReferenceEquals(other.World.Registry, otherRegistry)
                && otherRegistry.All.Count == 1 && ReferenceEquals(otherRegistry.All[0], sentinel)
                && ReferenceEquals(other.World.Turns, otherTurns)
                && ReferenceEquals(other.World.Knowledge, otherKnowledge));
            Check("session teardown preserves foreign planning services", ReferenceEquals(other.Planning.CombatQueries, otherQueries)
                && ReferenceEquals(other.Planning.ProfileOverride, otherProfile));
            Check("session teardown empties only its own registry", ownerRegistry.All.Count == 0
                && owner.World.Registry == null && owner.World.Turns == null && owner.Planning.CombatQueries == null);
            Check("foreign teardown releases the cancelled session loop", await CompletesNormally(run)
                && !session.PlayerTurnActive);
        }
        finally
        {
            character.Modifiers.OnModifiersChanged -= ModifierRemoved;
            ownerTurns.OnEncounterEnd -= EncounterEnded;
            session.Teardown();
            if (run != null) await CompletesNormally(run);
        }
    }

    private void CheckWorldTeardownUnderAnotherRuntime()
    {
        var scopeKnowledge = new LifecycleKnowledge();
        Func<ICharacter, AIProfile, AIProfile> scopeProfile = (_, profile) => profile;
        var scope = new EngineEncounterScope(BattleGrid.CreateFlat(4, 4), _ => false,
            _ => Task.FromResult(false), (_, _) => null, aiProfile: scopeProfile, knowledge: scopeKnowledge);
        using var other = new EncounterRuntime();
        var registry = new CombatantRegistry();
        var turns = new TurnManager(other, registry);
        var knowledge = new LifecycleKnowledge();
        var queries = new LifecycleQueries();
        var profile = new AIProfile();
        Func<ICharacter, AIProfile, AIProfile> profileOverride = (_, _) => profile;
        var character = MakeTarget();
        registry.Register(character);
        other.World.Registry = registry;
        other.World.Turns = turns;
        other.World.Knowledge = knowledge;
        other.Planning.CombatQueries = queries;
        other.Planning.ProfileOverride = profileOverride;
        try
        {
            using var binding = other.Enter();
            scope.Dispose();
            Check("foreign teardown releases the old world slots", scope.Runtime.World.Registry == null
                && scope.Runtime.World.Turns == null && scope.Runtime.World.Knowledge == null);
            Check("foreign teardown releases the old planning slots", scope.Runtime.Planning.ProfileOverride == null
                && scope.Runtime.Planning.CombatQueries == null);
            Check("foreign teardown preserves the active registry and contents", ReferenceEquals(other.World.Registry, registry)
                && registry.All.Count == 1 && ReferenceEquals(registry.All[0], character));
            Check("foreign teardown preserves the active turn manager", ReferenceEquals(other.World.Turns, turns)
                && ReferenceEquals(turns.Registry, registry));
            Check("foreign teardown preserves callable knowledge", ReferenceEquals(other.World.Knowledge, knowledge)
                && other.World.Knowledge.IsFieldRevealed("fixture", CreatureKnowledgeField.AC));
            Check("foreign teardown preserves callable profile policy", ReferenceEquals(other.Planning.ProfileOverride, profileOverride)
                && ReferenceEquals(other.Planning.ProfileOverride(character, new AIProfile()), profile));
            Check("foreign teardown preserves callable AI queries", ReferenceEquals(other.Planning.CombatQueries, queries)
                && other.Planning.CombatQueries.WouldFlankFrom(default, 1, character, character));
        }
        finally { scope.Dispose(); }
    }

    private sealed class LifecycleKnowledge : ICreatureKnowledgeProvider
    {
        public bool IsFieldRevealed(string creatureId, CreatureKnowledgeField field) => true;
        public bool IsEncountered(string creatureId) => true;
        public bool IsComplete(string creatureId) => true;
    }

    private sealed class LifecycleQueries : ICombatQueries
    {
        public bool WouldFlankFrom(PF2eVec position, int width, ICharacter target, ICharacter actor) => true;
        public float ScoreReactiveStrikeDanger(PF2eVec position, int width, List<ReactiveStrikeThreat> threats, float fear) => fear;
    }
}
