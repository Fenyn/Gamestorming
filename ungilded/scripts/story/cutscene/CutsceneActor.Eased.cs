using System;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

public partial class CutsceneActor
{
    /// <summary>Walk along <paramref name="way"/> (from the share of the way to a point in the parent's metres), slowly at both ends,
    /// with the feet at the pace of the ground. It stops as the walk shows picture <paramref name="endsOn"/>, and with
    /// <paramref name="stays"/> stands on that picture.</summary>
    public Task WalkEased(Func<float, Vector3> way, WalkPace pace, Vector2 facing, Vector2 endFacing, StringName clip, float clipSpeed, int endsOn, bool stays, int startsOn = -1)
    {
        StopWalk();
        var done = new TaskCompletionSource();
        _walkDone = done;
        Destination = way(1f);
        Visible = true;
        Face(facing);
        _sprite.WalkClip = clip;
        _pace = pace.Speed;
        _sprite.SetPace(true, pace.Speed, clipSpeed);
        var drawn = _sprite.DrawnClip ?? "";
        var (rate, from) = pace.Fit(_sprite.Pictures, drawn, endsOn, endsOn, _sprite.AnimationSpeed);
        if (startsOn >= 0) (rate, from) = (pace.FitFrom(_sprite.Pictures, drawn, startsOn, endsOn, rate), startsOn);
        _sprite.WalkFrom(from);
        var tween = CreateTween();
        _walk = tween;
        tween.TweenMethod(Callable.From<float>(t =>
        {
            Position = way(pace.MetresAt(t) / pace.Metres);
            _sprite.AnimationSpeed = rate * pace.ShareAt(t);
        }), 0f, pace.Seconds, pace.Seconds);
        tween.Finished += () =>
        {
            if (_walk != tween) return;
            _walk = null;
            _walkDone = null;
            _sprite.SetPace(false, 0f, 0f);
            if (stays) _sprite.HoldPose(drawn, stays: true, endsOn, still: true);
            Face(endFacing);
            done.TrySetResult();
        };
        return done.Task;
    }
}
