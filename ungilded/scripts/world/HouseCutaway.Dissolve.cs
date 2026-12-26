using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The cut under <see cref="Dissolves"/>. It takes the same floors off, and lets them go and come back in dots.</summary>
public partial class HouseCutaway
{
    /// <summary>Seconds one spot of a floor takes to go, and to come back.</summary>
    [Export] public float FadeSeconds { get; set; } = 0.3f;
    [Export] public float ReturnSeconds { get; set; } = 0.45f;

    /// <summary>A party that is this many metres on in one frame was put there, and the houses are as they should be at once.</summary>
    private const float Jump = 2f, SettleSeconds = 0.25f, GrainSeconds = 0.5f;

    private readonly HouseSkins _skins = new();
    private IReadOnlyList<OverheadPiece>? _overhead;
    private Vector3? _leader;
    private float _turnLeft, _turnsTo;
    private float _settles = SettleSeconds;
    private bool _setUp;
    private Node3D? _grains;
    private float _grainsLeft;

    /// <summary>The pieces that fade by themselves when somebody is behind them. Until it has them, the houses switch as without
    /// <see cref="Dissolves"/>.</summary>
    public void Share(IReadOnlyList<OverheadPiece> overhead)
    {
        if (_setUp && !overhead.SequenceEqual(_overhead!)) GD.PushWarning($"[Houses] {GetPath()} was set up before its overhead pieces changed.");
        _overhead = overhead;
    }

    /// <summary>Where the party is, for the way the dots spread. <paramref name="atOnce"/>: nothing may still run when the picture is back.</summary>
    /// <param name="turnLeft">Radians the camera has still to turn. What will be in the way then goes as the turn begins.</param>
    public void SetParty(Vector3 leader, bool atOnce, float turnLeft)
    {
        _turnLeft = turnLeft;
        if (atOnce || _leader is not { } was || was.DistanceTo(leader) > Jump) _settles = SettleSeconds;
        _leader = leader;
    }

    private void Dissolve(Camera3D camera, float delta)
    {
        if (!_setUp)
        {
            _setUp = true;
            foreach (var house in Houses) house.SetUp(_skins, _overhead!, FadeSeconds, ReturnSeconds);
            _grains = _skins.Grains(Houses.SelectMany(house => house.Dressed()), Houses.SelectMany(house => house.Shaded()));
            _grainsLeft = GrainSeconds;
            AddChild(_grains);
            _grains.GlobalPosition = camera.GlobalPosition - camera.GlobalBasis.Z * 5f;
        }
        else if (_grains != null && (_grainsLeft -= delta) <= 0f)
        {
            _grains.QueueFree();
            _grains = null;
        }
        bool atOnce = _settles > 0f;
        _settles -= delta;
        var from = _leader ?? camera.GlobalPosition - camera.GlobalBasis.Z * camera.GlobalPosition.Y;
        var back = camera.GlobalBasis.Z;
        float turnsTo = Mathf.Atan2(back.X, back.Z) + _turnLeft;
        bool changed = _changed || back.AngleTo(_worked) >= Mathf.DegToRad(TurnDegrees) || Mathf.Abs(Mathf.AngleDifference(turnsTo, _turnsTo)) >= Mathf.DegToRad(TurnDegrees);
        if (changed)
        {
            (_changed, _worked, _turnsTo) = (false, back, turnsTo);
            var ways = Mathf.Abs(_turnLeft) < 0.01f ? new[] { back } : new[] { back, back.Rotated(Vector3.Up, _turnLeft * 0.5f), back.Rotated(Vector3.Up, _turnLeft) };
            var points = KeptClear();
            foreach (var house in Houses.Where(h => !h.Hangs && !_held.Contains(h))) house.Want(Cutting ? ways.Min(way => Allowed(house, points, way)) : float.PositiveInfinity, from, atOnce);
        }
        foreach (var house in Houses.Where(h => !h.Hangs)) changed |= house.Step(delta, from);
        foreach (var thing in Houses.Where(h => h.Hangs))
        {
            if (changed) thing.Hang(from, atOnce);
            thing.Step(delta, from);
        }
        StepCircles(camera, delta);
    }
}
