using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>The bite: the undead close in at a walk, one fells the Player, and one walks the Friend down and bites him.</summary>
internal sealed partial class OverrunPlan
{
    /// <summary>Seconds later another one may get there and still be the one that strikes the Player in place of the one with one arm.</summary>
    private const float OneArmLast = 5f;

    private static bool Has(SpriteFrames? frames, StringName clip) => frames?.HasAnimation(clip) == true;

    private float Rnd(float least, float most) => least + (most - least) * _rng.NextSingle();

    /// <summary>One of the undead walks to <paramref name="mark"/> at <paramref name="share"/> of its own pace, with its eyes on
    /// <paramref name="toward"/> where that lies ahead. Returns when it is there.</summary>
    private float Walk(Undead one, Vector2 mark, float at, float share, StringName toward, int endsOn = -1)
    {
        float metres = one.At.DistanceTo(mark);
        if (metres < 0.08f) return at;
        bool stood = one.Walked == null;
        at = LeavesOff(one, at);
        float stop = BillboardSpriteAnimator.ClipSeconds(one.Frames, OverrunScene.Stops);
        // Out of its stand it goes the way it came to it.
        if (stop > 0f && (stood || one.Walked == null))
        {
            Do(one.Id, SceneAct.Rewind, at, clip: OverrunScene.Stops);
            at += stop;
        }
        if (endsOn >= 0 && LeadIn(one, metres, share, endsOn) is { } lead)
        {
            var first = one.At + one.At.DirectionTo(mark) * _scene.WalkStartMetres;
            Step(_scene.WalkStartClip, first, at, lead.StartSpeed, lead.StartSpeed, 0, one.Frames!.GetFrameCount(_scene.WalkStartClip) - 1);
            Step("", mark, at + lead.Starts, lead.Speed, one.Pace, _scene.WalkStartTo, endsOn);
            one.At = mark;
            return one.Free = at + lead.Starts + lead.Walks;
        }
        void Step(StringName clip, Vector2 to, float when, float speed, float clipSpeed, int from, int until) => _step.Add(new PlannedMove(new SceneMove
        {
            Actor = one.Id, Act = SceneAct.Back, At = when, Speed = speed, Clip = clip, ClipSpeed = clipSpeed, Eases = 0f, StartsOn = from, EndsOn = until, StaysOn = true,
        }, to, new Vector2(FriendFalls.X >= mark.X ? 1f : -1f, 0f), 0f));
        // It looks where it goes, and turns to the boy again once it stands.
        float across = mark.X - one.At.X, boy = (toward == Player ? _player : _friend).X - mark.X;
        var heading = Mathf.Abs(across) > 0.05f ? new Vector2(Mathf.Sign(across), 0f) : Vector2.Zero;
        // Without a clip for standing it rests on the last picture of its walk.
        bool stays = endsOn >= 0 || !one.Limps && !Has(one.Frames, OverrunScene.Sways);
        one.Walked = new SceneMove
        {
            Actor = one.Id, Act = SceneAct.Back, At = at, Speed = one.Pace * share, Toward = heading == Vector2.Zero ? toward : "", Clip = one.Limps ? "limp" : "", ClipSpeed = one.Pace,
            Eases = _scene.WalkEases, EndsOn = endsOn >= 0 ? endsOn : one.Rest, StaysOn = stays,
        };
        _step.Add(new PlannedMove(one.Walked, mark, heading, 0f));
        if (heading.X * boy < 0f && Mathf.Abs(boy) > 0.3f) Do(one.Id, SceneAct.Face, at + new WalkPace(metres, one.Pace * share, _scene.WalkEases).Seconds + stop + 0.1f, toward: toward);
        one.At = mark;
        one.Free = at + new WalkPace(metres, one.Pace * share, _scene.WalkEases).Seconds;
        if (stop <= 0f || endsOn >= 0) return one.Free;
        (one.Walked.Then, one.Walked.StaysOn) = (OverrunScene.Stops, false);
        one.Free += stop;
        if (Has(one.Frames, OverrunScene.Sways))
        {
            Do(one.Id, SceneAct.Pose, one.Free, clip: OverrunScene.Sways);
            one.Stood = _step[^1];
        }
        return one.Free;
    }

