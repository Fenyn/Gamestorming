using Godot;

namespace Ungilded.Combat;

/// <summary>Hit, dodge, lunge and death juice. Each animated property has one tween handle (see the
/// TWEEN OWNERSHIP note on <see cref="UnitVisual3D"/>).</summary>
public partial class UnitVisual3D
{
    /// <summary>Seconds into and out of the hit flash, and the shield flash.</summary>
    [Export] public Vector2 HitFlashSeconds { get; set; } = new(0.05f, 0.18f);
    [Export] public Vector2 ShieldFlashSeconds { get; set; } = new(0.1f, 0.25f);

    /// <summary>Metres the hurt shake swings the sprite, and seconds per swing.</summary>
    [Export] public float HurtShakeMetres { get; set; } = 0.05f;
    [Export] public float HurtShakeStepSeconds { get; set; } = 0.05f;

    /// <summary>Metres the dodge leans away, and seconds out and back.</summary>
    [Export] public float DodgeLeanMetres { get; set; } = 0.12f;
    [Export] public Vector2 DodgeLeanSeconds { get; set; } = new(0.07f, 0.11f);

    /// <summary>Direction a creature's death erosion moves on screen (x right, y down): down, so the
    /// back goes first and the rising dust leaves into empty air instead of crossing the body.</summary>
    [Export] public Vector2 DeathSweep { get; set; } = Vector2.Down;

    /// <summary>Metres the eroding sprite moves on alternate frames, so the torches re-render its
    /// shadow; small enough that no pixel moves on screen.</summary>
    [Export] public float ShadowNudgeMetres { get; set; } = 0.0001f;

    private Tween? _erosionTween;
    private Tween? _struckTween;

    private float _pace = 1f;

    /// <summary>Stretch the hit, dodge and death beats and the HP bar's slide to <paramref name="pace"/>
    /// times their authored length (1.25 plays them a quarter slower). Safe to call again when the
    /// Combat speed option changes; call it after the token enters the tree.</summary>
    public void ApplyPace(float pace)
    {
        float ratio = pace / _pace;
        _pace = pace;
        HitFlashSeconds *= ratio;
        ShieldFlashSeconds *= ratio;
        HurtShakeStepSeconds *= ratio;
        DodgeLeanSeconds *= ratio;
        DeathFadeDuration *= ratio;
        DeathRingFadeDuration *= ratio;
        _hpBar.TweenDuration *= ratio;
    }

    public void FlashHit() => FlashModulate(Ungilded.UI.UiColors.BoardFlashHit, HitFlashSeconds.X, HitFlashSeconds.Y);

    /// <summary>A spell's contact: its colour fills the sprite, the creature is thrown along
    /// <paramref name="push"/> as the hold ends, then springs back. A killing blow only takes the colour.</summary>
    public void TakeSpell(Color tint, float tintSeconds, Vector3 push, float hold, bool hurt)
    {
        if (_dead) return;
        if (hurt) PlayHurt();
        _struckTween?.Kill();
        _sprite.SetStruck(tint);
        _struckTween = CreateTween();
        _struckTween.TweenInterval(tintSeconds + hold);
        _struckTween.TweenMethod(Callable.From((float share) => _sprite.SetStruck(tint with { A = share })), tint.A, 0f, 0.22f);
        if (!hurt || push.LengthSquared() < 0.0001f) return;
        RestartSpriteMove();
        push.Y = 0;
        _spriteMoveTween!.TweenProperty(_sprite, "position", _spriteRest + push * 0.18f, 0.02f);
        _spriteMoveTween.TweenInterval(hold);
        _spriteMoveTween.TweenProperty(_sprite, "position", _spriteRest + push, 0.07f)
            .SetTrans(Tween.TransitionType.Expo).SetEase(Tween.EaseType.Out);
        _spriteMoveTween.TweenProperty(_sprite, "position", _spriteRest, 0.26f)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }

