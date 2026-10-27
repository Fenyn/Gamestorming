using System.Collections.Concurrent;
using PF2e.AI;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using Ungilded.Combat;

namespace Ungilded.HostTests;

/// <summary>Runs posted continuations on the test thread, so two encounters interleave at every
/// await without running in parallel.</summary>
internal sealed class Pump : SynchronizationContext
{
    private readonly BlockingCollection<(SendOrPostCallback Callback, object? State)> _queue = new();
    public override void Post(SendOrPostCallback d, object? state) => _queue.Add((d, state));
    public override void Send(SendOrPostCallback d, object? state) => throw new NotSupportedException();

    public static T Run<T>(Func<Task<T>> body)
    {
        var previous = Current;
        var pump = new Pump();
        SetSynchronizationContext(pump);
        try
        {
            var task = body();
            task.ContinueWith(_ => pump._queue.CompleteAdding(), TaskScheduler.Default);
            foreach (var (callback, state) in pump._queue.GetConsumingEnumerable()) callback(state);
            return task.GetAwaiter().GetResult();
        }
        finally { SetSynchronizationContext(previous); }
    }
}

/// <summary>
/// One complete host encounter: an <see cref="EngineEncounterScope"/> with its own grid, registry and
/// two creatures, a <see cref="BattleRunner"/> and an <see cref="AITurnExecutor"/>. Every hook it
/// counts with is subscribed on its own runtime, so a count of foreign creatures is a crossing.
/// </summary>
internal sealed class HostEncounterArena : IDisposable
{
    public EngineEncounterScope Scope { get; }
    public BattleRunner Runner { get; }
    public PF2eCharacter A { get; }
    public PF2eCharacter B { get; }
    public List<string> Log { get; } = new();
    public int OwnDamageChecks { get; private set; }
    public int ForeignDamageChecks { get; private set; }
    public int OwnOutcomes { get; private set; }
    public int ForeignOutcomes { get; private set; }
    public int ForeignRegistryReads { get; private set; }
    public int TurnStarts { get; private set; }

    /// <summary>Runs after each presented event, inside the presenter.</summary>
    public Action<HostEncounterArena>? AfterPresent { get; set; }

    private const int MaxRounds = 30;
    private readonly AITurnExecutor _ai;
    private readonly List<string> _order;
    private readonly string _tag;

    public HostEncounterArena(EnemyDefinition creature, int seed, string tag, List<string> order)
    {
        _order = order;
        _tag = tag;
        var grid = BattleGrid.CreateFlat(10, 10);
        Scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = Scope.Runtime.Enter();
        Scope.Runtime.Random.Seed(seed);
        Runner = new BattleRunner(Scope.Runtime);
        Runner.SetPresenter(Present);
        _ai = new AITurnExecutor(Runner, grid);
        A = CreatureFactory.Create(creature, teamId: 1);
        A.Name = tag + " A";
        B = CreatureFactory.Create(creature, teamId: 2);
        B.Name = tag + " B";
        grid.PlaceCreature(A, new PF2e.Vector2Int(2, 5));
        grid.PlaceCreature(B, new PF2e.Vector2Int(7, 5));
        Scope.Runtime.Reactions.OnDamageReactionCheck += CountDamage;
        Scope.Runtime.Events.OnOutcome += CountOutcome;
    }

    public bool Owns(ICharacter? character) => character == null || character == A || character == B;

    private Task CountDamage(ICharacter source, ICharacter target, DamageResult damage, Action applyDamage)
    {
        if (Owns(source) && Owns(target)) OwnDamageChecks++;
        else ForeignDamageChecks++;
        return Task.CompletedTask;
    }

    private void CountOutcome(CombatOutcome outcome)
    {
        if (Owns(outcome.Source) && Owns(outcome.Target)) OwnOutcomes++;
        else ForeignOutcomes++;
    }

    private async Task Present(BattleEvent evt)
    {
        Log.Add($"{evt.Type}|{evt.Source?.Name}|{evt.Target?.Name}|{evt.Description}|{evt.IntValue}|{evt.Degree}");
        _order.Add(_tag);
        if (evt.Type == BattleEventType.TurnStarted) TurnStarts++;
        ForeignRegistryReads += Scope.Registry.All.Count(c => !Owns(c));
        AfterPresent?.Invoke(this);
        await Task.Yield();
    }

    /// <summary>The host version of Core's BattleSimulator loop, on this scope's turn manager.</summary>
    public async Task<BattleResult> Run()
    {
        using var entered = Scope.Runtime.Enter();
        var team1 = new List<ICharacter> { A };
        var team2 = new List<ICharacter> { B };
        var all = new List<ICharacter> { A, B };
        var turns = Scope.Turns;
        foreach (var c in all) Runner.Watch(c);
        try
        {
            await Runner.Emit(BattleEventType.EncounterStarted);
            turns.StartEncounter(all);
            while (turns.IsEncounterActive && turns.RoundNumber <= MaxRounds)
            {
                var current = turns.CurrentTurn?.Character;
                if (current == null) break;
                await Runner.Emit(BattleEventType.TurnStarted, source: current);
                if (!turns.EndTurnRequested) await _ai.ExecuteTurn(current);
                await Runner.Emit(BattleEventType.TurnEnded, source: current);
                var result = BattleSimulator.CheckVictory(team1, team2);
                if (result != BattleResult.InProgress) return await End(result);
                turns.FinishTurn();
                await Runner.FlushAsync();
                result = BattleSimulator.CheckVictory(team1, team2);
                if (result != BattleResult.InProgress) return await End(result);
                turns.AdvanceTurn();
                await Runner.FlushAsync();
            }
            return await End(BattleResult.Draw);
        }
        finally
        {
            foreach (var c in all) Runner.Unwatch(c);
        }
    }

    private async Task<BattleResult> End(BattleResult result)
    {
        var turns = Scope.Turns;
        if (turns.IsEncounterActive) turns.EndEncounter();
        await Runner.Emit(BattleEventType.EncounterEnded, description: result.ToString());
        return result;
    }

    /// <summary>The next draws of this runtime's dice. Equal tails mean equal draw counts.</summary>
    public int[] DiceTail() => Enumerable.Range(0, 4).Select(_ => Scope.Runtime.Random.Next(0, int.MaxValue)).ToArray();

    public void Dispose() => Scope.Dispose();
}
