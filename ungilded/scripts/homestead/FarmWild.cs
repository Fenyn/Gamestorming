using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Gathering;

namespace Ungilded.Homestead;

/// <summary>Stands the wild things of the farm on their squares, in the map's own metres: trees, rocks, branches, weeds. The farm keeps
/// which are gone.</summary>
public partial class FarmWild : Node3D
{
    [Export] public PackedScene SpotScene { get; set; } = null!;

    public event Action<GatherSpot, string, int>? Taken;

    private readonly List<GatherSpot> _all = new();
    private Farm _farm = null!;

    /// <summary>What stands now.</summary>
    public IReadOnlyList<GatherSpot> All => _all;

    public void Draw(Farm farm)
    {
        _farm = farm;
        farm.Grew += Put;
        foreach (var (x, y, kind) in farm.Wild) Put(x, y, kind);
    }

    public override void _ExitTree()
    {
        if (_farm != null) _farm.Grew -= Put;
    }

    private void Put(int x, int y, string kind)
    {
        var spot = SpotScene.Instantiate<GatherSpot>();
        (spot.Kind, spot.Position) = (kind, new Vector3(x + 0.5f, 0f, y + 0.5f));
        spot.Taken += (_, item, count) =>
        {
            // The thing itself stays in the scene unseen until the map closes, because the stage may still count its tree.
            _all.Remove(spot);
            _farm.Clear(x, y);
            Taken?.Invoke(spot, item, count);
        };
        AddChild(spot);
        _all.Add(spot);
    }
}
