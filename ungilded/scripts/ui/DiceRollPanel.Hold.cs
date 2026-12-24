namespace Ungilded.UI;

/// <summary>Holding the banner up: for a tutorial tip that points at it, and until its blow has landed.</summary>
public partial class DiceRollPanel
{
    private enum HoldKind { None, Paused, Reshown }

    private HoldKind _hold;
    private Pending? _last;

    /// <summary>True keeps the banner on screen: the showing roll stops before its fade, or the last
    /// roll comes back as its settled row. False lets the roll fade, or hides the row again.</summary>
    public void Hold(bool hold)
    {
        if (hold == (_hold != HoldKind.None)) return;
        if (!hold)
        {
            var kind = _hold;
            _hold = HoldKind.None;
            if (kind == HoldKind.Paused) _tween?.Play();
            else if (kind == HoldKind.Reshown && _current == null)
                Visible = false;
            return;
        }
        if (_current != null)
        {
            _hold = HoldKind.Paused;
            _tween?.Pause();
        }
        else if (_last != null)
        {
            _hold = HoldKind.Reshown;
            FillRow(_last.Roll, _last.Damage);
            ShowSettledRow();
            Visible = true;
        }
        else return;
        Modulate = Modulate with { A = 1 };
    }

    private bool _pinned, _resting, _fading;

    /// <summary>True keeps the roll up until the board has played what it led to. False starts its last hold.</summary>
    public bool Pinned
    {
        get => _pinned;
        set
        {
            _pinned = value;
            if (value || _current == null || _phase != Phase.Settled) return;
            _resting = _fading = false;
            _tween?.Kill();
            _tween = NewTween();
            AppendHoldAndFade();
            if (_hold == HoldKind.Paused) _tween.Pause();
        }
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
