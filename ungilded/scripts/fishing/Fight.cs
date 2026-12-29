using System;
using System.Collections.Generic;

namespace Ungilded.Fishing;

/// <summary>What a fish of one strength does.</summary>
/// <param name="Line">Metres it runs out with the lure.</param>
/// <param name="Reel">Metres a second it comes in with the bar over it.</param>
/// <param name="Speed">Shares of the track a second it swims, and <paramref name="Calm"/> the seconds it stays in one place.</param>
/// <param name="Stamina">Seconds of reeling that tire it, with a rod of strength 1.</param>
public sealed record PullData(float Line, float Reel, float Speed, float[] Calm, float Stamina);

/// <param name="LineShare">How much of the cast's length is added to the line.</param>
/// <param name="Slack">Metres further out than at the start at which it gets away.</param>
/// <param name="OffSeconds">How long the bar can be off the fish before it gets away.</param>
/// <param name="RunOut">Metres a second the line runs out with the bar off the fish, and <paramref name="Drift"/> over it without reeling.</param>
/// <param name="Lean">Shares of the track a second the bar goes to the left while the line is reeled in.</param>
/// <param name="TiredReel">How many times as fast a tired fish comes in, and <paramref name="TiredSpeed"/> what is left of its speed.</param>
/// <param name="Rest">Shares of its stamina a fish gets back in a second without reeling.</param>
/// <param name="Pulls">From the weakest fish up.</param>
public sealed record FightData(float LineShare, float Slack, float OffSeconds, float RunOut, float Drift, float Lean, float TiredReel, float TiredSpeed, float Rest,
    IReadOnlyList<PullData> Pulls);

public enum FightEnd { None, Landed, Away }

/// <summary>The fight with one hooked fish. It moves along a track, the player keeps a bar over it and reels.</summary>
public sealed class Fight
{
    private const float LeastSwim = 0.18f;
    private readonly FightData _data;
    private readonly PullData _pull;
    private readonly RodData _rod;
    private readonly Random _random;
    private float _to = 0.5f, _calm;

    public Fight(FightData data, int pull, RodData rod, float far, Random random)
    {
        (_data, _rod, _random) = (data, rod, random);
        _pull = data.Pulls[Math.Clamp(pull, 1, data.Pulls.Count) - 1];
        Start = Left = _pull.Line + far * data.LineShare;
        _calm = FishingData.Between(_pull.Calm, random);
    }

    /// <summary>Where the fish and the middle of the bar are on the track, from 0 to 1.</summary>
    public float Fish { get; private set; } = 0.5f;
    public float Bar { get; private set; } = 0.5f;
    public float BarWidth => _rod.BarWidth;
    public bool Over => MathF.Abs(Fish - Bar) <= BarWidth / 2f;

    /// <summary>From 1 to 0, where it is tired.</summary>
    public float Stamina { get; private set; } = 1f;

    /// <summary>Metres of line left, and those at the start.</summary>
    public float Left { get; private set; }
    public float Start { get; }

    /// <summary>Seconds the bar has been off the fish.</summary>
    public float Off { get; private set; }

    /// <param name="steer">From -1, left, to 1.</param>
    public FightEnd Step(float delta, float steer, bool reeled)
    {
        bool tired = Stamina <= 0f;
        Swim(delta, tired);
        float half = BarWidth / 2f;
        Bar = Math.Clamp(Bar + (steer * _rod.BarSpeed - (reeled ? _data.Lean : 0f)) * delta, half, 1f - half);
        Off = Over ? 0f : Off + delta;
        if (Over && reeled)
        {
            Left -= _pull.Reel * (tired ? _data.TiredReel : 1f) * delta;
            Stamina = MathF.Max(0f, Stamina - _rod.Strength / _pull.Stamina * delta);
        }
        else
        {
            Left += (Over ? _data.Drift : _data.RunOut) * delta;
            if (!tired) Stamina = MathF.Min(1f, Stamina + _data.Rest * delta);
        }
        return Left <= 0f ? FightEnd.Landed : Left >= Start + _data.Slack || Off >= _data.OffSeconds ? FightEnd.Away : FightEnd.None;
    }

    private void Swim(float delta, bool tired)
    {
        if ((_calm -= delta) > 0f) return;
        float step = _pull.Speed * (tired ? _data.TiredSpeed : 1f) * delta;
        if (MathF.Abs(_to - Fish) > step)
        {
            Fish += MathF.Sign(_to - Fish) * step;
            return;
        }
        Fish = _to;
        _calm = FishingData.Between(_pull.Calm, _random);
        do _to = 0.06f + 0.88f * _random.NextSingle();
        while (MathF.Abs(_to - Fish) < LeastSwim);
    }
}
