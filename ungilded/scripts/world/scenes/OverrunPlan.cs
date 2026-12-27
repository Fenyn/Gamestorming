using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;

namespace Ungilded.World;

/// <summary>A move and its place on the map: metres east and south, and metres over the floor.</summary>
internal readonly record struct PlannedMove(SceneMove Move, Vector2 Mark, Vector2 Facing, float Lift);

/// <summary>Writes the steps of an <see cref="OverrunScene"/> from the places the fight left everyone in.</summary>
internal sealed partial class OverrunPlan
{
    private const string Player = "player", Friend = "friend", Pair = "pair";

    /// <summary>Metres over the floor of the point a cut looks at, and between two bodies side by side.</summary>
    private const float Chest = 0.75f, Low = 0.35f, Beside = 0.8f, ArmsLength = 1.6f;

    private sealed class Undead
    {
        /// <summary>Who acts for it now, and its own figure.</summary>
        public required StringName Id { get; set; }
        public required StringName Body { get; init; }
        public Vector2 At { get; set; }
        public Vector2 Facing { get; init; }
        public bool Limps { get; init; }
        public string Art { get; init; } = "";
        public SpriteFrames? Frames { get; init; }

        /// <summary>Metres a second its walk was drawn for, and the picture of it nearest to standing.</summary>
        public float Pace { get; init; } = 1f;
        public int Rest { get; init; }

        /// <summary>Seconds into the step at which it has got where it goes.</summary>
        public float Free { get; set; }

        /// <summary>When it first leaves off swaying, and the walk it has stood since.</summary>
        public float First { get; set; } = -1f;
        public SceneMove? Walked { get; set; }
        public PlannedMove? Stood { get; set; }

        /// <summary>Bent over the Friend in the picture of the bite, which it keeps to its end.</summary>
        public bool Bent { get; set; }
    }

    private readonly OverrunScene _scene;
    private readonly Func<Vector2, Vector2, bool> _clear;
    private readonly List<Undead> _undead = new();
    private readonly Undead? _biter;
    private readonly bool _paired;

    /// <summary>How the fight stopped: on the hit of the biter's strike, with the Friend on the ground, and whether the camera comes from its picture.</summary>
    private readonly bool _bitten, _friendFell, _joins;
    private Vector2 _player, _friend;
    private List<PlannedMove> _step;

    /// <summary>1 with the biter on the Friend's right on the screen, -1 on his left.</summary>
    private float _side = 1f;

    public List<PlannedMove> Open { get; } = new();
    public List<PlannedMove> Bite { get; } = new();
    public List<PlannedMove> Rescue { get; } = new();
    public float BiteSeconds { get; private set; }
    public float RescueSeconds { get; private set; }

    /// <summary>The pictures of the two, for the length of their clips.</summary>
    private SpriteFrames? FriendFrames { get; }
    private SpriteFrames? PlayerFrames { get; }
    private readonly Random _rng;

    /// <summary>Where the Friend is bitten and falls.</summary>
    public Vector2 FriendFalls { get; private set; }

    public OverrunPlan(OverrunScene scene, WaveFightEnd end, Func<Vector2, Vector2, bool> clear, SpriteFrames? friend, SpriteFrames? player)
    {
        _scene = scene;
        _clear = clear;
        _step = Open;
        _player = At(end.Player);
        _friend = At(end.Friend);
        var free = new Queue<FieldFigure>(scene.Pool);
        bool limper = scene.OneArmed != null;
        for (int i = 0; i < end.Standing.Count; i++)
        {
            var body = end.Standing[i];
            bool limps = limper && body.Art == WaveFights.OneArmedArt;
            if (!limps && free.Count == 0) break;
            var figure = limps ? scene.OneArmed! : free.Dequeue();
            if (limps) limper = false;
            if (!limps) OverrunScene.Dress(figure, body.Art);
            var art = figure.Definition;
            _undead.Add(new Undead
            {
                Id = figure.ActorId, Body = figure.ActorId, At = At(body), Facing = new Vector2(body.FaceX, body.FaceZ), Limps = limps, Art = body.Art, Frames = art?.Frames,
                Pace = limps ? 0.35f : art is { EaseMoveSpeed: > 0f } ? art.EaseMoveSpeed : 1f, Rest = scene.RestPictures.TryGetValue(body.Art, out int rest) ? rest : 0,
            });
        }
        bool Fits(Undead one) => scene.Pair?.Definition != null && (scene.PairBody.Length > 0 ? one.Art == scene.PairBody : !one.Limps);
        _biter = end.Attacker >= 0 && end.Attacker < _undead.Count ? _undead[end.Attacker] : null;
        // The picture of the bite shows one body, so the one who wears it bites.
        if (_biter == null || !Fits(_biter)) _biter = _undead.Where(Fits).MinBy(u => u.At.DistanceTo(_friend)) ?? _biter ?? _undead.MinBy(u => u.At.DistanceTo(_friend));
        _paired = _biter != null && Fits(_biter);
        _bitten = end.Bitten && end.Attacker >= 0 && end.Attacker < _undead.Count && _biter == _undead[end.Attacker] && Has(_biter.Frames, OverrunScene.Strikes);
        (_friendFell, _joins) = (end.FriendFell, end.View != null);
        FriendFrames = friend;
        PlayerFrames = player;
        // The same end of a fight always gives the same scene.
        _rng = new Random((int)(end.Standing.Sum(b => b.X * 7f + b.Z * 13f) * 10f));
        FriendFalls = _friend;
        if (_biter != null) (FriendFalls, _side) = PlaceForBite(_biter, end);
        WriteOpen(end);
        WriteBite(end.PlayerFell);
        WriteRescue();
    }

