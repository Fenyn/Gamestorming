using System;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>The roll panel of a fight, played inside the combat log. The row the roll belongs to opens to a tray, the die
/// and the damage dice roll in it, and it closes on the row's finished line. It takes its place from the log every frame.
/// A result with nothing to roll opens no tray.</summary>
public partial class RollTray : DiceRollPanel
{
    [Export] public CombatLogPanel Log { get; set; } = null!;

    /// <summary>The open tray, border line included, and how fast it opens.</summary>
    [Export] public float TrayHeight { get; set; } = 112;
    [Export] public float OpenSeconds { get; set; } = 0.13f;
    [Export] public Color Fill { get; set; }
    [Export] public Color LineInk { get; set; }

    /// <summary>The longest an open tray waits for the next save of its action.</summary>
    [Export] public float WaitSeconds { get; set; } = 2.5f;

    /// <summary>The gap between the result and the damage.</summary>
    [Export] public float WordGap { get; set; } = 14;
    [Export] public float WordSlide { get; set; } = 1200;

    [ExportGroup("Light")]
    [Export] public float LightRadius { get; set; } = 280;
    [Export] public float LightRise { get; set; } = 0.05f;
    [Export] public float LightSeconds { get; set; } = 1.3f;

    /// <summary>Whether another save of the action in this row is still to roll.</summary>
    public Func<CombatLogEntryView, bool>? MoreToCome { get; set; }

    /// <summary>How far the tray has closed, 0 to 1.</summary>
    public float Closing => _closing;

    private Control _glow = null!;
    private ColorRect _light = null!;
    private float _content, _closing, _closeFrom, _lightAge = float.MaxValue, _waited;
    private bool _lit, _alone;
    private LogSpot? _spot;
    private Rect2 _place;

    protected override void BindRow()
    {
        _glow = GetNode<Control>("%Glow");
        _light = GetNode<ColorRect>("%Light");
    }

    protected override bool StaysUp
        => base.StaysUp || Visible && _waited < WaitSeconds && Log.TrayRow is { } row && MoreToCome?.Invoke(row) == true;

    // The die comes in at the left for both sides, and its modifiers stand left of it.
    protected override bool RollerLeft(CombatRoll roll) => true;
    protected override float StartX(CombatRoll roll) => GetGlobalRect().Position.X;

    /// <summary>The tray closes when the board has played the roll and the hold is over.</summary>
    protected override void Unpinned() { }

    protected override void BringUp(bool done)
    {
        (_lit, _lightAge) = (false, float.MaxValue);
        if (done || !AnimationsEnabled) PutAway();
        else KeepUp();
    }

    protected override void KeepUp()
    {
        (_closing, _waited) = (0, 0);
        if (_last == null || !Log.IsInsideTree()) return;
        if ((_last.Place ??= Log.Newest) is not { } spot || !IsInstanceValid(spot.Row)) return;
        if (Visible && _spot == spot && Log.TrayRow == spot.Row) return;
        // The next roll of one action: the finished line takes its row, and the tray grows back under it.
        bool same = Visible && Log.TrayRow == spot.Row;
        float over = same ? spot.Row.OpenHeight : 0;
        Log.OpenTray(spot, same ? _content : spot.Row.DrawnLine);
        _content = same ? Mathf.Max(spot.Row.DrawnLine, _content - spot.Row.OpenHeight + over) : spot.Row.DrawnLine;
        _spot = spot;
        Visible = true;
        Place();
    }

    protected override void PutAway()
    {
        Visible = false;
        _spot = null;
        if (IsInstanceValid(Log) && Log.IsInsideTree() && Log.TrayRow != null) Log.CloseTray();
    }

    protected override void EndReshow() => FadeAway();

    /// <summary>To the finished line in the log.</summary>
    public override void Skip()
    {
        if (Settled || _current == null) return;
        base.Skip();
        if (!Held) PutAway();
    }

