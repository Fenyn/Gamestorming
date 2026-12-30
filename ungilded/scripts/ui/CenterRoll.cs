using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>The roll of a fight, over the board near the middle of the screen. The die, the result and the damage dice play
/// there with no panel behind them, then the result and the damage fly down into their line of the combat log
/// (<see cref="RollFlights"/>). The node covers the roll's own place, so other panels can keep off it.</summary>
public partial class CenterRoll : DiceRollPanel
{
    [Export] public CombatLogPanel Log { get; set; } = null!;
    [Export] public RollFlights Flights { get; set; } = null!;

    /// <summary>The place of a roll: the die, its modifiers and the name under it.</summary>
    [Export] public Vector2 RollSize { get; set; } = new(420, 212);
    /// <summary>From the left edge of that place to where the die comes in.</summary>
    [Export] public float RunIn { get; set; } = 30;
    [Export] public float DiceRoom { get; set; } = 150;

    [ExportGroup("Light")]
    [Export] public float LightRadius { get; set; } = 320;
    [Export] public float LightRise { get; set; } = 0.05f;
    [Export] public float LightSeconds { get; set; } = 1.3f;

    /// <summary>The middle of the roll on the screen.</summary>
    public Vector2 Middle { get; set; }

    /// <summary>The roll is one of several saves against an action, so the one who saves is named under the die.</summary>
    public bool OneOfMany { get; set; }

    /// <summary>A reaction prompt is about this roll: it stays up until the board goes on.</summary>
    public bool Awaiting { get; set; }

    private readonly List<(float Lead, TaskCompletionSource Done)> _landings = new();
    private ColorRect _light = null!;
    private LogSpot? _spot;
    private bool _owes, _gone, _lit;
    private float _restAge, _lightAge = float.MaxValue;

    protected override void BindRow() => _light = GetNode<ColorRect>("%Light");

    protected override bool StaysUp => Awaiting;
    protected override bool RollerLeft(CombatRoll roll) => true;
    protected override float StartX(CombatRoll roll) => GetGlobalRect().Position.X - RunIn;

    /// <summary>The result leaves on its own clock, before the blow lands.</summary>
    protected override void Unpinned() { }

    /// <summary>True while the line of <paramref name="spot"/> waits for its result to touch down.</summary>
    public bool Delivers(LogSpot spot) => _owes && spot.Equals(_spot) || Flights.Carries(spot);

    protected override void Replacing()
    {
        if (Visible && _current != null)
        {
            if (Settled) Launch();
            else PutAway();
        }
        Flights.Hurry();
    }

    protected override void BringUp(bool done)
    {
        (_lit, _lightAge) = (false, float.MaxValue);
        _spot = _last!.Place ??= Log.IsInsideTree() ? Log.Newest : null;
        _owes = false;
        if (done || !AnimationsEnabled) { Visible = false; return; }
        _owes = !_last.Again && _spot != null;
        // A line that came with no hold must not print its result before the die lands.
        if (_owes && _spot!.Line.Roll is { } line && line.Die == _last.Roll.Die && line.Total == _last.Roll.Total) Log.SetHeld(_spot, true);
        _wordAway = _last.Again;
        KeepUp();
    }

    protected override void KeepUp()
    {
        _gone = false;
        _restAge = 0;
        if (_last == null) return;
        Visible = true;
        Place();
    }

    protected override void PutAway()
    {
        Visible = false;
        if (_owes && _spot is { } spot && IsInstanceValid(Log) && Log.IsInsideTree()) Log.Land(spot);
        _owes = false;
    }

    protected override void EndReshow() => PutAway();

    /// <summary>Straight to the finished line in the log.</summary>
    public override void Skip()
    {
        if (Settled || _current == null) return;
        base.Skip();
        if (!Held && !Awaiting) SnapDown();
    }

    public override void _Input(InputEvent input)
    {
        base._Input(input);
        if (Settled && Visible && !Held && !Awaiting && IsSkip(input)) SnapDown();
        else if (Flights.Busy && IsSkip(input)) Flights.Snap();
    }

