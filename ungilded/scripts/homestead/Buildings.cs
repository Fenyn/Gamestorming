using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Homestead;

/// <summary>How far one project is.</summary>
public sealed class BuildingState
{
    /// <summary>Steps that stand. 0 is the ruin or the empty ground.</summary>
    public int Stage { get; set; }

    /// <summary>The next step is paid and stands in the morning.</summary>
    public bool Underway { get; set; }

    /// <summary>Items ready to take.</summary>
    public int Waiting { get; set; }

    /// <summary>Days since the last lot.</summary>
    public int Days { get; set; }
}

/// <summary>The buildings of the farm: what stands, what is being built, and what waits to be taken.</summary>
public sealed class Buildings
{
    private readonly Dictionary<string, BuildingState> _states = new();

    public Buildings(BuildingData data)
    {
        Data = data;
        foreach (var project in data.Projects) _states[project.Id] = new();
    }

    public BuildingData Data { get; }
    public IReadOnlyDictionary<string, BuildingState> States => _states;
    public BuildingState this[string project] => _states[project];

    /// <summary>Beds under a roof.</summary>
    public int Beds => Standing.Select(s => s.Stage.Beds).DefaultIfEmpty().Max();

    /// <summary>Bulk that the buildings add to the storage.</summary>
    public int Storage => Standing.Sum(s => s.Stage.Storage);

    /// <summary>The step that comes next, or null when all that can be had stand.</summary>
    public StageData? Next(ProjectData project) => project.Stages.ElementAtOrDefault(this[project.Id].Stage) is { Held: false } next ? next : null;

    /// <summary>What a project gives now, or null.</summary>
    public YieldData? YieldOf(string project) => Data.Project(project).Stages.Take(this[project].Stage).LastOrDefault(s => s.Yield != null)?.Yield;

    /// <summary>Every step that stands.</summary>
    private IEnumerable<(ProjectData Project, StageData Stage)> Standing => Data.Projects.SelectMany(p => p.Stages.Take(this[p.Id].Stage).Select(s => (p, s)));

    /// <summary>Let a day end: what stands gives its items, and what was being built stands.</summary>
    /// <returns>The projects that got a step.</returns>
    public IReadOnlyList<ProjectData> EndDay()
    {
        foreach (var project in Data.Projects)
        {
            var state = this[project.Id];
            if (YieldOf(project.Id) is not { } gives || ++state.Days < gives.Days) continue;
            (state.Days, state.Waiting) = (0, Math.Min(gives.Most, state.Waiting + gives.Count));
        }
        var done = Data.Projects.Where(p => this[p.Id].Underway).ToList();
        foreach (var project in done)
        {
            var state = this[project.Id];
            (state.Stage, state.Underway) = (state.Stage + 1, false);
        }
        return done;
    }

    /// <summary>Take what waits. Null when nothing does.</summary>
    public (string Item, int Count)? Take(string project)
    {
        var state = this[project];
        if (state.Waiting == 0 || YieldOf(project) is not { } gives) return null;
        int count = state.Waiting;
        state.Waiting = 0;
        return (gives.Item, count);
    }

    public void Restore(IReadOnlyDictionary<string, BuildingState> saved)
    {
        foreach (var project in Data.Projects)
            if (saved.TryGetValue(project.Id, out var state))
            {
                state.Stage = Math.Clamp(state.Stage, 0, project.Stages.Count);
                state.Underway &= state.Stage < project.Stages.Count;
                _states[project.Id] = state;
            }
    }
}