    /// <summary>The time nearest to <paramref name="at"/> at which it can start something without a jump: its sway is then on the picture of it
    /// standing. Over a short stop it does not sway, and goes on from the last picture of its walk.</summary>
    private float LeavesOff(Undead one, float at)
    {
        float sway = BillboardSpriteAnimator.ClipSeconds(one.Frames, OverrunScene.Sways);
        if (one.First < 0f) one.First = at;
        else if (sway > 0f)
        {
            float stop = at - one.Free;
            if (one.Walked != null && stop < sway * 0.5f)
            {
                (one.Walked.StaysOn, one.Walked.Then) = (true, "");
                if (one.Stood is { } stood) _step.Remove(stood);
                return at;
            }
            at = one.Free + sway * Mathf.Max(1f, Mathf.Round(stop / sway));
        }
        one.Walked = null;
        return at;
    }

    /// <summary>Each sways from the start, out of step with the others, and is back on its first picture when it first moves.</summary>
    private void Sway()
    {
        foreach (var one in _undead.Where(u => Has(u.Frames, OverrunScene.Sways) && !(_bitten && u == _biter)))
        {
            int pictures = one.Frames!.GetFrameCount(OverrunScene.Sways);
            float sway = BillboardSpriteAnimator.ClipSeconds(one.Frames, OverrunScene.Sways), each = sway / pictures;
            int from = one.First < 0f ? _rng.Next(pictures) : Mathf.FloorToInt(Mathf.PosMod(each - one.First, sway) / each) % pictures;
            Do(one.Body, SceneAct.Pose, clip: OverrunScene.Sways, endsOn: from);
        }
    }

    /// <summary>The share of its pace that takes it to <paramref name="mark"/> in about <paramref name="seconds"/>, no faster than a hurried walk.</summary>
    /// <summary>Seconds of a clip that leads into another, with a frame for its last picture.</summary>
    private static float LeadSeconds(SpriteFrames? frames, StringName clip) => BillboardSpriteAnimator.ClipSeconds(frames, clip) is > 0f and var seconds ? seconds + 0.034f : 0f;

    private static float Hurry(Undead one, Vector2 mark, float seconds, float most = 1.5f) =>
        Mathf.Clamp(one.At.DistanceTo(mark) / (one.Pace * Mathf.Max(0.1f, seconds)), 0.9f, most);

    /// <summary>A walk that starts with the clip from its stand into the walk, for a way on which the steps after it keep near enough to the ground.</summary>
    private (float Starts, float StartSpeed, float Walks, float Speed)? LeadIn(Undead one, float metres, float share, int endsOn)
    {
        float starts = LeadSeconds(one.Frames, _scene.WalkStartClip), rest = metres - _scene.WalkStartMetres;
        if (starts <= 0f || rest <= 0.1f || EnemyWalk(one) is not { } walk) return null;
        float loop = BillboardSpriteAnimator.ClipSeconds(one.Frames, walk);
        float steps = Mathf.PosMod(BillboardSpriteAnimator.ClipSeconds(one.Frames, walk, endsOn) - BillboardSpriteAnimator.ClipSeconds(one.Frames, walk, _scene.WalkStartTo), loop);
        steps = WalkPace.Steps(rest / one.Pace, steps, loop);
        float seconds = steps / Mathf.Clamp(share, 0.9f, 1.5f);
        return rest / (steps * one.Pace) is > 0.45f and < 1.4f ? (starts, _scene.WalkStartMetres / starts, seconds, rest / seconds) : null;
    }

    private static StringName? EnemyWalk(Undead one) => Has(one.Frames, "walk") ? "walk" : null;

    /// <summary>Seconds from leaving off its sway to <paramref name="mark"/>.</summary>
    private float WalkTakes(Undead one, Vector2 mark, float share, int endsOn = -1)
    {
        float metres = one.At.DistanceTo(mark);
        if (endsOn >= 0 && LeadIn(one, metres, share, endsOn) is { } lead) return BillboardSpriteAnimator.ClipSeconds(one.Frames, OverrunScene.Stops) + lead.Starts + lead.Walks;
        return metres < 0.08f ? 0f : BillboardSpriteAnimator.ClipSeconds(one.Frames, OverrunScene.Stops) + new WalkPace(metres, one.Pace * share, _scene.WalkEases).Seconds;
    }

