using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Homestead;

/// <summary>The ground of one project: what it clears away, and the scene of each step.</summary>
[GlobalClass]
public partial class BuildingSite : Resource
{
    [Export] public string Project { get; set; } = "";

    /// <summary>The map it stands on, such as f1_farm.</summary>
    [Export] public string Screen { get; set; } = "";

    /// <summary>Groups of the map's own things that go when the work starts, by the name of their node.</summary>
    [Export] public string[] Clears { get; set; } = Array.Empty<string>();

    /// <summary>Groups that go once step 1 is done, such as the tent when there is a house to sleep in.</summary>
    [Export] public string[] ClearsWhenDone { get; set; } = Array.Empty<string>();

    /// <summary>Loose plants in here go too, in metres of the map.</summary>
    [Export] public Rect2 Ground { get; set; }

    /// <summary>What stands there while step 1, step 2 and so on is being built.</summary>
    [Export] public PackedScene[] Works { get; set; } = Array.Empty<PackedScene>();

    /// <summary>What stands there once step 1, step 2 and so on is done.</summary>
    [Export] public PackedScene[] Stages { get; set; } = Array.Empty<PackedScene>();

    public bool Holds(Vector3 at) => Ground.HasPoint(new Vector2(at.X, at.Z));

    /// <summary>The scenes that stand now.</summary>
    public IEnumerable<PackedScene> SceneOf(BuildingState state)
    {
        if (state.Stage > 0) yield return Stages[Math.Min(state.Stage, Stages.Length) - 1];
        if (state.Underway && Works.ElementAtOrDefault(state.Stage) is { } works) yield return works;
    }
}
