using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The soldiers: up the road from the left, the first at the undead over the Friend, the others at whichever is nearest, and the
/// Captain at the last one.</summary>
internal sealed partial class OverrunPlan
{
    private void WriteRescue()
    {
        _step = Rescue;
        var soldiers = _scene.Soldiers;
        if (_biter == null || soldiers.Length == 0) return;
        var last = _undead.Where(u => u != _biter).MaxBy(u => u.At.X);
        var targets = _undead.Where(u => u != last).ToList();
        float road = Mathf.Min(FriendFalls.X, Mathf.Min(_player.X, _undead.Min(u => u.At.X))) - _scene.RoadAhead;
        var at = new Vector2[soldiers.Length];
        var free = new float[soldiers.Length];
        _soldiersAt = at;
        for (int i = 0; i < soldiers.Length; i++)
        {
            at[i] = new Vector2(road - 0.9f * i, FriendFalls.Y - 0.5f + (i == 0 ? -0.35f : i % 2 == 0 ? 0.3f : -0.8f));
            free[i] = 0.05f + 0.2f * i;
            Stand(soldiers[i], at[i], Vector2.Right);
        }
        Cut(new Vector2((road + _biter.At.X) * 0.5f + 0.6f, FriendFalls.Y), 0f, Mathf.Clamp((_biter.At.X - road + 3f) / 0.8f, 8f, 10.5f), 15f);
        // They are heard as they are seen.
        for (int i = 0; i < 4; i++) Do("", SceneAct.Sound, 0.05f + 0.22f * i, clip: "step_grass");

        float firstBlow = -1f, lastBlow = 0f;
        int captain = soldiers.Length - 1;
        // The Captain helps only against many.
        var strikers = Enumerable.Range(0, soldiers.Length).Where(i => soldiers.Length == 1 || i != captain || targets.Count > 5).ToList();
        while (targets.Count > 0)
        {
            // The one over the Friend first, then whoever can be reached soonest.
            var (who, target) = (from i in strikers from u in targets select (i, u))
                .MinBy(p => Arrives(p.i, p.u) + (firstBlow < 0f && p.u != _biter ? 100f : 0f));
            targets.Remove(target);
            float blow = Charge(who, target);
            if (firstBlow < 0f)
            {
                firstBlow = blow;
                Glide((at[who] + target.At) * 0.5f, 0.1f, blow - 0.1f, 6.5f, 12f);
                Do("", SceneAct.Shake, blow + 0.15f);
                CutTo(_undead.Where(u => u != _biter).Select(u => u.At).Append(_player).Append(FriendFalls).ToList(), blow + 0.75f, 20f);
            }
            lastBlow = Mathf.Max(lastBlow, blow);
        }
        if (last != null)
        {
            float way = at[captain].DistanceTo(MarkAt(last, at[captain])) / _scene.SoldierSpeeds[captain];
            free[captain] = Mathf.Max(free[captain], lastBlow + 0.45f - way);
            lastBlow = Charge(captain, last);
            // From higher up and further off with a soldier in front, whose back would fill the picture.
            var stroke = (at[captain] + last.At) * 0.5f;
            bool crowded = at.Where((_, i) => i != captain).Any(p => Mathf.Abs(p.X - stroke.X) < 2.2f && p.Y - stroke.Y is > 0.5f and < 6f);
            Cut(stroke, lastBlow - 0.6f, crowded ? 9f : 6.5f, crowded ? 26f : 12f, 0.3f);
        }

        Do("", SceneAct.EndFightMusic, lastBlow + 0.2f, eases: 3f);
        // Everyone comes together round the Friend for the talk.
        float still = lastBlow + _scene.StrokeSeconds + 0.1f, ends = still;
        ends = Mathf.Max(still + 1.6f, Meet(still + 0.5f));
        // The soldiers may still be on their way as the boys speak.
        for (int i = 0; i < soldiers.Length; i++)
        {
            var written = _scene.SoldierMarks[i];
            // In the mirrored scene the Captain waits on the side he comes from.
            if (Turned && i == captain && at[i].X < FriendFalls.X) written = _scene.CaptainWaits;
            var mark = Placed(written);
            float leaves = i == captain ? free[i] : Mathf.Max(free[i], still + 0.2f * i);
            if (Behind(at[i], mark) is { } clear)
            {
                leaves = Go(soldiers[i], at[i], clear, 1.05f, leaves, clip: "walk");
                at[i] = clear;
            }
            // One who comes past the boys goes round behind them.
            if ((at[i].X - FriendFalls.X) * (mark.X - FriendFalls.X) < 0f)
            {
                var round = new Vector2(Mathf.Lerp(at[i].X, FriendFalls.X, 0.5f), Mathf.Min(FriendFalls.Y, _player.Y) - 1.1f);
                leaves = Go(soldiers[i], at[i], round, 1.05f, leaves, clip: "walk");
                at[i] = round;
                // The boys do not speak while he is right behind them.
                float past = Mathf.Abs(FriendFalls.X - 2.1f - round.X) / Mathf.Max(0.1f, Mathf.Abs(mark.X - round.X)) * round.DistanceTo(mark) / 1.05f;
                ends = Mathf.Max(ends, Mathf.Min(leaves + past, ends + 2f));
            }
            else if (RoundBoys(at[i], mark) is { } bend)
            {
                leaves = Go(soldiers[i], at[i], bend, 1.05f, leaves, clip: "walk");
                at[i] = bend;
            }
            // The one who sees to the Friend steps up to his head from behind him, not over him.
            if (i != 0 && i != captain && (at[i].X - FriendFalls.X) * (mark.X - FriendFalls.X) < 0f)
            {
                var behind = new Vector2(mark.X, FriendFalls.Y - 0.6f);
                leaves = Go(soldiers[i], at[i], behind, 1.05f, leaves, clip: "walk");
                at[i] = behind;
            }
            // The first of them stands between the boys and watches the Player.
            Go(soldiers[i], at[i], mark, 1.05f, leaves, i == 0 ? Player : Friend, "walk");
        }
        // The boys, alive and safe, for the lines that follow.
        Cut((FriendFalls + _player) * 0.5f, ends, 6f + _scene.WiderBack * Mathf.Max(0f, Wider), 12f, 0.08f);
        RescueSeconds = ends + 0.7f;

        float Arrives(int who, Undead target) => free[who] + at[who].DistanceTo(MarkAt(target, at[who])) / _scene.SoldierSpeeds[who];

        float Charge(int who, Undead target)
        {
            var mark = MarkAt(target, at[who]);
            float leaves = free[who];
            if (RoundBoys(at[who], mark) is { } bend)
            {
                leaves = Go(soldiers[who], at[who], bend, _scene.SoldierSpeeds[who], leaves);
                at[who] = bend;
            }
            float there = Go(soldiers[who], at[who], mark, _scene.SoldierSpeeds[who], leaves, target.Id);
            if (!target.Bent) Do(target.Id, SceneAct.Face, Mathf.Max(0.1f, there - 0.5f), toward: soldiers[who]);
            Do(soldiers[who], SceneAct.Slay, Mathf.Max(leaves + 0.1f, there - _scene.StrikesEarly), other: target.Id);
            // The picture of the bite has no voice of its own.
            if (target.Bent) Do("", SceneAct.Sound, there + 0.35f, clip: "death_undead");
            at[who] = mark;
            free[who] = there + _scene.StrokeSeconds;
            return there;
        }
    }

