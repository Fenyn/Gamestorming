using Godot;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>
/// The intro on a large board (sewer review round 4, item 9). Rendered, the intro plays before the
/// first turn; its end pose backs off to fit every unit, and by the first hero turn the zoom is back
/// at the tactical distance it had before the intro. It saves the frame the intro ends on as
/// <see cref="IntroEndShotFile"/>. Headless runs play no intro.
/// </summary>
public partial class CombatSmokeSpike
{
    [Export] public string IntroEndShotFile { get; set; } = "r4_smoke_intro_end.png";

    private bool _introSeen;
    private float? _introEndDistance;

    private void WatchIntro(CombatScene scene, string shotDirectory)
    {
        var rig = scene.GetNode<OrbitCameraRig>("%CameraRig");
        bool was = false;
        void Watch()
        {
            if (!IsInstanceValid(scene))
            {
                GetTree().ProcessFrame -= Watch;
                return;
            }
            bool now = scene.IntroPlaying;
            _introSeen |= now;
            if (was && !now)
            {
                _introEndDistance = rig.Distance;
                GetTree().ProcessFrame -= Watch;
                if (!Headless && shotDirectory.Length > 0) SaveViewportCapture(shotDirectory.PathJoin(IntroEndShotFile), ShotSize);
            }
            was = now;
        }
        GetTree().ProcessFrame += Watch;
    }

    private void CheckIntroZoom(CombatScene scene)
    {
        if (Headless) return;
        var rig = scene.GetNode<OrbitCameraRig>("%CameraRig");
        Check($"large board: the intro played and the zoom is back at the tactical distance by the first hero turn ({rig.Distance:0.0} m, tactical {rig.IntroTacticalDistance:0.0} m, {_introEndDistance:0.0} m as the intro ended)",
            _introSeen && Mathf.Abs(rig.Distance - rig.IntroTacticalDistance) < 0.05f);
    }
}
