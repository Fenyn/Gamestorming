using System;
using Godot;

namespace Ungilded.Fishing;

public enum FishMood { Swims, Comes, Hooked, Flees }

/// <summary>One fish in the water. It goes to a lure it likes that comes near, and takes it.</summary>
public sealed class ShoalFish
{
    /// <summary>A lure this many times as far as the fish notices one is lost to it.</summary>
    private const float Forgets = 1.4f;

    private readonly ShoalData _shoal;
    private readonly Func<Vector2, bool> _open;
    private readonly Vector2 _home;
    private readonly float _reach;
    private float _left, _beside, _time;

    /// <param name="at">Where its nose is.</param>
    /// <param name="open">True where it can swim.</param>
    public ShoalFish(FishData kind, ShoalData shoal, Vector2 at, Vector2 home, float reach, Func<Vector2, bool> open, Random random)
    {
        (Kind, _shoal, _open, _home, _reach, At) = (kind, shoal, open, home, reach, at);
        // Most are small ones.
        float size = MathF.Pow(random.NextSingle(), 1.4f);
        Length = Mathf.RoundToInt(kind.Length[0] + (kind.Length[1] - kind.Length[0]) * size);
        (Heading, _time, Stays) = (random.NextSingle() * Mathf.Tau, random.NextSingle() * 10f, FishingData.Between(shoal.Stays, random));
    }

    public FishData Kind { get; }

    /// <summary>Centimetres.</summary>
    public int Length { get; }

    /// <summary>Metres its shadow is long.</summary>
    public float Body => _shoal.BodyLength + _shoal.BodyPerMetre * Length / 100f;

    public Vector2 At { get; private set; }

    /// <summary>The way it looks, in radians from +X toward +Z.</summary>
    public float Heading { get; private set; }
    public FishMood Mood { get; private set; }

    /// <summary>Seconds until it swims off by itself.</summary>
    public float Stays { get; private set; }

    /// <summary>True when it likes the lure and is near enough to notice it.</summary>
    public bool Wants(Lure lure) => Mood == FishMood.Swims && Array.IndexOf(lure.Kind.LikedBy, Kind.Id) >= 0 && At.DistanceTo(lure.At) <= Kind.Notice;

    public void Come() => (Mood, _beside) = (FishMood.Comes, 0f);

    public void Leave() => Mood = FishMood.Swims;

    /// <summary>Dart off, away from <paramref name="from"/>.</summary>
    public void Flee(Vector2 from) => (Mood, _left, Heading) = (FishMood.Flees, _shoal.FleeSeconds, At == from ? Heading + Mathf.Pi : (At - from).Angle());

    /// <summary>It is on the hook at <paramref name="at"/> and pulls <paramref name="way"/>.</summary>
    public void Pulled(Vector2 at, Vector2 way, float delta)
    {
        (Mood, At) = (FishMood.Hooked, at);
        Turn(way.Angle(), 9f * delta);
    }

    /// <summary>Swim about, or flee.</summary>
    public void Swim(float delta)
    {
        (_time, Stays) = (_time + delta, Stays - delta);
        if (Mood == FishMood.Flees)
        {
            _left -= delta;
            if (_left > 0f) Move(_shoal.Flee * delta);
            return;
        }
        float way = At.DistanceTo(_home) > _reach ? (_home - At).Angle() : Heading + MathF.Sin(_time * 0.7f) * 0.8f;
        bool shut = !_open(At + Vector2.FromAngle(Heading) * Body);
        if (shut) way = (_home - At).Angle();
        Turn(way, _shoal.Turn * (shut ? 1.5f : 0.6f) * delta);
        Move(_shoal.Swim * delta);
    }

    /// <summary>Go to the lure and stay beside it. True in the moment it takes it.</summary>
    public bool Hunt(Lure lure, float delta)
    {
        float far = At.DistanceTo(lure.At);
        if (far > Kind.Notice * Forgets)
        {
            Leave();
            return false;
        }
        Turn((lure.At - At).Angle(), 5f * delta);
        if (far > _shoal.Takes)
        {
            At = At.MoveToward(lure.At, _shoal.Comes * delta);
            return false;
        }
        return (_beside += delta) >= Kind.Bite;
    }

    private void Turn(float way, float most) => Heading += Mathf.Clamp(Mathf.AngleDifference(Heading, way), -most, most);

    private void Move(float far)
    {
        var next = At + Vector2.FromAngle(Heading) * far;
        if (_open(next)) At = next;
    }
}
