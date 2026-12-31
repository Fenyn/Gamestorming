using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>The ends of the roads of a <see cref="FieldSegment"/> under the open sky: the stones and arrow at each, and the
/// walk down one into the next map.</summary>
public partial class FieldDressing
{
    /// <summary>What stands at the end of a road that leads to another map.</summary>
    [Export] public PackedScene? RoadMouthScene { get; set; }

    private readonly List<RoadMouth> _mouths = new();

    internal IReadOnlyList<RoadMouth> Mouths => _mouths;

    internal void PlaceRoadEnds()
    {
        if (RoadMouthScene == null || Stage.Neighbours == null) return;
        foreach (var link in _floor.Plan.Links.Where(l => l.Kind == SegmentLinkKind.Climb))
        {
            if (RoadStep(link.FromScreen, link.FromExit) is not { } step) continue;
            var mouth = RoadMouthScene.Instantiate<RoadMouth>();
            var at = _floor.ExitCentre(link.FromScreen, link.FromExit);
            mouth.Transform = new Transform3D(Basis.LookingAt(new Vector3(step.x, 0f, step.y), Vector3.Up), at);
            RoomLayer.AddChild(mouth);
            mouth.Settle(Stage.GroundAt);
            mouth.Leader = _party.Leader;
            _mouths.Add(mouth);
        }
    }

    internal void FreeRoadEnds()
    {
        foreach (var mouth in _mouths) mouth.QueueFree();
        _mouths.Clear();
    }

    /// <summary>The step off the map at an exit on its edge, or null.</summary>
    internal PF2eVec? RoadStep(string screen, string exitId)
    {
        var def = _floor.Plan.Screens[screen];
        return SegmentLayout.EdgeStep(def, def.Exits.First(e => e.Id == exitId).Tile);
    }
}
