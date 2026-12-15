using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;
using Ungilded.Tutorial.Encounters;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>
/// Camera check in a live Prologue fight: the rotate key turns the combat camera a quarter turn with
/// no overlay, under a tutorial tip and under a dialogue line, and a middle-button drag orbits it
/// under the tip and the line. The tip's dim still stops a left click outside its cutout, and the
/// rotate key does not advance the line.
/// </summary>
public partial class StoryFlowSpike
{
    /// <summary>Seconds the camera gets to finish a turn after the input.</summary>
    [Export] public float CameraTurnSeconds { get; set; } = 1f;

    /// <summary>Pixels the simulated middle-button drag travels.</summary>
    [Export] public float CameraDragPixels { get; set; } = 200f;

    /// <summary>Points per screen side tried when looking for a point the tip's dim blocks or passes.</summary>
    [Export] public int ProbeGridSide { get; set; } = 7;

    private const float YawToleranceDegrees = 1f;

    private async Task CheckCameraInFight(PrologueDirector director, PrologueEncounterRunner runner)
    {
        var rig = RigOf(runner.Scene);
        if (rig == null)
        {
            Check("camera: the fight has an OrbitCameraRig over its camera", false);
            return;
        }
        var popup = director.Popup;
        var box = director.Dialogue;

        bool clear = popup.Current == null && !box.IsShowing;
        Check($"camera (a): with no overlay ({clear}), the rotate key turns the yaw 90 degrees",
            clear && await TurnsOnRotateKey(rig));

        for (float waited = 0; waited < RunTimeoutSeconds && !(popup.Current != null && director.Fade.IsClear && !box.IsShowing);
             waited += (float)GetProcessDeltaTime())
        {
            if (box.IsShowing) box.Advance();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        var tip = popup.Current;
        if (tip == null)
        {
            Check("camera (b): a tip shows in Encounter 1", false);
            return;
        }
        Check($"camera (b): under tip {tip.Id}, the rotate key turns the yaw 90 degrees", await TurnsOnRotateKey(rig));
        var blocked = ProbePoint(p => !popup.PassesClick(p));
        if (blocked is { } point)
        {
            Check($"camera (b): under tip {tip.Id}, the dim stops a left click at {point}", LeftClickStops(point));
            Check($"camera (b): under tip {tip.Id}, a middle drag over the dim at {point} orbits the yaw",
                await OrbitsOnMiddleDrag(rig, point));
        }
        else GD.Print($"  tip {tip.Id} blocks no probe point; the dim drag check is skipped");

        var line = new DialogueLine { IsNarration = true, Text = "Camera check." };
        var say = box.Say(line);
        for (float waited = 0; waited < RunTimeoutSeconds && box.CurrentLine != line; waited += (float)GetProcessDeltaTime())
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (box.IsRevealing) box.Advance();
        await NextFrame();
        bool held() => box.IsShowing && box.CurrentLine == line && !say.IsCompleted;
        Check("camera (c): under a dialogue line, the rotate key turns the yaw 90 degrees and the line stays",
            held() && await TurnsOnRotateKey(rig) && held());
        var open = ProbePoint(popup.PassesClick) ?? GetViewport().GetVisibleRect().GetCenter();
        Check($"camera (c): under a dialogue line, a middle drag at {open} orbits the yaw and the line stays",
            await OrbitsOnMiddleDrag(rig, open) && held());
        box.Advance();
        for (float waited = 0; waited < RunTimeoutSeconds && !say.IsCompleted; waited += (float)GetProcessDeltaTime())
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>The rig the scene's camera hangs under (rig &gt; ShakePivot &gt; Camera3D).</summary>
    private static OrbitCameraRig? RigOf(CombatScene? scene)
    {
        Node? node = scene?.ActiveCamera;
        while (node != null && node is not OrbitCameraRig) node = node.GetParent();
        return node as OrbitCameraRig;
    }

    private async Task<bool> TurnsOnRotateKey(OrbitCameraRig rig)
    {
        await SettleTurn(rig);
        float before = rig.Yaw;
        int serial = rig.TurnSerial;
        GetViewport().PushInput(new InputEventAction { Action = InputNames.RotateLeft, Pressed = true });
        GetViewport().PushInput(new InputEventAction { Action = InputNames.RotateLeft, Pressed = false });
        await SettleTurn(rig);
        float turned = before - rig.Yaw;
        GD.Print($"  rotate key: yaw {before:0.#} -> {rig.Yaw:0.#}");
        return rig.TurnSerial != serial && Mathf.Abs(turned - rig.SnapStepDegrees) < YawToleranceDegrees;
    }

    private async Task<bool> OrbitsOnMiddleDrag(OrbitCameraRig rig, Vector2 at)
    {
        await SettleTurn(rig);
        float before = rig.Yaw;
        int serial = rig.OrbitSerial;
        var drag = new Vector2(CameraDragPixels, 0);
        var viewport = GetViewport();
        viewport.PushInput(new InputEventMouseButton
            { ButtonIndex = MouseButton.Middle, Pressed = true, Position = at, GlobalPosition = at, ButtonMask = MouseButtonMask.Middle }, true);
        viewport.PushInput(new InputEventMouseMotion
            { Position = at + drag, GlobalPosition = at + drag, Relative = drag, ButtonMask = MouseButtonMask.Middle }, true);
        viewport.PushInput(new InputEventMouseButton
            { ButtonIndex = MouseButton.Middle, Pressed = false, Position = at + drag, GlobalPosition = at + drag }, true);
        await SettleTurn(rig);
        GD.Print($"  middle drag: yaw {before:0.#} -> {rig.Yaw:0.#}, orbit serial {serial} -> {rig.OrbitSerial}");
        return rig.OrbitSerial != serial && Mathf.Abs(rig.Yaw - before) > YawToleranceDegrees;
    }

    /// <summary>True when a left press at <paramref name="at"/> is consumed before the board sees it.</summary>
    private bool LeftClickStops(Vector2 at)
    {
        var viewport = GetViewport();
        viewport.PushInput(new InputEventMouseButton
            { ButtonIndex = MouseButton.Left, Pressed = true, Position = at, GlobalPosition = at, ButtonMask = MouseButtonMask.Left }, true);
        bool stopped = viewport.IsInputHandled();
        viewport.PushInput(new InputEventMouseButton
            { ButtonIndex = MouseButton.Left, Pressed = false, Position = at, GlobalPosition = at }, true);
        return stopped;
    }

    /// <summary>Wait up to <see cref="CameraTurnSeconds"/> for a snap in flight to land.</summary>
    private async Task SettleTurn(OrbitCameraRig rig)
    {
        await NextFrame();
        for (float waited = 0; waited < CameraTurnSeconds && rig.Turning; waited += (float)GetProcessDeltaTime())
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>The first point of a grid over the viewport that <paramref name="wanted"/> accepts.</summary>
    private Vector2? ProbePoint(System.Func<Vector2, bool> wanted)
    {
        var size = GetViewport().GetVisibleRect().Size;
        for (int y = 0; y < ProbeGridSide; y++)
        for (int x = 0; x < ProbeGridSide; x++)
        {
            var point = new Vector2((x + 0.5f) * size.X / ProbeGridSide, (y + 0.5f) * size.Y / ProbeGridSide);
            if (wanted(point)) return point;
        }
        return null;
    }
}
