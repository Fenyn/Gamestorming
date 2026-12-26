using System;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>The fight intro: the foe list fades in over matte bars while the camera closes in on the
/// pack, orbits it through the title's hold and pulls back to frame both sides
/// (OrbitCameraRig.Intro.cs). A click, confirm or decline skips it. Board input and the action bar
/// wait until it ends. With <see cref="EncounterIntroEnabled"/> it plays before the first turn. A
/// host that shows the board first parks the camera on the opening pose (<see cref="ParkIntro"/>)
/// and plays it once the board shows (<see cref="PlayParkedIntro"/>), then slides the HUD in.</summary>
public partial class CombatScene
{
    [Export] public double IntroFadeInSeconds { get; set; } = 0.2;
    [Export] public double IntroHoldSeconds { get; set; } = 1.05;
    [Export] public double IntroFadeOutSeconds { get; set; } = 0.3;
    private Tween? _introFade;

    public bool IntroPlaying => _selection.IntroPlaying;

    /// <summary>True while the camera holds a parked intro's opening pose.</summary>
    public bool IntroParked => _cameraRig.IntroParked;

    private async Task RunIntroAndEncounter(CombatSession session, CombatSetup setup,
        Transform3D? outgoingPose, float outgoingFov, CancellationToken token)
    {
        try
        {
            // Headless simulations retain their immediate turn-start contract.
            if (EncounterIntroEnabled && DisplayServer.GetName() != "headless")
            {
                var subjects = IntroFraming();
                foreach (var hero in Heroes()) hero.StandAway();
                _terrain.ClearSight(subjects?.Units);
                await PlayIntro(t => _cameraRig.PlayIntro(outgoingPose ?? _cameraRig.Camera.GlobalTransform, outgoingFov, t, subjects), token);
            }
            await session.RunAsync(token);
        }
        catch (OperationCanceledException) { }
    }

    /// <summary>Hold the camera on the intro's opening pose, which looks at the pack; the intro ends
    /// at the current yaw and pitch, framing every unit. Call once the first turn is held.</summary>
    public void ParkIntro()
    {
        var subjects = IntroFraming();
        foreach (var hero in Heroes()) hero.StandAway();
        _terrain.ClearSight(subjects?.Units);
        _cameraRig.ParkIntro(subjects);
    }

    /// <summary>The pack's centre and every unit's feet, from their tokens; null with no foe on the board.</summary>
    private IntroSubjects? IntroFraming()
    {
        if (_session == null) return null;
        var pack = new System.Collections.Generic.List<Vector3>();
        var units = new System.Collections.Generic.List<Vector3>();
        foreach (var (unit, foe) in _session.Team1.Select(u => (u, false)).Concat(_session.Team2.Select(u => (u, true))))
        {
            if (UnitVisual(unit) is not { } token) continue;
            units.Add(token.GlobalPosition);
            if (foe) pack.Add(token.GlobalPosition);
        }
        if (pack.Count == 0) return null;
        return new IntroSubjects(pack.Aggregate(Vector3.Zero, (sum, at) => sum + at) / pack.Count, units);
    }

    /// <summary>Play the parked intro: the foe list and the camera from the opening pose to the
    /// end pose. Ends when the camera lands; nothing plays when no intro is parked.</summary>
    public Task PlayParkedIntro()
        => _cameraRig.IntroParked ? PlayIntro(_cameraRig.PlayParkedIntro, _encounter.Token) : Task.CompletedTask;

    private async Task PlayIntro(Func<CancellationToken, Task> camera, CancellationToken token)
    {
        var intro = GetNode<Control>("%EncounterIntro");
        ShowIntroFoes();
        intro.Modulate = Colors.Transparent;
        intro.Show();
        _input.ProcessMode = ProcessModeEnum.Disabled;
        _projector.SetIntroPlaying(true);
        _introFade = CreateTween();
        _introFade.TweenProperty(intro, "modulate", Colors.White, IntroFadeInSeconds);
        _introFade.TweenInterval(IntroHoldSeconds);
        _introFade.TweenProperty(intro, "modulate", Colors.Transparent, IntroFadeOutSeconds);
        await camera(token);
        token.ThrowIfCancellationRequested();
        EndIntro();
    }

    /// <summary>Finish the title fade and the camera reveal at once.</summary>
    public void SkipIntro()
    {
        if (!IntroPlaying) return;
        if (_introFade?.IsValid() == true)
            _introFade.CustomStep(2 * (IntroFadeInSeconds + IntroHoldSeconds + IntroFadeOutSeconds));
        _cameraRig.SkipIntro();
    }

    private void EndIntro()
    {
        _introFade?.Kill();
        _introFade = null;
        _terrain.ClearSight(null);
        GetNodeOrNull<Control>("%EncounterIntro")?.Hide();
        if (_input != null) _input.ProcessMode = ProcessModeEnum.Inherit;
        if (!IntroPlaying) return;
        _projector.SetIntroPlaying(false);
        foreach (var hero in Heroes()) hero.DrawWeapons();
    }

    /// <summary>A click, confirm or decline skips the intro and is used up. A rotate key skips it and
    /// still turns the camera.</summary>
    public override void _Input(InputEvent @event)
    {
        if (!IntroPlaying) return;
        bool skip = @event is InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true }
            || @event.IsActionPressed(InputNames.Confirm) || @event.IsActionPressed(InputNames.Decline);
        bool turn = @event.IsActionPressed(InputNames.RotateLeft) || @event.IsActionPressed(InputNames.RotateRight);
        if (!skip && !turn) return;
        if (skip) GetViewport().SetInputAsHandled();
        SkipIntro();
    }
}
