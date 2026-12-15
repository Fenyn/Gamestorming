using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Tutorial.Encounters;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// Camera check in Encounter 1 with the field parked under the director: the rotate key and the
/// wheel move the combat camera, and the parked field camera does not take them.
/// </summary>
public partial class FieldStorySpike
{
    /// <summary>Seconds the camera gets to finish a turn after the input.</summary>
    [Export] public float CameraTurnSeconds { get; set; } = 1f;

    private const float YawToleranceDegrees = 1f;

    /// <summary>The real runner the spike's <see cref="QuickWinRunner"/> wraps.</summary>
    private PrologueEncounterRunner? _encounterRunner;

    private async Task CheckCombatCameraOverField(FieldSegment field)
    {
        Node? node = _encounterRunner?.Scene?.ActiveCamera;
        while (node != null && node is not OrbitCameraRig) node = node.GetParent();
        if (node is not OrbitCameraRig rig)
        {
            Check("fight camera: the combat scene has an OrbitCameraRig over its camera", false);
            return;
        }
        var fieldRig = field.Camera;

        await SettleTurn(rig);
        float combatYaw = rig.Yaw, fieldYaw = fieldRig.Yaw;
        GetViewport().PushInput(new InputEventAction { Action = InputNames.RotateLeft, Pressed = true });
        GetViewport().PushInput(new InputEventAction { Action = InputNames.RotateLeft, Pressed = false });
        await SettleTurn(rig);
        Check($"fight camera: the rotate key turns the combat yaw {combatYaw:0.#} -> {rig.Yaw:0.#}, field yaw {fieldYaw:0.#} -> {fieldRig.Yaw:0.#}",
            Mathf.Abs(combatYaw - rig.Yaw - rig.SnapStepDegrees) < YawToleranceDegrees
            && Mathf.Abs(fieldRig.Yaw - fieldYaw) < YawToleranceDegrees);

        float combatZoom = rig.Distance, fieldZoom = fieldRig.Distance;
        var at = GetViewport().GetVisibleRect().GetCenter();
        GetViewport().PushInput(new InputEventMouseButton
            { ButtonIndex = MouseButton.WheelUp, Pressed = true, Position = at, GlobalPosition = at, Factor = 1f }, true);
        GetViewport().PushInput(new InputEventMouseButton
            { ButtonIndex = MouseButton.WheelUp, Pressed = false, Position = at, GlobalPosition = at, Factor = 1f }, true);
        await SettleTurn(rig);
        Check($"fight camera: the wheel zooms the combat camera {combatZoom:0.#} -> {rig.Distance:0.#}, field {fieldZoom:0.#} -> {fieldRig.Distance:0.#}",
            !Mathf.IsEqualApprox(rig.Distance, combatZoom) && Mathf.IsEqualApprox(fieldRig.Distance, fieldZoom));
    }

    /// <summary>Wait up to <see cref="CameraTurnSeconds"/> for a snap in flight to land.</summary>
    private async Task SettleTurn(OrbitCameraRig rig)
    {
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        for (float waited = 0; waited < CameraTurnSeconds && rig.Turning; waited += (float)GetProcessDeltaTime())
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
}