    private void SnapDown()
    {
        Launch();
        Flights.Snap();
        Visible = false;
    }

    protected override void BuildFade(Tween tween)
    {
        Launch();
        tween.TweenInterval(0.001f);
    }

    /// <summary>Send the result and the damage down to their line. The center is free from here on.</summary>
    private void Launch()
    {
        if (!Visible || _gone) return;
        _gone = true;
        QueueRedraw();
        if (_spot is not { } spot || !IsInstanceValid(spot.Row)) return;
        var word = _wordUp && !_wordAway && _owes ? Piece(_word, _wordX, _wordSize, _tone) : null;
        var number = _numberUp && _number.Length > 0 ? Piece(_number, _numberRest, WordSizes[0], UiColors.Text) : null;
        bool lands = _owes || number != null;
        _owes = false;
        if (lands) Flights.Launch(spot, word, number, Pace * (_last!.Roll.IsSave ? SaveFlight : 1));
    }

    private FlightPiece Piece(string text, float x, int size, Color color) => new(text, GlobalPosition + new Vector2(Size.X / 2 + x, Size.Y / 2 - _die.Lift), size, color);

    public override void _Process(double delta)
    {
        float step = (float)delta / Pace;
        if (_resting) _restAge += step;
        if (_resting && !Held && !StaysUp && _restAge >= HoldSeconds) FadeAway();
        if (Visible)
        {
            _wordAge += step;
            _numberAge += step;
            _wordX = Mathf.MoveToward(_wordX, _wordRest, WordSlide * step);
            Shine(step);
            QueueRedraw();
        }
        for (int i = _landings.Count - 1; i >= 0; i--)
        {
            if (LandsIn > _landings[i].Lead) continue;
            var done = _landings[i].Done;
            _landings.RemoveAt(i);
            done.TrySetResult();
        }
    }

    /// <summary>Seconds until every result is in the log. A roll held up for a tip or a prompt counts as landed, because
    /// what it waits for can need the board.</summary>
    private float LandsIn => Held || Awaiting ? 0 : Visible && _current != null && !_gone ? float.MaxValue : Flights.SecondsLeft;

    public override Task WaitForLandingAsync(float lead = 0, CancellationToken token = default)
    {
        token.ThrowIfCancellationRequested();
        if (LandsIn <= lead) return Task.CompletedTask;
        var done = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _landings.Add((lead, done));
        return done.Task.WaitAsync(token);
    }

    public override void _ExitTree()
    {
        base._ExitTree();
        foreach (var (_, done) in _landings) done.TrySetResult();
        _landings.Clear();
    }

    private void Place()
    {
        Size = RollSize;
        GlobalPosition = ((Middle == Vector2.Zero ? GetViewportRect().GetCenter() : Middle) - RollSize / 2).Round();
        PlaceDice();
    }

    private void PlaceDice()
    {
        float room = Mathf.Max(_room, 1);
        _dice.Position = new Vector2(Size.X / 2 + _numberRest - room / 2, Size.Y / 2 - _die.Lift - DiceRoom / 2).Round();
        _dice.Size = new Vector2(room, DiceRoom);
    }

    /// <summary>A critical total lights the board round the die.</summary>
    private void Shine(float step)
    {
        if (!_lit && _last?.Roll is { HasDie: true, DegreeIndex: DegreeZones.CriticalSuccess } && _die.Visible && _die.SinceTotal >= 0)
            (_lit, _lightAge) = (true, 0);
        else if (_lit) _lightAge += step;
        float glow = _lightAge < LightRise ? _lightAge / LightRise
            : _lightAge < LightSeconds ? Mathf.Pow(1 - (_lightAge - LightRise) / (LightSeconds - LightRise), 1.5f) : 0;
        _light.Visible = glow > 0;
        if (glow <= 0) return;
        _light.Size = Vector2.One * LightRadius * 2;
        _light.Position = (new Vector2(Size.X / 2, Size.Y / 2 - _die.Lift) - _light.Size / 2).Round();
        ((ShaderMaterial)_light.Material).SetShaderParameter("strength", glow);
    }
}