    private void WriteBite(bool playerFell)
    {
        _step = Bite;
        if (_biter == null) return;
        float ready = 0f, blow = 0f;
        // The strike the fight stopped in plays to its end.
        float struck = _bitten ? BillboardSpriteAnimator.ClipSeconds(_biter.Frames, OverrunScene.Strikes) - BillboardSpriteAnimator.ClipSeconds(_biter.Frames, OverrunScene.Strikes, _scene.StrikeLandsOn) : 0f;
        if (_bitten) Do(_biter!.Id, SceneAct.Pose, clip: OverrunScene.Strikes, endsOn: _scene.StrikeLandsOn);
        if (_friendFell) Do(Friend, SceneAct.Rise, 0.25f);
        var from = _biter.At;
        var grip = FriendFalls + new Vector2(_side * PairGap, 0f);
        // The one with one arm has no blow of its own, so it strikes only when the others are far off.
        float off = Off(FriendFalls, _side), backs = playerFell ? 0f : ClearBack(off, Mathf.Min(BacksFor(FriendFalls, _side), Overlaps ? _scene.PlayerBacksOnBite : _scene.PlayerBacksMost));
        var stops = _player + new Vector2(off * backs, 0f);
        _biter.At = grip;
        var striker = playerFell ? null : _undead.Where(u => u != _biter).MinBy(u => StrikesFrom(u, stops, off).Cost + (u.Limps || !Has(u.Frames, OverrunScene.Strikes) ? OneArmLast : 0f));
        _biter.At = from;
        if (striker != null)
        {
            // The Player looks to the Friend and backs off, and another one comes from behind and strikes the Player down.
            Do(Player, SceneAct.Face, 0.1f, facing: new Vector2(-off, 0f), eases: 0.15f);
            // A turn that is still going on would end the walk.
            float stands = 0.35f;
            if (backs > 0.1f)
            {
                _step.Add(new PlannedMove(new SceneMove { Actor = Player, Act = SceneAct.Back, At = stands, Speed = _scene.PlayerBackSpeed, Eases = 0.2f }, stops, new Vector2(-off, 0f), 0f));
                stands += new WalkPace(backs, _scene.PlayerBackSpeed, 0.2f).Seconds;
                _player = stops;
            }
            _biter.At = grip;
            var mark = StrikesFrom(striker, _player, off).Mark;
            _biter.At = from;
            // It strikes as the Player stops.
            float strikes = Mathf.Max(Overlaps ? _scene.BlowOnBite : _joins ? _scene.BlowSoon : _scene.BlowAt, stands) - _scene.StrikeLandsAt, stopped = BillboardSpriteAnimator.ClipSeconds(striker.Frames, OverrunScene.Stops);
            float share = Hurry(striker, mark, strikes - 0.45f - 2f * stopped, 1.8f);
            blow = PlayerFalls(striker, Walk(striker, mark, Mathf.Max(0.1f, strikes - stopped - WalkTakes(striker, mark, share)), share, Player), -off, strikes);
        }
        // Whoever stands between the camera and either boy comes round to the side.
        _biter.At = grip;
        foreach (var one in _undead.Where(u => u != _biter && u != striker && InTheWay(u.At)).ToList())
        {
            var clear = Aside(one);
            if (Overlaps && clear == one.At) clear = SlipsAside(one);
            // One that covers only the Player goes once the Player is down, not across the blow.
            bool later = !Overlaps && !playerFell && !OnTheRun(one.At);
            float there = Walk(one, clear, later ? blow + 0.5f : Overlaps ? 0f : Rnd(0.1f, 0.3f), Hurry(one, clear, Overlaps ? 0.5f : 1.8f, Overlaps ? 1.9f : 1.5f), Nearer(one));
            if (!later && !Overlaps) ready = Mathf.Max(ready, there - 0.3f);
        }
        foreach (var one in _undead.Where(u => u != _biter && u != striker && u.Free <= 0f).ToList())
            if (BesideHeads(one) is { } clear) Walk(one, clear, Overlaps ? 0f : Rnd(0.1f, 0.3f), Hurry(one, clear, Overlaps ? 0.5f : 1.8f, Overlaps ? 1.9f : 1.5f), Nearer(one));
        _biter.At = from;
        // It walks up while the Friend backs off, and both stop together. Where its way leads before the Player, it waits for the blow.
        int ends = _paired ? _scene.BiterEndsOn : -1;
        bool crosses = !Overlaps && !playerFell && Enumerable.Range(0, 9).Any(i => Before(from.Lerp(grip, i / 8f), _player, 0.9f));
        float earliest = crosses ? blow + 0.1f : 0.1f;
        if (_joins) ready = Mathf.Min(ready, _scene.WaitsMost);
        earliest = Mathf.Max(earliest, struck);
        // Hit already, he does not wait to see the Player go down.
        float free = _friendFell ? _scene.FriendUpAt + BackTakes : Overlaps ? 0.1f + BackTakes : _bitten ? Mathf.Max(0.1f + BackTakes, blow + 0.15f) : blow + _scene.SeesFor + BackTakes;
        ready = Mathf.Max(ready, Mathf.Max(free, earliest + WalkTakes(_biter, grip, 1.5f, ends)));
        float pace = Hurry(_biter, grip, Mathf.Min(2f, ready - earliest - 0.6f));
        Walk(_biter, grip, Mathf.Max(earliest, ready - WalkTakes(_biter, grip, pace, ends)), pace, Friend, ends);
        ready = BacksOff(ready, blow);

        GD.Print($"[Overrun] {(Overlaps ? "bitten" : "other")}: blow {blow:0.00}, both together {ready:0.00}, teeth {ready + _scene.RunBitesAt:0.00}; Friend {BackTakes:0.00} s back, biter {from.DistanceTo(grip):0.00} m from {earliest:0.00}");
        var away = new Vector2(-_side, 0f);
        var middle = FriendFalls - away * FriendAt;
        // One move in, from the Player going down to the teeth.
        float closes = Mathf.Min(blow + 0.35f, ready - 0.5f);
        if (_joins) closes = Mathf.Max(closes, _scene.JoinSeconds);
        if (_paired && _scene.HasRun) Glide(middle + away * 0.15f, closes, ready + _scene.RunBitesAt - closes, Overlaps ? _scene.BiteDistance : 4.4f, 10f);
        else if (_paired) Glide(middle + away * 0.2f, closes, ready - closes, 6.5f, 12f);
        float hand = ToFriend;
        float seen = !_paired ? Lean(ready) + 0.7f : _scene.HasRun ? Run(ready, middle, away) : Grabs(ready) + 0.7f;
        // The Player reaches for the Friend, so nobody stands within an arm's length on that side.
        foreach (var one in _undead.Where(u => u != _biter && (u.At.X - _player.X) * hand is > 0f and < ArmsLength && Mathf.Abs(u.At.Y - _player.Y) < 0.7f).ToList())
        {
            var clear = new Vector2(_player.X + hand * ArmsLength, one.At.Y);
            if (_clear(one.At, clear)) Walk(one, clear, Mathf.Max(one.Free + 0.3f, seen - 2f), 0.9f, Player);
        }
        PlayerSees(seen, hand, striker);
        Gather(seen + 0.6f);
        foreach (var one in _undead.Where(u => u != _biter && u.Free <= 0f)) Shuffle(one, Closer(one), seen + 0.6f);
        Sway();
    }

