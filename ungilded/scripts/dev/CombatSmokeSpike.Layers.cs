using System.Threading.Tasks;
using Godot;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>
/// UNGILDED_SMOKE_LAYERS: lift the second rat 15 ft ("swap" lifts the first), sink the other underground, give the hero a fly Speed
/// and raise the move layer to 10 ft, then save combat_smoke_layers.png and put everything back.
/// </summary>
public partial class CombatSmokeSpike
{
    private static readonly object LayerShotSource = new();

    private async Task CaptureLayers(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        int lifted = OS.GetEnvironment("UNGILDED_SMOKE_LAYERS") == "swap" ? 0 : 1;
        var flyer = session.Team2[lifted];
        var burrower = session.Team2[1 - lifted];
        var grid = session.Grid;
        MovementSpeedGrants.Grant(hero, LayerShotSource, MovementMode.Fly, 30);
        FlightRules.HoldAloft(flyer, LayerShotSource);
        FlightRules.SetAltitude(flyer, 15, grid);
        FlightRules.SetAltitude(burrower, -BurrowRules.DepthFeet, grid);
        var controller = scene.Controller!;
        controller.BeginMove();
        controller.ChangeMoveLayer(1);
        controller.ChangeMoveLayer(1);
        Check("the move layer rose to a 10 ft Fly", controller.MoveLayerFeet == 10);
        await WaitSeconds(SettleSeconds);
        Check("the layer capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        controller.Cancel();
        FlightRules.SetAltitude(burrower, 0, grid);
        FlightRules.SetAltitude(flyer, 0, grid);
        FlightRules.ReleaseAloft(flyer, LayerShotSource, grid);
        MovementSpeedGrants.Revoke(hero, LayerShotSource);
        await WaitSeconds(SettleSeconds);
    }
}
