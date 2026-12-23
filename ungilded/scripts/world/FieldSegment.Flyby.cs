using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// A camera flight over the built floor (<see cref="FlybyPath"/>), as the intro plays it behind its
/// last page. From <see cref="PoseFlyby"/> until the camera lands every room of the floor is lit, with
/// its torches and roamers, and every story pack shows; the cutaway follows the camera as it always
/// does. The look's key light is up for the flight (<see cref="Look.LookScene.LightForFlight"/>), as the
/// party's lantern reaches only its own room, and fades out around the landing (<see cref="FlightLightSeconds"/>).
/// On landing the light goes back to the party's room and the other rooms' packs hide.
/// </summary>
public partial class FieldSegment
{
    /// <summary>Seconds before the landing at which the flight's fill light starts to fade.</summary>
    [Export] public float FlightLightLeadSeconds { get; set; } = 1f;

    /// <summary>Seconds the fill light takes to fade, past the landing.</summary>
    [Export] public float FlightLightSeconds { get; set; } = 3f;

    /// <summary>Light every room and hold the camera on the first key of <paramref name="path"/> until
    /// <see cref="FlyAsync"/>.</summary>
    public void PoseFlyby(FlybyPath path)
    {
        LightAll();
        Stage.Look?.LightForFlight(1f);
        foreach (var (light, _) in _torchRooms)
            if (IsInstanceValid(light)) light.SetRoomLit(true);
        foreach (var roamer in _roamers) roamer.SetShade(1f);
        var legs = path.Keys.Select(key => (PoseOf(key), (double)key.Seconds)).ToList();
        Camera.PoseFlyby(legs, path.HoldSeconds, path.LandSeconds);
        ShadePacks();
    }

    /// <summary>Fly the posed path down onto the party. Completes as the camera lands, with the light
    /// going back to the party's room.</summary>
    public async Task FlyAsync()
    {
        var landing = Camera.PlayFlyby();
        _ = FadeFlightLight(landing);
        await landing;
        if (IsInstanceValid(this) && _rooms.ContainsKey(ActiveScreen)) SetActiveRoom(ActiveScreen, true);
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

    /// <summary>Put the camera on the follow pose at once and light only the party's room.</summary>
    public void LandFlyby()
    {
        Camera.LandFlyby();
        _flightLight?.Kill();
        Stage.Look?.LightForFlight(0f);
        if (_rooms.ContainsKey(ActiveScreen)) SetActiveRoom(ActiveScreen, false);
    }

    /// <summary>The orbit pose <paramref name="key"/> names on the built floor.</summary>
    private CameraPose PoseOf(FlybyKey key)
    {
        var tile = new PF2eVec(Mathf.RoundToInt(key.Tile.X), Mathf.RoundToInt(key.Tile.Y));
        var within = key.Tile - new Vector2(tile.x, tile.y);
        var point = TileCentre(key.Screen, tile) + new Vector3(within.X, key.Height, within.Y);
        return new CameraPose(point, key.Yaw, key.Pitch, key.Distance);
    }
}