    /// <summary>The fight stopped on the bite itself: the Friend is bitten as the Player goes down, and nothing waits.</summary>
    private bool Overlaps => _bitten && _joins && _paired && _scene.HasRun;

    /// <summary>The nearest place out of the way for one that has no good one: it may go any way but through somebody.</summary>
    private Vector2 SlipsAside(Undead one)
    {
        var best = one.At;
        float least = float.MaxValue;
        for (float dx = -4f; dx <= 4f; dx += 0.25f)
            for (float dz = -3f; dz <= 1f; dz += 0.25f)
            {
                var to = one.At + new Vector2(dx, dz);
                if (to.DistanceTo(one.At) >= least || InTheWay(to) || !_clear(one.At, to)) continue;
                if (_undead.Where(u => u != one).Select(u => u.At).Append(_player).Append(_friend).Append(FriendFalls)
                    .Any(o => Geometry2D.GetClosestPointToSegment(o, one.At, to).DistanceTo(o) < Mathf.Min(0.5f, one.At.DistanceTo(o) - 0.05f))) continue;
                least = to.DistanceTo(one.At);
                best = to;
            }
        return best;
    }

    /// <summary>For one behind the two in the bite, the nearest place where its head does not show beside theirs.</summary>
    private Vector2? BesideHeads(Undead one)
    {
        float left = Mathf.Min(FriendFalls.X, _biter!.At.X) - _scene.HeadRoom, right = Mathf.Max(FriendFalls.X, _biter.At.X) + _scene.HeadRoom;
        bool Shows(Vector2 at) => at.X > left && at.X < right && FriendFalls.Y - at.Y is > 0.25f and < 3f;
        if (!Shows(one.At)) return null;
        Vector2? best = null;
        float least = 1.25f;
        for (float dx = -1.2f; dx <= 1.2f; dx += 0.1f)
            for (float dz = -0.4f; dz <= 0.4f; dz += 0.2f)
            {
                var to = one.At + new Vector2(dx, dz);
                float way = to.DistanceTo(one.At);
                if (way >= least || Shows(to) || InTheWay(to) || !_clear(one.At, to) || !Ahead(one, to) || _undead.Any(u => u != one && u.At.DistanceTo(to) < 0.8f)) continue;
                (least, best) = (way, to);
            }
        return best;
    }