    private static Vector2 At(FightBody body) => new(body.X, body.Z);

    // ---------------------------------------------------------------- The bite

    /// <summary>The nearest place behind the Friend where the two of them can be seen, and the side the undead comes from.</summary>
    private (Vector2 At, float Side) PlaceForBite(Undead biter, WaveFightEnd end)
    {
        var open = _scene.Open;
        var start = _friend.Clamp(open.Position, open.End);
        float side = biter.At.X >= _friend.X ? 1f : -1f;
        (Vector2, float) best = (start, side);
        float least = float.MaxValue;
        for (float dx = -2.5f; dx <= 2.5f; dx += 0.25f)
            for (float dz = -1.5f; dz <= 1.5f; dz += 0.25f)
            {
                var at = start + new Vector2(dx, dz);
                if (!open.HasPoint(at) || !_clear(_friend, at) || !_clear(at, at - new Vector2(side * (FallAt - FriendAt), 0f))) continue;
                var grip = at + new Vector2(side * PairGap, 0f);
                float walk = at.DistanceTo(_friend);
                float cost = (Overlaps ? 6f : 3f) * walk + 1.5f * Mathf.Abs(dz) + 25f * WrongWay(walk) + 6f * Mathf.Max(0f, 0.3f + dx * side) + (Overlaps ? 6f : 0.5f) * grip.DistanceTo(biter.At) + (dx * side > 0f ? 8f + 10f * dx * side : 0f)
                    + (end.PlayerFell ? 0f : 3f * BacksFor(at, side)) + Crowds(at, grip, _player, 10f) + (Before(grip, _player, 1.7f) ? 12f : 0f) + 25f * Mathf.Max(0f, (grip.X - biter.At.X) * side) + _undead.Where(u => u != biter).Sum(u => Crowds(at, grip, u.At, Overlaps ? 1f : 6f));
                if (cost >= least) continue;
                least = cost;
                best = (at, side);
            }
        return best;
    }

    /// <summary>Metres by which a way back of <paramref name="walk"/> misses one that he can go with his feet still on the ground.</summary>
    private float WrongWay(float walk)
    {
        if (!Has(FriendFrames, _scene.BackStartClip)) return Mathf.Max(0f, 0.4f - walk);
        // It starts on the first picture of the clip and ends on the one the bite goes on from.
        float loop = BillboardSpriteAnimator.ClipSeconds(FriendFrames, _scene.BackClip) * _scene.BackClipSpeed;
        float ends = (_scene.BackEndsOn + 0.5f) / Mathf.Max(1, FriendFrames!.GetFrameCount(_scene.BackClip)) * loop;
        ends += _scene.BackStartMetres;
        float whole = ends + loop * Mathf.Max(0f, Mathf.Round((walk - ends) / loop));
        return Mathf.Max(0f, Mathf.Abs(walk - whole) - 0.08f);
    }

    private float BiterAt => _scene.HasRun ? _scene.RunBiterAt : _scene.PairBiterAt;
    private float FriendAt => _scene.HasRun ? _scene.RunFriendAt : _scene.PairFriendAt;
    private float FallAt => _scene.HasRun ? _scene.RunFallAt : _scene.PairFallAt;
    private float PairGap => FriendAt - BiterAt;

    /// <summary>Metres past either end of the way the Friend goes in the bite at which the two do not hide the Player on the ground.</summary>
    private const float PastFall = 2.2f, PastGrip = 1.5f;

