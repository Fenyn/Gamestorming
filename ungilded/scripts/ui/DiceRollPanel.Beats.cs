using Godot;

namespace Ungilded.UI;

/// <summary>The beats on one stored tween. A roll with a die plays <see cref="RollDie"/>, which makes way for the result.
/// A result with no die fills the row in two short steps. Then the damage dice roll, when there are any. The presenter
/// goes on once the damage is up; the hold and the fade play during the next board effect.</summary>
public partial class DiceRollPanel
{
    /// <summary>A result with no die: the label, then the outcome with the damage, take one step each.</summary>
    [Export] public float ShortStepSeconds { get; set; } = 0.1f;
    /// <summary>How long the settled row stays before fading.</summary>
    [Export] public float HoldSeconds { get; set; } = 1.1f;
    [Export] public float FadeSeconds { get; set; } = 0.2f;
    /// <summary>How long a roll with no board event of its own stays before the board goes on.</summary>
    [Export] public float QueuedSaveSeconds { get; set; } = 0.6f;

    private void BuildDie(CombatRoll roll)
    {
        _tween = NewTween();
        Audio.SoundBoard.Instance?.Play("dice");
        var sum = _modifiers.Of(roll);
        _die.Begin(roll, RollModifiers.Joins(sum));
        SetResultAlpha(0);
        _modifiers.Begin(sum, _die, RollerLeft(roll));
        _tween.TweenMethod(Callable.From<float>(time =>
        {
            _die.ShowAt(time, GetGlobalRect(), StartX(roll));
            _modifiers.Follow();
            SetResultAlpha(_die.Leaving);
        }), 0f, _die.Seconds, _die.Seconds);
        _tween.TweenCallback(Callable.From(() =>
        {
            ClearDie();
            AfterResult();
        }));
    }

    /// <summary>The roller stands on the left, except that a save is rolled by its target.</summary>
    protected virtual bool RollerLeft(CombatRoll roll) => !(roll.IsSave && _to.Visible);

    /// <summary>Where on screen the die comes in.</summary>
    protected virtual float StartX(CombatRoll roll) => (RollerLeft(roll) ? _from : _to).GetGlobalRect().GetCenter().X;

    private void RollDamageDice(Pending roll)
    {
        // The dice belong to the one who acts, also when the target rolled a save.
        _dice.Begin(roll.Damage!, roll.Roll.Card.From?.Enemy ?? roll.Roll.EnemyRoll != roll.Roll.IsSave);
        Audio.SoundBoard.Instance?.Play("dice_damage");
        _tween = NewTween();
        _tween.TweenMethod(Callable.From<float>(time =>
        {
            _dice.ShowAt(time);
            SetDamageAlpha(_dice.Leaving);
        }), 0f, _dice.Seconds, _dice.Seconds);
        _tween.TweenCallback(Callable.From(() =>
        {
            _dice.Clear();
            roll.DiceDone = true;
            ShowSettledRow();
            Settle();
        }));
    }

    protected virtual void BuildShort()
    {
        var tween = _tween = NewTween();
        SetResultAlpha(0);
        tween.TweenProperty(_label, "modulate:a", 1f, ShortStepSeconds);
        tween.TweenCallback(Callable.From(() =>
        {
            _outcome.PivotOffset = _outcome.Size * 0.5f;
            _outcome.Scale = Vector2.One * 0.7f;
        }));
        tween.TweenProperty(_outcome, "modulate:a", 1f, ShortStepSeconds);
        if (_current is { DiceDone: true }) tween.Parallel().TweenProperty(_damage, "modulate:a", 1f, ShortStepSeconds);
        tween.Parallel().TweenProperty(_outcome, "scale", Vector2.One, ShortStepSeconds)
            .SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
        tween.TweenCallback(Callable.From(AfterResult));
    }

    private void AppendHoldAndFade()
    {
        _tween!.TweenInterval(HoldSeconds);
        _tween.TweenCallback(Callable.From(EndHold));
    }

    private void EndHold()
    {
        _tween = null;
        if (StaysUp) _resting = true;
        else FadeAway();
    }

    /// <summary>True keeps the row up past its hold.</summary>
    protected virtual bool StaysUp => _pinned;

    protected void FadeAway()
    {
        _resting = false;
        _fading = true;
        _tween?.Kill();
        _tween = NewTween();
        BuildFade(_tween);
        _tween.TweenCallback(Callable.From(Finish));
        if (_hold == HoldKind.Paused) _tween.Pause();
    }

    protected virtual void BuildFade(Tween tween) => tween.TweenProperty(this, "modulate:a", 0f, FadeSeconds);

    private void Finish()
    {
        if (_hold == HoldKind.Paused) _hold = HoldKind.Reshown;
        _current = null;
        _phase = Phase.Idle;
        _fading = false;
        ResultShowing = false;
        PutAway();
        _tween = null;
    }
}