    /// <summary>A spell hides the body for a moment, then shows it again.</summary>
    public void Vanish(float goneSeconds)
    {
        if (_dead) return;
        _vanishTween?.Kill();
        _vanishTween = CreateTween();
        _vanishTween.TweenMethod(Callable.From<float>(_sprite.SetUnseen), 0f, 1f, 0.55f);
        _vanishTween.TweenInterval(goneSeconds);
        _vanishTween.TweenMethod(Callable.From<float>(_sprite.SetUnseen), 1f, 0f, 0.4f);
    }

    /// <summary>Keeps a new creature unseen until its summoning opens, then shows it.</summary>
    public void Appear(float afterSeconds)
    {
        if (_dead) return;
        _vanishTween?.Kill();
        _sprite.SetUnseen(1f);
        _vanishTween = CreateTween();
        _vanishTween.TweenInterval(afterSeconds);
        _vanishTween.TweenMethod(Callable.From<float>(_sprite.SetUnseen), 1f, 0f, 0.45f);
    }

    private Tween? _vanishTween;

    public void FlashShield() => FlashModulate(Ungilded.UI.UiColors.BoardFlashShield, ShieldFlashSeconds.X, ShieldFlashSeconds.Y);

    /// <summary>Tint %Sprite and return it to the look's rest tint, through the single modulate
    /// handle. Dead units are immune, because the <see cref="PlayDeath"/> corpse tint is final.</summary>
    private void FlashModulate(Color tint, float inDuration, float outDuration)
    {
        if (_dead) return;
        _modulateTween?.Kill();
        _sprite.Modulate = _restTint;
        _modulateTween = CreateTween();
        _modulateTween.TweenProperty(_sprite, "modulate", tint * _restTint, inDuration);
        _modulateTween.TweenProperty(_sprite, "modulate", _restTint, outDuration);
    }

