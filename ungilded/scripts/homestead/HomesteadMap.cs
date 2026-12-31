using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Gathering;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>What the player can use on one map of the homestead, in the map's own metres. It is there only while that map is.</summary>
public partial class HomesteadMap : Node3D
{
    /// <summary>The screen the things stand on, such as f1_farm.</summary>
    [Export] public string Screen { get; set; } = "";

    /// <summary>Spots the key works at, such as a well.</summary>
    [Export] public FarmPlace[] Places { get; set; } = Array.Empty<FarmPlace>();

    /// <summary>The spots that give materials, or null on a map without them.</summary>
    [Export] public GatherSpots? Spots { get; set; }

    /// <summary>The wild things of the farm, or null on another map.</summary>
    [Export] public FarmWild? Wild { get; set; }

    public IReadOnlyList<GatherSpot> Gathering => Spots?.All ?? Wild?.All ?? Array.Empty<GatherSpot>();

    /// <summary>Stand on the map when it is the one the party is on, and be gone when it is not. True when it is.</summary>
    public bool Follow(FieldSegment field)
    {
        bool here = field.Floor.ActiveScreen == Screen && field.Floor.Screens.ContainsKey(Screen);
        if (here)
        {
            GlobalPosition = field.Floor.Screens[Screen].GlobalPosition;
            foreach (var tree in Gathering.SelectMany(spot => spot.Trees)) field.Stage.FadeWithOthers(tree);
        }
        Visible = here;
        // A node that does not process takes its bodies out of the way too.
        ProcessMode = here ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        return here;
    }
}
