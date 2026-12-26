using System.Threading.Tasks;
using Godot;
using Ungilded.Props;

namespace Ungilded.Story.Cutscene;

/// <summary>A movable part of a <see cref="RoomSet"/>: a door, a cup, a light. Its moves count from the
/// place it was authored in.</summary>
public sealed class SetPiece
{
    private readonly Node3D _node;
    private readonly Vector3 _home;
    private readonly Vector3 _homeTurn;
    private Tween? _tween;
    private TaskCompletionSource? _moving;

    public SetPiece(Node3D node)
    {
        _node = node;
        _home = node.Position;
        _homeTurn = node.RotationDegrees;
    }

    public void Show(bool shown) => _node.Visible = shown;

    /// <summary>Blend to <paramref name="move"/> metres and <paramref name="turn"/> degrees from the
    /// authored pose. A move that replaces another ends its task.</summary>
    public Task Move(Vector3 move, Vector3 turn, float seconds, Tween.TransitionType transition)
    {
        End();
        if (seconds <= 0f)
        {
            _node.Position = _home + move;
            _node.RotationDegrees = _homeTurn + turn;
            return Task.CompletedTask;
        }
        var tween = _node.CreateTween().SetParallel().SetTrans(transition).SetEase(Tween.EaseType.Out);
        tween.TweenProperty(_node, "position", _home + move, seconds);
        tween.TweenProperty(_node, "rotation_degrees", _homeTurn + turn, seconds);
        return Run(tween);
    }

    /// <summary>Tremble by <paramref name="metres"/> for <paramref name="seconds"/>, then rest where it was.</summary>
    public void Tremble(float metres, float seconds, float hertz)
    {
        var rest = _node.Position;
        var tween = _node.CreateTween();
        tween.TweenMethod(Callable.From<float>(t => _node.Position = rest + new Vector3(
            Mathf.Sin(t * hertz * Mathf.Tau), 0f, Mathf.Sin(t * hertz * 1.3f * Mathf.Tau)) * metres), 0f, seconds, seconds);
        tween.TweenCallback(Callable.From(() => _node.Position = rest));
    }

    /// <summary>Swing about its own z axis by up to <paramref name="degrees"/>, dying away over <paramref name="seconds"/>.</summary>
    public void Swing(float degrees, float seconds, float hertz)
    {
        End();
        var tween = _node.CreateTween();
        _tween = tween;
        tween.TweenMethod(Callable.From<float>(t => _node.RotationDegrees = _homeTurn + new Vector3(0f, 0f,
            Mathf.Sin(t * hertz * Mathf.Tau) * degrees * (1f - t / seconds) * (1f - t / seconds))), 0f, seconds, seconds);
    }

    /// <summary>Blend a light piece to <paramref name="energy"/>.</summary>
    public Task Light(float energy, float seconds)
    {
        if (_node is not Light3D light) return Task.CompletedTask;
        light.Visible = true;
        End();
        if (light is FlickerLight flame)
        {
            // Its own script writes the energy, so the share it burns at moves instead.
            float level = energy / flame.AuthoredEnergy;
            if (seconds <= 0f)
            {
                flame.Level = level;
                return Task.CompletedTask;
            }
            var burn = flame.CreateTween();
            burn.TweenMethod(Callable.From<float>(l => flame.Level = l), flame.Level, level, seconds);
            return Run(burn);
        }
        if (seconds <= 0f)
        {
            light.LightEnergy = energy;
            return Task.CompletedTask;
        }
        var tween = light.CreateTween();
        tween.TweenProperty(light, "light_energy", energy, seconds);
        return Run(tween);
    }

    private Task Run(Tween tween)
    {
        var done = new TaskCompletionSource();
        _tween = tween;
        _moving = done;
        tween.Finished += () => done.TrySetResult();
        return done.Task;
    }

    private void End()
    {
        _tween?.Kill();
        _tween = null;
        _moving?.TrySetResult();
        _moving = null;
    }
}