    /// <summary>As much of <paramref name="metres"/> back as the ground and the undead leave the Player.</summary>
    private float ClearBack(float off, float metres)
    {
        for (; metres > 0.1f; metres -= 0.1f)
        {
            var to = _player + new Vector2(off * metres, 0f);
            if (_clear(_player, to + new Vector2(off * 0.3f, 0f)) && _undead.All(u => Geometry2D.GetClosestPointToSegment(u.At, _player, to).DistanceTo(u.At) > 0.6f && !Before(u.At, to, 0.45f))) return metres;
        }
        return 0f;
    }

    /// <summary>1 where the Friend lies on the Player's right at the end of the bite, -1 on the left.</summary>
    private float ToFriend => FriendFalls.X - (_paired ? _side * (FallAt - FriendAt) : 0f) >= _player.X ? 1f : -1f;

    /// <summary>The blow that fells the Player, not before <paramref name="least"/>. Returns when it lands.</summary>
    private float PlayerFalls(Undead striker, float at, float ahead, float least)
    {
        var mark = striker.At;
        // It has stood and swayed since it got there, if it was early.
        at = Mathf.Max(at, least);
        float blow;
        if (Has(striker.Frames, OverrunScene.Strikes))
        {
            // It has only just stopped, so it still stands on the first picture of its sway, where the strike starts.
            if (striker.First < 0f) striker.First = at;
            striker.Walked = null;
            Do(striker.Id, SceneAct.Pose, at, clip: OverrunScene.Strikes, then: Has(striker.Frames, OverrunScene.Sways) ? OverrunScene.Sways : "");
            blow = at + _scene.StrikeLandsAt;
            striker.Free = at + BillboardSpriteAnimator.ClipSeconds(striker.Frames, OverrunScene.Strikes);
        }
        else blow = Walk(striker, mark.Lerp(_player, 0.45f), at, 1.4f, Player);
        // The Player falls the way the face was, with the head to where the Friend will lie, and stays so.
        Do(Player, SceneAct.Face, blow - 0.05f, facing: new Vector2(ahead, 0f));
        var falls = _player + new Vector2(ahead * _scene.PlayerFallsOver, 0f);
        if (_clear(_player, falls)) _player = falls;
        bool drawn = Has(PlayerFrames, OverrunScene.Falls);
        _step.Add(new PlannedMove(new SceneMove { Actor = Player, Act = SceneAct.Hurt, At = blow, Other = striker.Id, Clip = drawn ? OverrunScene.Falls : "" }, _player, Vector2.Zero, 0f));
        Do("", SceneAct.Sound, blow, clip: "hit_bludgeoning");
        if (!drawn) Do(Player, SceneAct.Lie, blow + _scene.KnockSeconds);
        Do("", SceneAct.Sound, blow + (drawn ? 0.6f * BillboardSpriteAnimator.ClipSeconds(PlayerFrames, OverrunScene.Falls) : _scene.KnockSeconds), clip: "step_grass");
        return blow;
    }

    private bool BackStarts => _paired && Has(FriendFrames, _scene.BackStartClip) && _friend.DistanceTo(FriendFalls) > _scene.BackStartMetres + 0.1f;

    private WalkPace BackPace
    {
        get
        {
            // Slowly on a short way, and as fast as he can step backwards on a longer one.
            float metres = Mathf.Max(0.01f, _friend.DistanceTo(FriendFalls) - (BackStarts ? _scene.BackStartMetres : 0f));
            return new(metres, Mathf.Clamp(metres / (Overlaps ? _scene.FriendBacksIn : 0.75f), _scene.BackSpeed, _scene.BackFastest), BackStarts ? 0f : 0.2f);
        }
    }

