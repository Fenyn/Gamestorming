using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// A camera flight that lands on the party (<see cref="FlybyPath"/>), as the intro plays it behind its
/// last page. Only the party's room is lit, as in play, and its walls stay cut the way the landing cuts
/// them (<see cref="Terrain.TerrainCutaway.HoldView"/>), so none comes or goes in flight. The look's
/// key light is up for the flight (<see cref="Look.LookScene.LightForFlight"/>) and fades out around
/// the landing (<see cref="FlightLightSeconds"/>).
/// </summary>
public partial class FieldFraming
{
    /// <summary>Seconds before the landing at which the flight's fill light starts to fade.</summary>
    [Export] public float FlightLightLeadSeconds { get; set; } = 1f;

    /// <summary>Seconds the fill light takes to fade, past the landing.</summary>
    [Export] public float FlightLightSeconds { get; set; } = 3f;

    /// <summary>Hold the camera on the first key of <paramref name="path"/> until
    /// <see cref="FlyAsync"/>.</summary>
    public void PoseFlyby(FlybyPath path)
    {
        Stage.Look?.LightForFlight(1f);
        var legs = path.Keys.Select(key => (PoseOf(key), (double)key.Seconds)).ToList();
        Stage.Cutaway?.SetFigures(_party.Figures(), _party.Figures().Count());
        Stage.Cutaway?.HoldView(true);
        Camera.PoseFlyby(legs, path.HoldSeconds, path.LandSeconds);
    }

    /// <summary>Fly the posed path down onto the party. Completes as the camera lands.</summary>
    public async Task FlyAsync()
    {
        var landing = Camera.PlayFlyby();
        _ = FadeFlightLight(landing);
        await landing;
        if (IsInstanceValid(this)) Stage.Cutaway?.HoldView(false);
    }

    /// <summary>Bring the key light back to the floor's own, from just before the landing.</summary>
    private async Task FadeFlightLight(Task landing)
    {
        while (!landing.IsCompleted && Camera.FlybySeconds - Camera.FlybyClock > FlightLightLeadSeconds)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
        }
        _flightLight?.Kill();
        _flightLight = CreateTween();
        _flightLight.TweenMethod(Callable.From<float>(share => Stage.Look?.LightForFlight(share)), 1f, 0f, FlightLightSeconds);
    }

    private Tween? _flightLight;

    /// <summary>Put the camera on the follow pose at once.</summary>
    public void LandFlyby()
    {
        Camera.LandFlyby();
        Stage.Cutaway?.HoldView(false);
        _flightLight?.Kill();
        Stage.Look?.LightForFlight(0f);
    }

    /// <summary>The orbit pose <paramref name="key"/> names, on the built floor or from the landing.</summary>
    private CameraPose PoseOf(FlybyKey key)
    {
        if (key.Screen == "")
        {
            var end = Camera.Flying ? Camera.FlybyEnd : Camera.Pose;
            return new CameraPose(Camera.FollowPoint + new Vector3(key.Tile.X, key.Height, key.Tile.Y),
                end.Yaw + key.Yaw, end.Pitch + key.Pitch, end.Distance + key.Distance);
        }
        var tile = new PF2eVec(Mathf.RoundToInt(key.Tile.X), Mathf.RoundToInt(key.Tile.Y));
        var within = key.Tile - new Vector2(tile.x, tile.y);
        var point = _floor.TileCentre(key.Screen, tile) + new Vector3(within.X, key.Height, within.Y);
        return new CameraPose(point, key.Yaw, key.Pitch, key.Distance);
    }
}
