using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>The ends of the roads of a <see cref="FieldSegment"/> under the open sky: the stones and arrow at each, and the
/// walk down one into the next map.</summary>
public partial class FieldSegment
{
    /// <summary>What stands at the end of a road that leads to another map.</summary>
    [Export] public PackedScene? RoadMouthScene { get; set; }

    /// <summary>Seconds each way of the fade while the party walks from one map into the next.</summary>
    [Export] public float RoadFadeSeconds { get; set; } = 0.45f;

    private readonly List<RoadMouth> _mouths = new();

    private void PlaceRoadEnds()
    {
        if (RoadMouthScene == null || Stage.Neighbours == null) return;
        foreach (var link in Plan.Links.Where(l => l.Kind == SegmentLinkKind.Climb))
        {
            if (RoadStep(link.FromScreen, link.FromExit) is not { } step) continue;
            var mouth = RoadMouthScene.Instantiate<RoadMouth>();
            var at = ExitCentre(link.FromScreen, link.FromExit);
            mouth.Transform = new Transform3D(Basis.LookingAt(new Vector3(step.x, 0f, step.y), Vector3.Up), at);
            RoomLayer.AddChild(mouth);
            mouth.Settle(Stage.GroundAt);
            mouth.Leader = _leader;
            _mouths.Add(mouth);
        }
    }

    private void FreeRoadEnds()
    {
        foreach (var mouth in _mouths) mouth.QueueFree();
        _mouths.Clear();
    }

    /// <summary>The step off the map at an exit on its edge, or null.</summary>
    private PF2eVec? RoadStep(string screen, string exitId)
    {
        var def = Plan.Screens[screen];
        return SegmentLayout.EdgeStep(def, def.Exits.First(e => e.Id == exitId).Tile);
    }

    /// <summary>Walk on down the road while the picture fades, and in on the next map while it comes back.</summary>
    private async Task WalkRoad(SegmentLink link)
    {
        March(RoadStep(link.FromScreen, link.FromExit), 1);
        try
        {
            await _transition.ClimbAsync(link.ToScreen, link.ToExit, RoadFadeSeconds, () =>
            {
                March(RoadStep(link.ToScreen, link.ToExit), -1);
                Companion?.Teleport(ExitCentre(link.ToScreen, link.ToExit));
            });
        }
        finally
        {
            if (IsInstanceValid(this) && Walker != null)
            {
                Walker.March = null;
                ApplyFrozen();
            }
        }
    }

    private void March(PF2eVec? step, int way)
    {
        if (Walker == null || step is not { } s) return;
        Walker.March = new Vector2(s.x, s.y) * way;
        Walker.MarchFloor = Stage.GroundAt;
        ApplyFrozen();
    }
}
