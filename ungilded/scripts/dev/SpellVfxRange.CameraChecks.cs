using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    // Observe the rendered viewport, including the reset before each cast and the settle afterward.
    // A still at the impact frame alone misses a camera that zooms out and back between frames.
    private async Task RunCameraChecks()
    {
        if (DisplayServer.GetName() == "headless")
        {
            GD.PushError("Camera checks require a rendered viewport.");
            GetTree().Quit(1);
            return;
        }
        var anchors = new[] { new Vector3(4.5f, 1, 4.5f), new Vector3(5.5f, 1, 4.5f), new Vector3(7.5f, 1, 4.5f) };
        Vector2[] reference = Array.Empty<Vector2>();
        float drift = 0;
        int frames = 0;
        string capture = "";
        string directory = ShotPath.PathJoin(OS.GetCmdlineUserArgs().Contains("--before") ? "camera_before" : "camera_after");
        DirAccess.MakeDirRecursiveAbsolute(ProjectSettings.GlobalizePath(directory));
        void Sample()
        {
            var camera = GetViewport().GetCamera3D();
            var points = anchors.Select(camera.UnprojectPosition).ToArray();
            if (reference.Length == 0) reference = points;
            for (int i = 0; i < points.Length; i++) drift = Math.Max(drift, points[i].DistanceTo(reference[i]));
            frames++;
            if (capture.Length > 0 && _autoPlayed > 0)
            {
                GetViewport().GetTexture().GetImage().SavePng(directory.PathJoin(capture + ".png"));
                capture = "";
            }
        }
        try
        {
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            GetViewport().GetTexture().GetImage().SavePng(directory.PathJoin("idle.png"));
            Sample();
            RenderingServer.FramePostDraw += Sample;
            foreach (string id in new[] { "electric-arc", "electric-arc", "ignition", "void-warp", "fireball", "preset-heal" })
            {
                SpellChoice.Select(_filteredSpells.FindIndex(spell => spell.SpellId == id));
                SelectSpell();
                if (id == "preset-heal") VariantChoice.Select(1);
                _autoPlayed = 0;
                capture = id;
                Check(id + " completes under camera observation", await CastSelected() == ActionExecutionResult.Completed);
                await ToSignal(GetTree().CreateTimer(0.5), SceneTreeTimer.SignalName.Timeout);
            }
            GD.Print($"CAMERA TRACE: {frames} rendered frames, maximum anchor drift {drift:F3} px");
            Check("View stays fixed through casts, impacts and encounter resets", frames > 30 && drift < 0.05f);
            GetViewport().GetTexture().GetImage().SavePng(directory.PathJoin("settled.png"));
        }
        catch (Exception error) { GD.PushError(error.ToString()); _failures++; }
        finally { RenderingServer.FramePostDraw -= Sample; }
        GD.Print($"RANGE CAMERA RESULT: {(_failures == 0 ? "PASS" : "FAIL")} ({_failures} failures)");
        GetTree().Quit(_failures == 0 ? 0 : 1);
    }
}
