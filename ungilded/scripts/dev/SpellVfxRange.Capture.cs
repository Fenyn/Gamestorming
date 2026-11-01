using System;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    private Camera3D? _captureCamera;
    [Export] public Camera3D RangeCamera { get; set; } = null!;

    public override void _ExitTree()
    {
        _leaving = true;
        ReleaseCaptureCamera();
    }

    private void ReleaseCaptureCamera()
    {
        if (_captureCamera == null) return;
        _captureCamera.ClearCurrent(false);
        _captureCamera = null;
    }

    private void BeginCaptureCamera()
    {
        if (_captureCamera != null) return;
        // The combat rig keeps its own focus, shake and action tweens. None owns this camera.
        _captureCamera = RangeCamera;
        _captureCamera.GlobalPosition = OS.GetCmdlineUserArgs().Contains("--side")
            ? CaptureLookAt + new Vector3(-8, 10.3f, 8.5f) : CaptureEye;
        _captureCamera.LookAt(CaptureLookAt);
        _captureCamera.Fov = CaptureFov;
        _captureCamera.MakeCurrent();
    }

    private async Task CaptureCast(Task<ActionExecutionResult> cast, Func<int> played, string id, bool layered)
    {
        if (layered) BeginCaptureCamera();
        try
        {
            for (int frame = 0; frame < 180 && played() == 0 && !cast.IsCompleted; frame++)
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            double elapsed = 0;
            bool dense = OS.GetCmdlineUserArgs().Contains("--dense");
            if (dense)
            {
                await CaptureDense(id);
                return;
            }
            var times = layered ? new[] { 0.03, 0.08, 0.16, 0.26, 0.40, 0.60, 0.85, 1.10, 1.50, 1.95 }
                : new[] { 0.12, 0.40, 0.80 };
            foreach (double instant in times)
            {
                await ToSignal(GetTree().CreateTimer(instant - elapsed), SceneTreeTimer.SignalName.Timeout);
                elapsed = instant;
                await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                DirAccess.MakeDirRecursiveAbsolute(ProjectSettings.GlobalizePath(ShotPath));
                var frame = GetViewport().GetTexture().GetImage();
                frame.Convert(Image.Format.Rgba8);
                if (ProjectSettings.GetSetting("rendering/viewport/hdr_2d", false).AsBool()) frame.LinearToSrgb();
                frame.SavePng(ShotPath.PathJoin(id + "-" + instant.ToString("0.00", CultureInfo.InvariantCulture) + ".png"));
            }
        }
        finally
        {
            ReleaseCaptureCamera();
        }
    }

    private async Task CaptureDense(string id)
    {
        var directory = ShotPath.PathJoin(id + "-motion");
        DirAccess.MakeDirRecursiveAbsolute(ProjectSettings.GlobalizePath(directory));
        double elapsed = 0;
        double[] times = { 0.03, 0.08, 0.16, 0.26, 0.40, 0.60, 0.85, 1.10, 1.50, 1.95 };
        int sample = 0;
        for (int tick = 0; elapsed < 2.0 && tick < 180; tick++)
        {
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            elapsed += GetProcessDeltaTime();
            bool keyframe = sample < times.Length && elapsed >= times[sample];
            if (tick % 2 != 0 && !keyframe) continue;
            var frame = GetViewport().GetTexture().GetImage();
            frame.Convert(Image.Format.Rgba8);
            if (ProjectSettings.GetSetting("rendering/viewport/hdr_2d", false).AsBool()) frame.LinearToSrgb();
            if (tick % 2 == 0) frame.SavePng(directory.PathJoin($"{tick:000}.png"));
            while (sample < times.Length && elapsed >= times[sample])
            {
                frame.SavePng(ShotPath.PathJoin(id + "-" + times[sample].ToString("0.00", CultureInfo.InvariantCulture) + ".png"));
                sample++;
            }
        }
    }
}
