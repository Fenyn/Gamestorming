using System.Diagnostics;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.World;

/// <summary>
/// A climb from one floor of a <see cref="FieldSegment"/> to another (contract:
/// <c>engineering/screens.md</c>, "Floors"): the party freezes, the fade goes down, the current floor
/// is freed and the target floor built, the party lands one tile in from the arrival exit with the
/// camera on it, the black holds for <see cref="FieldSegment.ClimbDipSeconds"/> counted from the
/// start of the build, and the fade comes up. The field state lives in the segment's
/// <see cref="WorldState"/>, which the free does not touch. The free and build are timed, because
/// they must fit inside the climb. A segment freed mid-climb stops at the next await.
/// </summary>
public sealed class FloorTransition
{
    private readonly FieldSegment _field;

    public FloorTransition(FieldSegment field) => _field = field;

    /// <summary>Seconds the last climb took to free one floor and build the next.</summary>
    public double LastBuildSeconds { get; private set; }

    /// <param name="fade">Seconds each way of the fade; null for a jump's.</param>
    /// <param name="landed">Run once the party stands on the new floor, while the screen is still black.</param>
    public async Task ClimbAsync(string screen, string exitId, float? fade = null, System.Action? landed = null)
    {
        float seconds = fade ?? _field.JumpDipSeconds;
        _field.BeginMove();
        try
        {
            await _field.Fade.FadeIn(seconds);
            if (!GodotObject.IsInstanceValid(_field)) return;
            var watch = Stopwatch.StartNew();
            _field.TearDownFloor();
            _field.BuildFloor(_field.World.FloorOf[screen]);
            LastBuildSeconds = watch.Elapsed.TotalSeconds;
            _field.LandAt(screen, exitId, turn: true);

            double hold = _field.ClimbDipSeconds - watch.Elapsed.TotalSeconds;
            if (hold > 0)
                await _field.ToSignal(_field.GetTree().CreateTimer(hold), SceneTreeTimer.SignalName.Timeout);
            if (!GodotObject.IsInstanceValid(_field)) return;
            landed?.Invoke();
            await _field.Fade.FadeOut(seconds);
        }
        finally
        {
            if (GodotObject.IsInstanceValid(_field)) _field.EndMove();
        }
    }
}
