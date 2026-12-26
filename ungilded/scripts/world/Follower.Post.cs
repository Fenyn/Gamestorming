using Godot;

namespace Ungilded.World;

/// <summary>A follower who leaves the trail for a while to stand on a mark, and who hurries after a leader who has gone ahead.</summary>
public partial class Follower
{
    [Export] public float PostSpeed { get; set; } = 1.6f;

    /// <summary>Metres per second of a follower who catches up: at least the first, and the second over the leader's own.</summary>
    [Export] public float CatchUpSpeed { get; set; } = 2.6f;
    [Export] public float CatchUpGain { get; set; } = 1.2f;

    private (Vector3 At, Vector2 Facing, StringName Clip)? _post;
    private bool _onPost, _catchingUp;

    public bool Posted => _post != null;

    /// <summary>Walk straight to <paramref name="at"/> and hold <paramref name="clip"/> there until <see cref="LeavePost"/>.</summary>
    public void Post(Vector3 at, Vector2 facing, StringName clip, bool atOnce)
    {
        _post = (at, facing, clip);
        _onPost = _catchingUp = false;
        if (atOnce) TakePost();
    }

    public void LeavePost()
    {
        if (_post == null) return;
        _post = null;
        _onPost = false;
        if (_actor != null) _actor.Sprite.HeldPose = "";
    }

    /// <summary>Take the pose again where the follower already stands on its mark.</summary>
    public void KeepPost()
    {
        if (_onPost) TakePost();
    }

    /// <summary>Close the gap to the leader without waiting for the leader to walk. The way is cut short to the last point of the
    /// leader's trail that can be reached straight from here.</summary>
    public void CatchUp()
    {
        _catchingUp = true;
        if (Target != null && FloorAlong(GlobalPosition, Target.GlobalPosition))
        {
            _crumbs.Clear();
            return;
        }
        for (int i = _crumbs.Count - 1; i > 0; i--)
        {
            if (!FloorAlong(GlobalPosition, new Vector3(_crumbs[i].X, GlobalPosition.Y, _crumbs[i].Y))) continue;
            _crumbs.RemoveRange(0, i);
            return;
        }
    }

    /// <summary>Stand on the mark at once. False when there is none.</summary>
    private bool TakePost()
    {
        if (_post is not { } post) return false;
        GlobalPosition = Ground == null ? post.At : post.At with { Y = Ground.HeightAt(post.At) };
        SetMoving(false, 0f);
        _onPost = true;
        Face(post.Facing);
        if (_actor != null) _actor.Sprite.HeldPose = post.Clip;
        return true;
    }

    private void WalkToPost(float delta)
    {
        if (_onPost || _post is not { } post) return;
        var here = Plane(GlobalPosition);
        var to = here.MoveToward(Plane(post.At), PostSpeed * delta);
        if (to.IsEqualApprox(Plane(post.At)))
        {
            TakePost();
            return;
        }
        var at = new Vector3(to.X, GlobalPosition.Y, to.Y);
        GlobalPosition = Ground == null ? at : at with { Y = Ground.HeightAt(at) };
        Face(to - here);
        SetMoving(true, PostSpeed);
    }

    /// <summary>Metres to walk this frame: what the leader made, as far as there is <paramref name="slack"/>.</summary>
    private float Stride(float travel, float slack, float delta)
    {
        if (slack <= 0f) _catchingUp = false;
        if (_catchingUp) return Mathf.Min(Mathf.Max(travel + CatchUpGain * delta, CatchUpSpeed * delta), slack);
        return travel < StillDistance || slack <= 0f ? 0f : Mathf.Min(travel, slack);
    }
}