    /// <summary>Seconds the Friend takes to back off.</summary>
    private float BackTakes => _friend.DistanceTo(FriendFalls) < 0.05f ? 0f
        : BackPace.Seconds + (BackStarts ? LeadSeconds(FriendFrames, _scene.BackStartClip) : 0f);

    /// <summary>The Friend sees the Player go down at <paramref name="blow"/>, turns to the one that comes for him and backs off, until
    /// <paramref name="ends"/>. Returns when he stands.</summary>
    private float BacksOff(float ends, float blow)
    {
        float backs = ends - BackTakes;
        // To the side only: from the side view to his back and round again would be a jump each way.
        float to = _player.X - _friend.X;
        bool looks = blow > 0f && !_bitten && !_friendFell;
        if (looks && Mathf.Abs(to) > 0.3f) Do(Friend, SceneAct.Face, Mathf.Max(0.3f, blow - 0.6f), facing: new Vector2(Mathf.Sign(to), 0f), eases: 0.25f);
        Do(Friend, SceneAct.Face, Mathf.Max(0.05f, Mathf.Min(looks ? blow + 0.2f : 0f, backs - 0.3f)), toward: _paired ? "" : _biter!.Id, facing: new Vector2(_side, 0f), eases: 0.2f);
        if (_friend.DistanceTo(FriendFalls) >= 0.05f)
        {
            if (_paired)
            {
                var pace = BackPace;
                float leads = ends - pace.Seconds - backs;
                if (BackStarts)
                    _step.Add(new PlannedMove(new SceneMove { Actor = Friend, Act = SceneAct.Back, At = backs, Speed = _scene.BackStartMetres / leads, Clip = _scene.BackStartClip,
                        ClipSpeed = _scene.BackStartMetres / leads, StartsOn = 0, EndsOn = FriendFrames!.GetFrameCount(_scene.BackStartClip) - 1, Eases = 0f },
                        _friend + _friend.DirectionTo(FriendFalls) * _scene.BackStartMetres, new Vector2(_side, 0f), 0f));
                _step.Add(new PlannedMove(new SceneMove { Actor = Friend, Act = SceneAct.Back, At = ends - pace.Seconds, Speed = pace.Speed, Clip = _scene.BackClip,
                    ClipSpeed = _scene.BackClipSpeed, EndsOn = _scene.BackEndsOn, Eases = pace.Ease, StartsOn = BackStarts ? 0 : -1 }, FriendFalls, new Vector2(_side, 0f), 0f));
            }
            else Go(Friend, _friend, FriendFalls, _scene.BackSpeed, backs);
        }
        if (_paired) Do(Friend, SceneAct.Pull, backs, distance: _scene.FiguresPull, eases: Mathf.Max(0.05f, ends - backs));
        Do(Friend, SceneAct.Face, ends + 0.02f, facing: new Vector2(_paired ? _side : -_side, 0f));
        return ends + 0.05f;
    }

    /// <summary>The bite in one clip. Returns when the picture may go to the Player.</summary>
    private float Run(float at, Vector2 middle, Vector2 away)
    {
        float Beat(float seconds) => at + seconds;
        float end = Beat(BillboardSpriteAnimator.ClipSeconds(_scene.Pair!.Definition!.Frames, _scene.PairRun));
        Do(Pair, SceneAct.TakeLantern, at - 0.12f, other: Friend);
        Stand(Pair, middle, away, at);
        Do(Pair, SceneAct.Pose, at, clip: _scene.PairRun);
        Do(Friend, SceneAct.Hide, at);
        Do(_biter!.Id, SceneAct.Hide, at);
        // The camera is close.
        Do("", SceneAct.Shake, Beat(_scene.RunBitesAt), distance: 0.04f);
        Do("", SceneAct.Sound, Beat(_scene.RunBitesAt), clip: "hit_piercing");
        Do(Pair, SceneAct.DropLantern, Beat(_scene.RunOpensAt), distance: _scene.RunLanternRolls);
        Do("", SceneAct.Sound, Beat(_scene.RunKneelsAt), clip: "step_grass");
        FriendFalls = middle + away * _scene.RunFallAt;
        // The camera stays close from the teeth on, and gives him room as he tears loose.
        float loose = _scene.RunFreeAt - 0.15f;
        Glide(middle + away * (_scene.RunFallAt * 0.75f), Beat(loose), _scene.RunLiesAt - loose, 5.4f, 19f, 0.55f);
        // The last picture has him on the ground as he lies alone, so he is there just before the undead goes on without him.
        float over = end;
        FriendFalls += new Vector2(0f, 0.01f);
        Stand(Friend, FriendFalls, away, over);
        Do(Friend, SceneAct.TakeLantern, over, other: Pair);
        Do(Friend, SceneAct.Pose, over, clip: "lie_bitten");
        Stand(Pair, middle + away * _scene.RunLoomMiddle, away, over);
        Do(Pair, SceneAct.Pose, over, clip: _scene.PairLoom);
        Do(Pair, SceneAct.TakeLantern, over + 0.01f, other: _biter.Id);
        _biter.Id = Pair;
        _biter.At = middle + away * _scene.RunLoomAt;
        _biter.Bent = true;
        // Away from it while it still bends down.
        float seen = Mathf.Min(Beat(_scene.RunLiesAt + _scene.LiesFor), end + 0.4f);
        return seen;
    }