    /// <summary>A point behind a boy who lies on the straight way, so that no soldier runs over him.</summary>
    private Vector2? RoundBoys(Vector2 from, Vector2 to)
    {
        foreach (var boy in new[] { FriendFalls, _player })
        {
            var near = Geometry2D.GetClosestPointToSegment(boy, from, to);
            if (near.DistanceTo(boy) < 0.55f && near.DistanceTo(to) > 0.5f && near.DistanceTo(from) > 0.5f) return boy + new Vector2(0.8f * Mathf.Sign(to.X - from.X), -0.8f);
        }
        return null;
    }

    private Vector2[] _soldiersAt = System.Array.Empty<Vector2>();

    /// <summary>A striking place beside the target, or a little further from the camera, where the soldier stands on nobody and hides neither boy.</summary>
    private Vector2 MarkAt(Undead target, Vector2 from)
    {
        float side = from.X <= target.At.X ? -1f : 1f;
        if (target.Bent) return target.At + new Vector2(side * _scene.BentMark.X, -_scene.BentMark.Y);
        return new[] { new Vector2(side, 0f), new Vector2(side, -0.45f), new Vector2(-side, 0f), new Vector2(-side, -0.45f) }
            .Select((m, i) => (At: target.At + new Vector2(m.X * _scene.Reach, m.Y), Cost: i * 0.4f))
            .MinBy(m => m.Cost + Taken(m.At)).At;

        float Taken(Vector2 mark) => new[] { _player, FriendFalls }.Sum(boy => Lies(mark, boy) ? 4f : Before(mark, boy, 0.9f) && mark.Y - boy.Y < 2.5f ? 3f : 0f)
            + (_soldiersAt.Any(s => s != from && s.DistanceTo(mark) < 0.8f) ? 2f : 0f);
        static bool Lies(Vector2 mark, Vector2 boy) => Mathf.Abs(mark.X - boy.X) < 0.9f && Mathf.Abs(mark.Y - boy.Y) < 0.35f;
    }