    protected override void BuildFade(Tween tween)
    {
        _closeFrom = _content;
        tween.TweenMethod(Callable.From<float>(closed => _closing = closed), 0f, 1f, FadeSeconds);
    }

    protected override void BuildShort()
    {
        if (_current is not { DiceDone: false }) { AfterResult(); return; }
        _tween = NewTween();
        SetResultAlpha(0);
        _tween.TweenInterval(OpenSeconds);
        _tween.TweenCallback(Callable.From(() => SetResultAlpha(1)));
        _tween.TweenInterval(ShortStepSeconds);
        _tween.TweenCallback(Callable.From(AfterResult));
    }

    public override void _Process(double delta)
    {
        float step = (float)delta / Pace;
        if (_resting) _waited += step;
        if (_resting && !Held && !StaysUp) FadeAway();
        if (!Visible) return;
        if (Log.TrayRow == null) { PutAway(); return; }
        _wordAge += step;
        _numberAge += step;
        _wordX = Mathf.MoveToward(_wordX, _wordRest, WordSlide * step);
        float open = TrayHeight - PadTop - PadBottom, line = Log.TrayRow.DrawnLine;
        _content = _closing > 0 ? Mathf.Lerp(_closeFrom, Log.TrayRow.RestHeight, Ease(_closing))
            : Mathf.MoveToward(_content, open, (open - line) / OpenSeconds * step);
        Place();
        Shine(step);
        QueueRedraw();
    }

    private static float Ease(float t) => t * t * (3 - 2 * t);

    /// <summary>From the text of the row to the tray's edges. Its top line lies on the rule over the row.</summary>
    private float PadTop => Log.TrayRow!.OpenHeight > 0 ? 0 : Log.RuleRise;
    private float PadBottom => Log.TrayLast ? Log.BottomGap : Log.RowGap - Log.RuleRise;

    private void Place()
    {
        Log.SizeTray(_content, _closing);
        _place = Log.TrayPlace;
        var inside = Log.InsideRect;
        float top = Mathf.Round(_place.Position.Y - PadTop);
        // Alone in the log, the tray fills it, and the log's border is its top line.
        _alone = top > inside.Position.Y && top - inside.Position.Y <= Log.BottomGap;
        if (_alone) top = inside.Position.Y;
        GlobalPosition = new Vector2(inside.Position.X, top);
        Size = new Vector2(inside.Size.X, Mathf.Round(_place.End.Y + PadBottom) - top);
        // Scrolled out of the log, the roll goes on unseen.
        Modulate = Modulate with { A = top >= inside.Position.Y - 1 && top + Size.Y <= inside.End.Y + 1 ? 1 : 0 };
        _dice.Position = new Vector2(Size.X / 2 + _numberRest - _room / 2, Size.Y / 2 - TrayHeight / 2);
        _dice.Size = new Vector2(_room, TrayHeight);
    }

    /// <summary>A critical total lights the log round the die.</summary>
    private void Shine(float step)
    {
        if (!_lit && _last?.Roll is { HasDie: true, DegreeIndex: DegreeZones.CriticalSuccess } && _die.Visible && _die.SinceTotal >= 0)
            (_lit, _lightAge) = (true, 0);
        else if (_lit) _lightAge += step;
        float glow = Glow;
        _glow.Visible = glow > 0;
        if (glow <= 0) return;
        var log = Log.InsideRect;
        (_glow.GlobalPosition, _glow.Size) = (log.Position, log.Size);
        _light.Size = Vector2.One * LightRadius * 2;
        _light.GlobalPosition = (GlobalPosition + Size / 2 - _light.Size / 2).Round();
        ((ShaderMaterial)_light.Material).SetShaderParameter("strength", glow);
    }

    private float Glow => _lightAge < LightRise ? _lightAge / LightRise
        : _lightAge < LightSeconds ? Mathf.Pow(1 - (_lightAge - LightRise) / (LightSeconds - LightRise), 1.5f) : 0;
}