    /// <summary>1 where the Player is on the right of the way the Friend goes from <paramref name="bitten"/>, -1 on the left. The Player
    /// watches him, so a blow from behind fells the Player the other way.</summary>
    private float Off(Vector2 bitten, float side) => _player.X >= bitten.X - side * (FallAt - FriendAt) * 0.5f ? 1f : -1f;

    /// <summary>How far the Player has to back off before that blow, so that the two do not hide the Player afterwards.</summary>
    private float BacksFor(Vector2 bitten, float side)
    {
        float off = Off(bitten, side), least = off == side ? bitten.X + side * PastGrip : bitten.X - side * (FallAt - FriendAt + PastFall);
        return Mathf.Max(0f, (least - _player.X) * off + _scene.PlayerFallsOver);
    }

    /// <summary>What it costs that someone stands on top of the two, or between them and the camera.</summary>
    private static float Crowds(Vector2 at, Vector2 grip, Vector2 other, float cost)
    {
        var off = other - (at + grip) * 0.5f;
        if (Mathf.Abs(off.X) > 1.5f) return 0f;
        return Mathf.Abs(off.Y) < 0.6f ? cost : off.Y > 0f ? cost * 0.5f * Mathf.Max(0f, 1f - off.Y / 4f) : 0f;
    }

    private void WriteOpen(WaveFightEnd end)
    {
        Stand(Friend, _friend, Facing(end.Friend));
        Stand(Player, _player, Facing(end.Player));
        if (end.PlayerFell) Do(Player, SceneAct.Lie);
        if (_friendFell) Do(Friend, SceneAct.Lie);
        foreach (var one in _undead) Stand(one.Id, one.At, one.Facing != Vector2.Zero ? one.Facing : _friend - one.At);
        if (_bitten) Do(_biter!.Id, SceneAct.Pose, clip: OverrunScene.Strikes, endsOn: _scene.StrikeLandsOn);
        var seen = new List<Vector2> { _friend, _player, FriendFalls };
        if (_biter != null) seen.Add(_biter.At);
        if (!end.PlayerFell) seen.Add(_player + new Vector2(Off(FriendFalls, _side) * (BacksFor(FriendFalls, _side) + 0.6f), 0f));
        CutTo(seen, 0f, 18f);
    }

    private static Vector2 Facing(FightBody body) => body is { FaceX: 0f, FaceZ: 0f } ? Vector2.Right : new Vector2(body.FaceX, body.FaceZ);

    private bool Hides(Vector2 at)
    {
        return Before(at, FriendFalls - new Vector2(_side * 0.5f, 0f), 3.1f) || Before(at, _player, 1.9f) || Mathf.Abs(at.X - FriendFalls.X) < 2f && Mathf.Abs(at.Y - FriendFalls.Y) < 0.6f;
    }

    /// <summary>Whether someone at <paramref name="at"/> stands between the camera and the boy.</summary>
    private static bool Before(Vector2 at, Vector2 boy, float half) => Mathf.Abs(at.X - boy.X) < half && at.Y - boy.Y is > 0.25f and < 5f;

    /// <summary>Whether someone at <paramref name="at"/> stands on the way of the bite, or covers it or the Player in the close views.</summary>
    private bool InTheWay(Vector2 at) => OnTheRun(at) || Before(at, _player, 0.95f);

    private bool OnTheRun(Vector2 at)
    {
        var run = FriendFalls - new Vector2(_side * 0.5f, 0f);
        return Before(at, run, at.Y - run.Y > 1.5f ? 2.6f : 1.7f) || Mathf.Abs(at.X - run.X) < 1.7f && Mathf.Abs(at.Y - run.Y) < 0.5f;
    }

    /// <summary>Whether it can walk to <paramref name="to"/> as it is drawn, from the side: not mostly towards or away from the camera, past nobody
    /// too close, and neither through the Player nor round behind.</summary>
    private bool Ahead(Undead one, Vector2 to)
    {
        var way = to - one.At;
        if (Mathf.Abs(way.X) < 0.5f * Mathf.Abs(way.Y)) return false;
        if ((one.At.X - _player.X) * (to.X - _player.X) < 0f)
        {
            float there = Mathf.Lerp(one.At.Y, to.Y, (_player.X - one.At.X) / way.X);
            if (Mathf.Abs(there - _player.Y) < 1.6f) return false;
        }
        // Nor across the view of one of them.
        foreach (var seen in new[] { _player, _friend, FriendFalls })
            for (int i = 1; i <= 4; i++)
                if (one.At.Lerp(to, i * 0.25f) is var p && Before(p, seen, 0.9f) && Mathf.Abs(p.X - seen.X) < Mathf.Abs(one.At.X - seen.X) - 0.01f) return false;
        return !_undead.Where(u => u != one).Select(u => (u.At, Room: 0.6f)).Append((_player, 0.6f)).Append((FriendFalls, 0.6f))
            .Any(o => Geometry2D.GetClosestPointToSegment(o.Item1, one.At, to).DistanceTo(o.Item1) < Mathf.Min(o.Item2, one.At.DistanceTo(o.Item1) - 0.05f));
    }