    // ---------------------------------------------------------------- Writing moves

    private void Do(StringName actor, SceneAct act, float at = 0f, string toward = "", string other = "", string clip = "", Vector2 facing = default, string then = "",
        float distance = 0f, int endsOn = 0, float eases = 0f) =>
        _step.Add(new PlannedMove(new SceneMove { Actor = actor, Act = act, At = at, Toward = toward, Other = other, Clip = clip, Then = then, Distance = distance, EndsOn = endsOn, Eases = eases }, FriendFalls, facing, 0f));

    private void Stand(StringName actor, Vector2 mark, Vector2 facing, float at = 0f) =>
        _step.Add(new PlannedMove(new SceneMove { Actor = actor, Act = SceneAct.Stand, At = at }, mark, facing, 0f));

    /// <summary>Returns when they get there.</summary>
    private float Go(StringName actor, Vector2 from, Vector2 mark, float speed, float at, string toward = "", string clip = "")
    {
        if (from.DistanceTo(mark) < 0.05f) return at;
        _step.Add(new PlannedMove(new SceneMove { Actor = actor, Act = SceneAct.Go, At = at, Speed = speed, Toward = toward, Clip = clip }, mark, Vector2.Zero, 0f));
        return at + from.DistanceTo(mark) / speed;
    }

    /// <summary>As <see cref="Go"/>, with the face to <paramref name="toward"/> all the way.</summary>
    private float Slide(StringName actor, Vector2 from, Vector2 mark, float speed, float at, string toward, string clip = "")
    {
        if (from.DistanceTo(mark) < 0.05f) return at;
        _step.Add(new PlannedMove(new SceneMove { Actor = actor, Act = SceneAct.Back, At = at, Speed = speed, Toward = toward, Clip = clip }, mark, Vector2.Zero, 0f));
        return at + from.DistanceTo(mark) / speed;
    }

    private void Cut(Vector2 point, float at, float distance, float pitch, float push = 0f, float height = Chest) =>
        _step.Add(new PlannedMove(new SceneMove { Act = SceneAct.Cut, At = at, Distance = distance, Pitch = pitch, PushIn = push }, point, Vector2.Zero, height));

    /// <summary>The camera moves on to this picture over <paramref name="seconds"/>.</summary>
    private void Glide(Vector2 point, float at, float seconds, float distance, float pitch, float height = Chest) =>
        _step.Add(new PlannedMove(new SceneMove { Act = SceneAct.Glide, At = at, Eases = seconds, Distance = distance, Pitch = pitch }, point, Vector2.Zero, height));

    /// <summary>A cut far enough back to hold all of <paramref name="points"/>.</summary>
    private void CutTo(IReadOnlyCollection<Vector2> points, float at, float pitch)
    {
        float left = points.Min(p => p.X), right = points.Max(p => p.X);
        var centre = new Vector2((left + right) * 0.5f, points.Average(p => p.Y));
        // The picture is 0.8 m wide for each metre of distance.
        Cut(centre, at, Mathf.Clamp((right - left + 4f) / 0.8f, 8f, 13f), pitch);
    }
}
