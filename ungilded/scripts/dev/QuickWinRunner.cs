using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Ungilded.Story;

namespace Ungilded.Dev;

/// <summary>Spike runner around a real <see cref="IEncounterRunner"/>: the real Prepare builds the
/// board and the real Release tears it down, but Run plays no turn. It awaits
/// <see cref="DuringRun"/> on the prepared board and reports a win, or a defeat for a roamer fight
/// while <see cref="FieldDefeats"/> lasts.</summary>
public sealed class QuickWinRunner : IEncounterRunner
{
    private readonly IEncounterRunner _inner;

    public QuickWinRunner(IEncounterRunner inner) => _inner = inner;

    public bool Scripted => _inner.Scripted;

    /// <summary>Every call in order, as "prepare 1", "run 1", "release 1".</summary>
    public List<string> Calls { get; } = new();

    /// <summary>Runs on the prepared board in place of the fight.</summary>
    public Func<int, Task>? DuringRun { get; set; }

    public Task Prepare(int index)
    {
        Calls.Add($"prepare {index}");
        return _inner.Prepare(index);
    }

    public async Task<EncounterOutcome> Run(int index)
    {
        Calls.Add($"run {index}");
        if (DuringRun != null) await DuringRun(index);
        return EncounterOutcome.Victory;
    }

    public void Release(int index)
    {
        Calls.Add($"release {index}");
        _inner.Release(index);
    }

    public void Skip(int index) => _inner.Skip(index);

    /// <summary>Runs on the prepared roamer board in place of the fight.</summary>
    public Func<Ungilded.Content.FieldEncounter, Task>? DuringFieldRun { get; set; }

    public Task PrepareField(Ungilded.Content.FieldEncounter encounter)
    {
        Calls.Add($"prepare field {encounter.Id}");
        return _inner.PrepareField(encounter);
    }

    /// <summary>How many of the next roamer fights report a defeat before the runner wins again.</summary>
    public int FieldDefeats { get; set; }

    public async Task<EncounterOutcome> RunField(Ungilded.Content.FieldEncounter encounter)
    {
        Calls.Add($"run field {encounter.Id}");
        if (DuringFieldRun != null) await DuringFieldRun(encounter);
        if (FieldDefeats <= 0) return EncounterOutcome.Victory;
        FieldDefeats--;
        return EncounterOutcome.Defeat;
    }

    public void ReleaseField(Ungilded.Content.FieldEncounter encounter)
    {
        Calls.Add($"release field {encounter.Id}");
        _inner.ReleaseField(encounter);
    }

    public void Grant(Ungilded.Content.ChestLoot loot)
    {
        Calls.Add($"grant {loot.Chest}");
        _inner.Grant(loot);
    }
}
