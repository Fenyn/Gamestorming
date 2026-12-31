using System.Threading.Tasks;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

public partial class FieldSegment
{
    /// <summary>Seconds each way of the fade while the party walks from one map into the next.</summary>
    [Export] public float RoadFadeSeconds { get; set; } = 0.45f;

    /// <summary>Walk on down the road while the picture fades, and in on the next map while it comes back.</summary>
    private async Task WalkRoad(SegmentLink link)
    {
        March(Dressing.RoadStep(link.FromScreen, link.FromExit), 1);
        try
        {
            await _transition.ClimbAsync(link.ToScreen, link.ToExit, RoadFadeSeconds, () =>
            {
                March(Dressing.RoadStep(link.ToScreen, link.ToExit), -1);
                Party.Companion?.Teleport(Floor.ExitCentre(link.ToScreen, link.ToExit));
            });
        }
        finally
        {
            if (IsInstanceValid(this) && Party.Walker != null)
            {
                Party.Walker.March = null;
                ApplyFrozen();
            }
        }
    }

    private void March(PF2eVec? step, int way)
    {
        if (Party.Walker == null || step is not { } s) return;
        Party.Walker.March = new Vector2(s.x, s.y) * way;
        Party.Walker.MarchFloor = Stage.GroundAt;
        ApplyFrozen();
    }
}
