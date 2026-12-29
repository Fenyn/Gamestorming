using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Gathering;

/// <summary>The spots of one map, which are its children, and their memory. A map whose spots are remembered elsewhere does without this.</summary>
public partial class GatherSpots : Node3D
{
    /// <summary>The map's name in the save.</summary>
    [Export] public string Map { get; set; } = "";

    public event Action<GatherSpot, string, int>? Taken;

    private GatherLedger? _ledger;
    private int _day;

    public IReadOnlyList<GatherSpot> All { get; private set; } = Array.Empty<GatherSpot>();

    public override void _Ready()
    {
        All = GetChildren().OfType<GatherSpot>().ToArray();
        foreach (var twice in All.GroupBy(spot => spot.SpotId).Where(group => group.Count() > 1)) GD.PushError($"[GatherSpots] {Map}: two spots are called {twice.Key}.");
        foreach (var spot in All) spot.Taken += OnTaken;
    }

    /// <summary>Stand the spots as they are on a day.</summary>
    public void Show(GatherLedger ledger, int day)
    {
        (_ledger, _day) = (ledger, day);
        var up = ledger.Up(Map, All.Select(spot => (spot.SpotId, spot.Data)), day);
        foreach (var spot in All)
            if (spot.IsUp != up.Contains(spot.SpotId)) spot.SetUp(!spot.IsUp);
    }

    /// <summary>Lock or unlock spots by id.</summary>
    public void Lock(bool locked, params string[] ids)
    {
        foreach (var spot in All.Where(spot => ids.Contains(spot.SpotId))) spot.Locked = locked;
    }

    private void OnTaken(GatherSpot spot, string item, int count)
    {
        _ledger?.Take(Map, spot.SpotId, spot.Data, _day);
        Taken?.Invoke(spot, item, count);
    }
}
