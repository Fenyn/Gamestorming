namespace Ungilded.UI;

/// <summary>Holding the banner up: for a tutorial tip that points at it, and until its blow has landed.</summary>
public partial class DiceRollPanel
{
    private enum HoldKind { None, Paused, Reshown }

    private HoldKind _hold;
    protected Pending? _last;

    /// <summary>True keeps the banner on screen: the showing roll stops before its fade, or the last
    /// roll comes back as its settled row. False lets the roll fade, or hides the row again.</summary>
    public void Hold(bool hold)
    {
        if (hold == (_hold != HoldKind.None)) return;
        if (!hold)
        {
            var kind = _hold;
            _hold = HoldKind.None;
            if (kind == HoldKind.Paused && _tween == null && _resting && !StaysUp) FadeAway();
            else if (kind == HoldKind.Paused) _tween?.Play();
            else if (kind == HoldKind.Reshown && _current == null)
                EndReshow();
            return;
        }
        if (_current != null)
        {
            _hold = HoldKind.Paused;
            if (_fading)
            {
                _tween?.Kill();
                _tween = null;
                (_fading, _resting) = (false, true);
            }
            else _tween?.Pause();
        }
        else if (_last != null)
        {
            _hold = HoldKind.Reshown;
            FillRow(_last.Roll, _last.Damage);
            ShowSettledRow();
        }
        else return;
        KeepUp();
    }

    /// <summary>A roll that came back for a hold goes again.</summary>
    protected virtual void EndReshow() => PutAway();

    protected bool _pinned, _resting, _fading;

    /// <summary>True keeps the roll up until the board has played what it led to. False starts its last hold.</summary>
    public bool Pinned
    {
        get => _pinned;
        set
        {
            _pinned = value;
            if (value || _current == null || _phase != Phase.Settled) return;
            Unpinned();
        }
    }

    /// <summary>The board has played the roll: hold once more, then fade.</summary>
    protected virtual void Unpinned()
    {
        _resting = _fading = false;
        _tween?.Kill();
        _tween = NewTween();
        AppendHoldAndFade();
        if (_hold == HoldKind.Paused) _tween.Pause();
    }

    /// <summary>Fade a settled roll now: the board has moved on to something the roll did not cause.</summary>
    public void Release()
    {
        _pinned = false;
        if (_current != null && _phase == Phase.Settled && _hold == HoldKind.None) FadeAway();
    }

    /// <summary>Make way for a panel that covers the roll. A roll the board still plays stays.</summary>
    public void Yield()
    {
        if (!_pinned && !_fading) Release();
    }

    public bool Held => _hold != HoldKind.None;
}