    /// <summary>The bite in several clips of both. Returns when the Friend falls.</summary>
    private float Grabs(float at)
    {
        var frames = _scene.Pair!.Definition!.Frames;
        var away = new Vector2(-_side, 0f);
        var middle = FriendFalls - away * _scene.PairFriendAt;
        float Long(StringName clip) => BillboardSpriteAnimator.ClipSeconds(frames, clip);
        float snap = at + _scene.PairSnapAt;
        float tear = at + Long(_scene.PairLunge) + Long(_scene.PairGnaw) * _scene.PairGnaws;
        float end = tear + Long(_scene.PairTear), risen = end + Long(_scene.PairRise);
        Do(Pair, SceneAct.TakeLantern, at - 0.12f, other: Friend);
        Stand(Pair, middle, away, at);
        Do(Pair, SceneAct.Pose, at, clip: _scene.PairLunge, then: _scene.PairGnaw);
        Do(Friend, SceneAct.Hide, at);
        Do(_biter!.Id, SceneAct.Hide, at);
        Cut(middle + away * 0.15f, snap - _scene.PairCloserBefore, 4.2f, 9f, 0.15f);
        Do("", SceneAct.Shake, snap);
        Do("", SceneAct.Sound, snap, clip: "hit_piercing");
        Do(Pair, SceneAct.Pose, tear, clip: _scene.PairTear);
        FriendFalls = middle + away * _scene.PairFallAt;
        Cut(middle + away * (_scene.PairFallAt * 0.75f), tear + _scene.PairLooseAt, 6f, 12f, 0.15f);
        Do(Pair, SceneAct.Pose, end, clip: _scene.PairRise);
        // The undead is alone in the picture now: as empty-handed as its own sprite.
        Do(Pair, SceneAct.TakeLantern, end, other: _biter.Id);
        _biter.At = middle + away * _scene.PairBiterAt;
        float bends = Long(_scene.PairStoop);
        if (bends <= 0f)
        {
            Do(Pair, SceneAct.Hide, risen);
            Stand(_biter.Id, _biter.At, away, risen);
        }
        // His legs cover its feet.
        else FriendFalls += new Vector2(0f, 0.04f);
        Stand(Friend, FriendFalls, away, end);
        Do(Friend, SceneAct.DropLantern, end + 0.04f, distance: _scene.LanternRolls);
        float fallen = BillboardSpriteAnimator.ClipSeconds(FriendFrames, "fall");
        if (fallen > 0f) Do(Friend, SceneAct.Pose, end, clip: "fall");
        else
        {
            Do(Friend, SceneAct.Hurt, end);
            fallen = 0.35f;
            Do(Friend, SceneAct.Lie, end + fallen);
        }
        float still = Mathf.Max(end + fallen, risen);
        if (bends <= 0f) return still;
        Do(Pair, SceneAct.Pose, still, clip: _scene.PairStoop, then: _scene.PairLoom);
        _biter.Id = Pair;
        _biter.At = middle + away * _scene.PairLoomAt;
        _biter.Bent = true;
        return still + bends * 0.6f;
    }