    /// <summary>Commit-forward lunge on the token ROOT. <paramref name="distance"/> and the timings
    /// are caller-set, so a hero, whose swing art already carries the strike, can lean a short way over
    /// the length of the wind-up instead of hopping the way an art-less enemy does.</summary>
    public void FlashAttack(float distance = 0.2f, float outDuration = 0.05f, float backDuration = 0.08f)
    {
        // Rest is the position the LAST lunge started from, not wherever the token is now: a second
        // strike in the same turn would otherwise adopt a mid-lunge position as home and creep.
        if (_lungeTween != null && _lungeTween.IsValid())
        {
            _lungeTween.Kill();
            Position = _lungeRest;
        }
        _lungeTween = null;

        var lunge = new Vector3(_facing.X, 0f, _facing.Y);
        if (lunge.LengthSquared() > 0.0001f) lunge = lunge.Normalized() * distance;
        _lungeRest = Position;
        _lungeTween = CreateTween();
        _lungeTween.TweenProperty(this, "position", _lungeRest + lunge, outDuration)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.Out);
        _lungeTween.TweenProperty(this, "position", _lungeRest, backDuration)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }

    /// <summary>React to a landed hit, layered under <see cref="FlashHit"/>: the authored hurt clip, or a
    /// small lateral jitter on %Sprite for art without one. Skipped on a kill, because
    /// <see cref="PlayDeath"/> owns that beat.</summary>
    public void PlayHurt()
    {
        if (_dead || _sprite.PlayHurt(_pace)) return;
        RestartSpriteMove();
        float amp = HurtShakeMetres, step = HurtShakeStepSeconds;
        _spriteMoveTween!.TweenProperty(_sprite, "position", _spriteRest + new Vector3(amp, 0f, 0f), step);
        _spriteMoveTween.TweenProperty(_sprite, "position", _spriteRest + new Vector3(-amp * 0.8f, 0f, 0f), step);
        _spriteMoveTween.TweenProperty(_sprite, "position", _spriteRest, step);
    }

    /// <summary>Duck away from a whiffed attack: %Sprite leans out along the horizontal direction of
    /// <paramref name="awayDir"/> and springs back. World-space rather than sprite-local, so the duck
    /// reads as "away from the attacker" from any camera angle.</summary>
    public void PlayDodgeLean(Vector3 awayDir)
    {
        if (_dead) return;
        var lean = new Vector3(awayDir.X, 0f, awayDir.Z);
        lean = (lean.LengthSquared() > 0.0001f ? lean.Normalized() : Vector3.Right) * DodgeLeanMetres;

        RestartSpriteMove();
        _spriteMoveTween!.TweenProperty(_sprite, "position", _spriteRest + lean, DodgeLeanSeconds.X)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.Out);
        _spriteMoveTween.TweenProperty(_sprite, "position", _spriteRest, DodgeLeanSeconds.Y)
            .SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
    }

    /// <summary>Kill whatever is moving %Sprite, snap back to the configured rest offset, and open a
    /// fresh handle — so a flurry jitters in place instead of stacking offsets.</summary>
    private void RestartSpriteMove()
    {
        _spriteMoveTween?.Kill();
        _sprite.Position = _spriteRest;
        _spriteMoveTween = CreateTween();
    }

    /// <summary>A hero's death: the body stays and darkens to the corpse tint.</summary>
    public void PlayDeath()
    {
        RefreshLying();
        _sprite.FinishDrop();
        Retire();
        TintCorpse();
    }

    /// <summary>A creature's death: the body breaks into its own pixels over <paramref name="seconds"/>
    /// (<see cref="BillboardSpriteAnimator.BeginErosion"/>) and hides at the end. Returns the erosion
    /// for the <see cref="Ungilded.Fx.DeathDust"/> that lets the texels go, or null when the sprite cannot
    /// erode, and the corpse tint plays instead.</summary>
    public Ungilded.Fx.SpriteErosion? Disintegrate(float seconds)
    {
        Retire();
        _sprite.Modulate = _restTint;
        var erosion = _sprite.BeginErosion(DeathSweep, GD.Randi());
        if (erosion == null)
        {
            TintCorpse();
            return null;
        }
        _erosionTween = CreateTween();
        _erosionTween.TweenMethod(Callable.From<float>(Erode), 0f, 1f, seconds);
        _erosionTween.TweenCallback(Callable.From(() =>
        {
            _sprite.Hide();
            SetCreatureGlowEnabled(false);
        }));
        return erosion;
    }

    /// <summary>True for a creature, which disintegrates; a hero keeps a corpse.</summary>
    public bool Disintegrates => !_isHero;

    /// <summary>The body's erosion: 0 whole, 1 gone.</summary>
    public float DeathProgress => _sprite.ErosionProgress;

    /// <summary>False once the eroded body has hidden.</summary>
    public bool BodyShown => _sprite.Visible;

    private int _erodedFrames;

    private void Erode(float progress)
    {
        _sprite.ErosionProgress = progress;
        // A shadowed light re-renders its shadow only when a caster moves; a still sprite would leave
        // its whole silhouette on the floor while the body erodes.
        _sprite.Position = _spriteRest + Vector3.Up * (ShadowNudgeMetres * (_erodedFrames++ & 1));
    }

    /// <summary>The death beat both deaths share: the bar, badge, plate, ring, shadow, crystal and
    /// picking go, and the pose freezes.</summary>
    private void Retire()
    {
        _dead = true;
        _hpBar.Visible = false;
        _dying.ProcessMode = ProcessModeEnum.Disabled;
        _dying.Hide();
        _plate.Retire();
        _sprite.Frozen = true;
        // The death takes the modulate handle over from any flash still running (a killing blow
        // FlashHit is always in flight when this lands) and _dead locks out the next.
        _struckTween?.Kill();
        _sprite.SetStruck(Colors.Transparent);
        _modulateTween?.Kill();
        _modulateTween = null;
        _spriteMoveTween?.Kill();
        _spriteMoveTween = null;
        _sprite.Position = _spriteRest;
        _ring.FadeOut(DeathRingFadeDuration);
        FadeShadow(DeathRingFadeDuration);
        ShowCrystal(false);
        _pick.SetPickable(false);
    }

    private void TintCorpse()
    {
        _modulateTween = CreateTween();
        _modulateTween.TweenProperty(_sprite, "modulate", Ungilded.UI.UiColors.BoardCorpse, DeathFadeDuration);
    }
}
