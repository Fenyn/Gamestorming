using Godot;

namespace Ungilded.World;

/// <summary>From where the boys lie after the fight to where the arrest has them. The arrest is written for a Player to the left of the Friend.
/// Where he lies to the right, it is mirrored round the Friend, so that nobody changes sides.</summary>
internal sealed partial class OverrunPlan
{
    /// <summary>The Player lies to the right of the Friend.</summary>
    public bool Turned { get; private set; }

    /// <summary>The Player's place, off the one that <see cref="Placed"/> would give him without it.</summary>
    private Vector2 _stretch;

    private Vector2 _crawlsFrom;

    /// <summary>Metres by which the boys lie further apart than in the written scene.</summary>
    public float Wider => _stretch.X * (Turned ? 1f : -1f);

    /// <summary>The cut at <paramref name="at"/> hides a shift of each boy by <see cref="OverrunScene.ShiftMost"/> metres. Over the rest of the way the
    /// Player crawls. Returns when he is there.</summary>
    private float Meet(float at)
    {
        float hand = Mathf.Sign(FriendFalls.X - _player.X) is var sign && sign != 0f ? sign : 1f;
        Turned = hand < 0f;
        var gap = _player - FriendFalls;
        var room = _scene.Apart;
        var left = new Vector2(-hand * Mathf.Clamp(Mathf.Abs(gap.X), room.Position.X, room.End.X), Mathf.Clamp(gap.Y, room.Position.Y, room.End.Y)) - gap;
        // In depth first, since he crawls to the side.
        float most = _scene.ShiftMost * 2f, deep = Mathf.Clamp(left.Y, -most, most);
        most = Mathf.Sqrt(most * most - deep * deep);
        var hidden = new Vector2(Mathf.Clamp(left.X, -most, most), deep);
        var friend = hidden.Length() > _scene.ShiftMost ? -0.5f * hidden : Vector2.Zero;
        if (!_clear(FriendFalls, FriendFalls + friend)) friend = Vector2.Zero;
        left -= hidden;
        // Too near even so: there is no way to crawl backwards.
        if (left.X * hand < 0f)
        {
            GD.Print($"[Overrun] the Player shifts {Mathf.Abs(left.X):0.00} m more under the cut");
            hidden.X += left.X;
            left.X = 0f;
        }
        FriendFalls += friend;
        _player += hidden + friend;
        _crawlsFrom = _player;
        int pulls = left.Length() > 0.05f ? Mathf.CeilToInt(left.Length() / _scene.CrawlSteps[^1]) : 0;
        var goal = _player + left.Normalized() * pulls * _scene.CrawlSteps[^1];
        CutTo(new[] { FriendFalls, _player, goal }, at, 21f);
        float middle = (FriendFalls.X + goal.X) * 0.5f;
        _step.Add(new PlannedMove(new SceneMove { Act = SceneAct.ClearPlants, At = at, Distance = Mathf.Abs(FriendFalls.X - goal.X) * 0.5f + 1.2f }, new Vector2(middle, Mathf.Min(FriendFalls.Y, goal.Y) + 0.1f), Vector2.Zero, 0f));
        Do(Friend, SceneAct.Pull, at);
        if (friend != Vector2.Zero) Stand(Friend, FriendFalls, new Vector2(-_side, 0f), at);
        Stand(Player, _player, new Vector2(hand, 0f), at);
        GD.Print($"[Overrun] arrest {(Turned ? "mirrored" : "as written")}: from {gap.X:0.00}, {gap.Y:0.00} m; Friend shifts {friend.Length():0.00}, Player {(hidden + friend).Length():0.00}, crawls {_player.DistanceTo(goal):0.00} m");
        if (pulls > 0)
        {
            float leaves = at + 0.35f, pull = Ungilded.Combat.BillboardSpriteAnimator.ClipSeconds(PlayerFrames, _scene.CrawlClip);
            if (pull > 0f)
            {
                _step.Add(new PlannedMove(new SceneMove { Actor = Player, Act = SceneAct.Crawl, At = leaves, Clip = _scene.CrawlClip, EndsOn = pulls, Then = "reach_out", StartsOn = 12 }, goal, Vector2.Zero, 0f));
                for (int i = 0; i < pulls; i++) Do("", SceneAct.Sound, leaves + (i + 0.35f) * pull, clip: "step_grass");
                at = leaves + pulls * pull + 0.4f;
            }
        }
        _player = goal;
        _stretch = _player - Placed(_scene.PlayerMark);
        return at;
    }

    /// <summary>For one in front of the boys on the way to <paramref name="mark"/>: the place past the outer end of whoever lies in that way, and behind him.</summary>
    private Vector2? Behind(Vector2 from, Vector2 mark)
    {
        foreach (var (near, far) in new[] { (_player, _crawlsFrom), (FriendFalls, FriendFalls) })
        {
            if (from.Y < near.Y - 0.3f || (from.X - near.X) * (mark.X - near.X) > 0f) continue;
            float side = Mathf.Sign(from.X - near.X), end = side * Mathf.Max(near.X * side, far.X * side);
            return new Vector2(side * Mathf.Max(end * side + 1.1f, from.X * side), near.Y - 0.8f);
        }
        return null;
    }

    /// <summary>Where a mark of the written scene is in this one. The marks round the Player go with him, those round the Friend stay with him, and
    /// those between them go half the way.</summary>
    public Vector2 Placed(Vector2 written)
    {
        float share = Share(written);
        var off = written - _scene.WrittenFor;
        // Out of sight on the road, which stays on the left.
        if (share > 3f) return FriendFalls + off;
        var at = FriendFalls + new Vector2(Turned ? -off.X : off.X, off.Y) + _stretch * (Between(written) ? 0.5f : share > 0.5f ? 1f : 0f);
        if (share is > -1f and < 1.9f) return at;
        // Those who keep watch further out stand on the near side of whatever is in their way.
        for (int i = 0; i <= 8; i++)
            if (at + new Vector2(0.25f * i * Mathf.Sign(FriendFalls.X - at.X), 0f) is var near && _clear(near + new Vector2(0f, 0.3f), near)) return near;
        return at;
    }

    /// <summary>Whether a mark lies between the boys.</summary>
    public bool Between(Vector2 written) => Share(written) is > 0.2f and < 0.8f;

    /// <summary>How far a mark is on the way from the Friend, 0, to the Player, 1.</summary>
    private float Share(Vector2 written) => (_scene.WrittenFor.X - written.X) / (_scene.WrittenFor.X - _scene.PlayerMark.X);
}