    /// <summary>The Player on the ground reaches for the Friend.</summary>
    private void PlayerSees(float at, float hand, Undead? striker)
    {
        // The lying Player already has the head to that side.
        if (striker == null) Do(Player, SceneAct.Face, at, facing: new Vector2(hand, 0f));
        // An undead between the Player and the camera is left out at the side.
        var before = _undead.Where(u => u != striker && u != _biter && u.At.Y > _player.Y + 0.4f && Mathf.Abs(u.At.X - _player.X) < 3f).ToList();
        float aside = before.Count > 0 ? -0.6f * Mathf.Sign(before.Average(u => u.At.X) - _player.X) : 0f;
        // The one that bit the Friend stands nearer to the camera, and the view leaves it out as far as the hand stays in it.
        if (_biter!.At.Y > _player.Y + 0.4f && (_biter.At.X - _player.X) * hand is > 0f and < 3f) aside = -0.2f * hand;
        else if (aside * hand < 0f) aside = 0f;
        // Over the head of the one that bit him, where it stands before the Player.
        float over = _biter.At.Y - _player.Y;
        bool covers = Before(_biter.At, _player, 1.2f) && over < 2.5f;
        // The swing may hang between them: the view goes over its seat, or under it when he lies close to it.
        var seat = _scene.SwingAt - _player;
        float pitch = Mathf.Abs(seat.X) > 1.3f || seat.Y is < 0f or > 2.5f ? 30f : seat.Y > 0.5f ? 45f : 4f;
        if (covers) pitch = Mathf.Clamp(Mathf.RadToDeg(Mathf.Atan2(1.2f, over)) + 4f, 30f, 62f);
        Cut(_player + new Vector2(aside, 0f), at, 4.1f, pitch, 0.1f, Low);
        Do(Player, SceneAct.Pose, at + 0.05f, clip: "reach_out");
        // "No!" comes with the arm out.
        BiteSeconds = at + _scene.CallsAfter;
    }

    /// <summary>Those far off close in on the Player, so that the soldiers find them all together.</summary>
    private void Gather(float by)
    {
        foreach (var one in _undead.Where(u => u != _biter && u.At.DistanceTo(_player) > _scene.GatherWithin).OrderBy(u => u.At.DistanceTo(_player)))
        {
            var best = one.At;
            float least = float.MaxValue;
            for (float dx = -_scene.GatherWithin; dx <= _scene.GatherWithin; dx += 0.3f)
                for (float dz = -_scene.GatherWithin; dz <= 0.3f; dz += 0.3f)
                {
                    var to = _player + new Vector2(dx, dz);
                    float way = to.DistanceTo(one.At);
                    if (way >= least || to.DistanceTo(_player) is < 1.3f || to.DistanceTo(_player) > _scene.GatherWithin || Hides(to) || !_clear(one.At, to) || !Ahead(one, to)) continue;
                    if (_undead.Any(u => u != one && u.At.DistanceTo(to) < 0.95f) || Enumerable.Range(1, 3).Any(i => Hides(one.At.Lerp(to, i * 0.25f)))) continue;
                    least = way;
                    best = to;
                }
            Shuffle(one, best, by);
        }
    }

    /// <summary>A little closer to the nearer boy.</summary>
    private Vector2 Closer(Undead one)
    {
        var boy = Nearer(one) == Friend ? FriendFalls : _player;
        float way = Mathf.Min(0.6f, one.At.DistanceTo(boy) - 1.6f);
        var mark = one.At + one.At.DirectionTo(boy) * way;
        return way < 0.1f || Hides(mark) || !_clear(one.At, mark) || !Ahead(one, mark) || _undead.Any(u => u != one && u.At.DistanceTo(mark) < 0.8f) ? one.At : mark;
    }

    /// <summary>To <paramref name="mark"/> by <paramref name="by"/> in short walks with stops between, each at a pace of its own.</summary>
    private void Shuffle(Undead one, Vector2 mark, float by)
    {
        var from = one.At;
        float metres = from.DistanceTo(mark), at = one.Free > 0f ? one.Free + Rnd(0.2f, 0.6f) : Rnd(0.15f, 1.2f);
        int legs = one.Limps ? 1 : Mathf.Clamp(Mathf.RoundToInt(metres / 0.8f), 1, 3);
        float stop = Rnd(0.25f, 0.7f);
        float share = Mathf.Clamp(metres / (one.Pace * Mathf.Max(0.5f, by - at - stop * (legs - 1) - legs * _scene.WalkEases)), Rnd(0.65f, 0.9f), one.Limps ? 1.2f : 1.5f);
        for (int i = 1; i <= legs; i++) at = Walk(one, from.Lerp(mark, (float)i / legs), at, share, Nearer(one)) + stop;
    }
}