    /// <summary>The nearest place where <paramref name="one"/> is out of the way, best without turning round. Without one it stays.</summary>
    private Vector2 Aside(Undead one)
    {
        var best = one.At;
        float least = float.MaxValue;
        for (float dx = -5f; dx <= 5f; dx += 0.25f)
            for (float dz = -5f; dz <= 2f; dz += 0.25f)
            {
                var at = one.At + new Vector2(dx, dz);
                float cost = new Vector2(dx, dz).Length() + (dx * one.Facing.X < 0f ? 1f : 0f) + (Hides(at) ? 0.5f : 0f);
                if (cost >= least || InTheWay(at) || !_scene.Open.Grow(1f).HasPoint(at) || !_clear(one.At, at) || !Ahead(one, at)) continue;
                if (at.DistanceTo(_player) < 1f || _undead.Any(u => u != one && u.At.DistanceTo(at) < 0.8f)) continue;
                least = cost;
                best = at;
            }
        return best;
    }

    /// <summary>The bite with their own sprites: it leans in, takes hold and bites. Returns when the Friend falls.</summary>
    private float Lean(float at)
    {
        var from = _biter!.At;
        var hold = FriendFalls + new Vector2(_side * 0.63f, 0.08f);
        var teeth = FriendFalls + new Vector2(_side * 0.45f, 0.1f);
        var middle = FriendFalls + new Vector2(_side * 0.4f, 0f);
        Cut(middle, at, 6.2f, 14f, 0.35f);
        Do(Friend, SceneAct.Face, at, facing: new Vector2(-_side, 0f));
        Go(_biter.Id, from, hold, _scene.SlideSpeed, at + 0.35f, Friend);
        Do(Friend, SceneAct.Hurt, at + 0.55f);
        Do(Friend, SceneAct.DropLantern, at + 0.7f);
        Cut(middle, at + 1f, 4.6f, 12f, 0.3f);
        Go(_biter.Id, hold, teeth, _scene.SlideSpeed, at + 1.3f, Friend);
        Do(_biter.Id, SceneAct.Bite, at + 1.45f, other: Friend);
        _biter.At = teeth;
        return at + 1.45f + _scene.FallSeconds;
    }

    /// <summary>Where <paramref name="one"/> can strike the Player at <paramref name="player"/>, from where it stands or a step or two forward, and what
    /// that costs. Best on the side <paramref name="off"/>, behind the Player's back.</summary>
    private (Vector2 Mark, float Cost) StrikesFrom(Undead one, Vector2 player, float off)
    {
        var stands = one.At - player;
        var best = (one.At, 20f + stands.Length());
        var taken = _undead.Where(u => u != one).Select(u => u.At).Append(FriendFalls).ToArray();
        if (stands.Length() < 1.2f && stands.Y < 0.3f) Try(one.At);
        foreach (float side in new[] { -1f, 1f })
            for (float x = 0.6f; x <= 1.1f; x += 0.15f)
                for (float z = -0.75f; z <= 0.1f; z += 0.25f)
                {
                    var mark = player + new Vector2(side * x, z);
                    if ((mark.X - one.At.X) * side < 0f && _clear(one.At, mark) && Ahead(one, mark)) Try(mark);
                }
        return best;

        void Try(Vector2 mark)
        {
            var from = mark - player;
            // Right behind the Player it strikes the way it looks. On the side the Player falls to it stands further back than the fall.
            float side = Mathf.Abs(from.X) < 0.4f ? one.Facing.X * off < 0f ? 0.3f : 1f : Mathf.Sign(from.X) == off ? 0f : from.Y > -0.45f ? 3f : 1.5f;
            float cost = one.At.DistanceTo(mark) + side + 3f * Mathf.Max(0f, 0.8f - taken.Min(t => t.DistanceTo(mark)));
            if (cost < best.Item2) best = (mark, cost);
        }
    }

    private StringName Nearer(Undead one) => one.At.DistanceTo(FriendFalls) < one.At.DistanceTo(_player) ? Friend : Player;
}
