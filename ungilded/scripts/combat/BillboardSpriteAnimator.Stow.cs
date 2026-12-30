using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>Weapons go away as a walk starts and come out again once the body has stopped, for art with a stow clip.
/// The same clip runs forwards and backwards. A strike draws the weapon at once, and a hurt clip cuts it short.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>How long the weapons stay away after a stop, so that a move that follows at once just walks on.</summary>
    [Export] public double StaysStowedSeconds { get; set; } = 0.5;

    /// <summary>How long the last picture of taking the weapons out shows before a strike that comes while they are away.</summary>
    [Export] public double DrawSeconds { get; set; } = 0.05;

    /// <summary>True while the body holds a burning torch up. Its next walk plays with that arm raised, for art that has one.</summary>
    public bool HoldsLitTorch
    {
        get => _holdsLitTorch;
        set
        {
            if (_holdsLitTorch == value) return;
            _holdsLitTorch = value;
            if (StandsAway && !Frozen && !_enemyActing) PlayEnemyAnimation(StanceClip(_enemyDefinition!));
        }
    }
    private bool _holdsLitTorch;
    private bool _torchWalk;

    private StringName WalkOf(EnemySpriteDefinition art) => _swims && art.Frames?.HasAnimation(art.SwimAnimation) == true
        ? art.SwimAnimation : FightRunOf(art) ?? DryWalkOf(art);
    private StringName StowOf(EnemySpriteDefinition art) => WalksReady(art) ? WithOffHand(art, art.ReadyLinkAnimation) : WithTorch(art, art.StowAnimation);
    private StringName StowedOf(EnemySpriteDefinition art) => WalksReady(art) ? "" : WithTorch(art, art.StowedAnimation);
    private StringName WithTorch(EnemySpriteDefinition art, StringName clip) => _torchWalk ? art.TorchClip(clip) : clip;

    /// <summary>1 while the weapons go away, -1 while they come out.</summary>
    private int _stowWay;
    /// <summary>Seconds into the clip: 0 has the weapons in hand, its full length has them away.</summary>
    private double _stowAt;
    /// <summary>The picture the walk goes on with once the weapons are away.</summary>
    private int _walkInto;

    private EnemySpriteDefinition? StowArt => !_isHero && !_atEase && !_handsEmpty && _enemyDefinition is { Frames: { } frames } art
        && IsStrike(frames, StowOf(art), 0) && frames.HasAnimation(art.MoveAnimation) ? art : null;

    private bool Stowing => _stowWay != 0 && _enemyActing && _enemyDefinition is { } art
        && (_enemyAnimation.Animation == StowOf(art) || StandsStowed(art) && _enemyAnimation.Animation == StowedOf(art));
    private bool StandsStowed(EnemySpriteDefinition art) => art.Frames is { } frames && IsStrike(frames, StowedOf(art), 0);
    private bool PuttingAway => Stowing && _stowWay > 0;

    /// <summary>Seconds of a move that has begun that pass before its walk clip plays, at the authored pace.</summary>
    private float StowLeft => PuttingAway ? Mathf.Max(0f, ClipSeconds(StowOf(_enemyDefinition!)) - (float)_stowAt) : 0f;

    /// <summary>Start a walk by putting the weapons away. Weapons on their way out turn back.</summary>
    private bool PutAway()
    {
        if (_away || !WalksOwnClip || StowArt is not { } art || !CanStow) return false;
        if (!Stowing) _stowAt = 0;
        _walkInto = (art.StowTo + 1) % PicturesIn(WalkOf(art));
        return ShowStow(art, 1);
    }

    /// <summary>End a walk by taking the weapons in hand.</summary>
    private bool TakeOut(EnemySpriteDefinition art)
    {
        if (_away || !CanStow || !Stowing && _enemyAnimation.Animation != WalkOf(art)) return false;
        if (!Stowing) _stowAt = ClipSeconds(StowOf(art)) + (art.StowPauses && !WalksReady(art) ? StaysStowedSeconds : 0);
        return ShowStow(art, -1);
    }

    private bool CanStow => (!_enemyActing || Stowing) && !Frozen && Lying == LyingPose.None;

    private bool ShowStow(EnemySpriteDefinition art, int way)
    {
        if (!Stowing && !_enemyAnimation.Play(Pages(StowOf(art)), StowOf(art))) return false;
        _stowWay = way;
        _hurtSpeed = 1;
        _enemyActing = true;
        ShowStowPicture(art);
        ApplyEnemyTexture();
        return true;
    }

    private void ShowStowPicture(EnemySpriteDefinition art)
    {
        bool stands = _stowWay < 0 && _stowAt > ClipSeconds(StowOf(art)) && StandsStowed(art);
        var clip = stands ? StowedOf(art) : StowOf(art);
        if (_enemyAnimation.Animation != clip)
        {
            _enemyAnimation.Play(Pages(clip), clip);
            ApplyEnemyTexture();
        }
        if (stands) return;
        int picture = 0, pictures = PicturesIn(clip);
        while (picture + 1 < pictures && ClipSeconds(art.Frames, clip, picture + 1) <= _stowAt) picture++;
        _enemyAnimation.SkipTo(picture, still: false);
    }

    private bool Drawing => _stowWay == 0 && _enemyActing && _enemyDefinition is { } art && _enemyAnimation.Animation == StowOf(art);

    /// <summary>Show the weapons just out before <paramref name="strike"/> starts, when they are still away.</summary>
    /// <returns>The seconds it takes, or 0 when the strike can start at once.</returns>
    private float DrawInto(StringName strike)
    {
        if (!Stowing || _enemyDefinition is not { } art || PicturesIn(StowOf(art)) < 2) return 0f;
        if (_enemyAnimation.Animation == StowOf(art) && _enemyAnimation.FrameIndex == 0) return 0f;
        _stowWay = 0;
        _enemyAnimation.Play(Pages(StowOf(art)), StowOf(art));
        ApplyEnemyTexture();
        _strikeNext = strike;
        _eased = 0;
        _easeSeconds = DrawSeconds;
        return (float)DrawSeconds;
    }

    /// <summary>For a strike without a clip: weapons still away are in hand after <see cref="DrawSeconds"/>.</summary>
    public void DrawAtOnce()
    {
        if (Stowing && _stowWay < 0) _stowAt = System.Math.Min(_stowAt, DrawSeconds);
    }

    /// <returns>The part of <paramref name="delta"/> left for the clip now playing.</returns>
    private double TickStow(double delta)
    {
        TickSheathe();
        if (!Stowing)
        {
            _stowWay = 0;
            return delta;
        }
        var art = _enemyDefinition!;
        double full = ClipSeconds(StowOf(art));
        // Putting the weapons away is part of the walk and keeps its pace.
        double rate = _stowWay > 0 ? WalkRate : 1;
        _stowAt += _stowWay * delta * rate;
        double over = _stowWay > 0 ? _stowAt - full : -_stowAt;
        if (over < 0)
        {
            ShowStowPicture(art);
            return 0;
        }
        bool walks = _stowWay > 0;
        _stowWay = 0;
        _enemyActing = false;
        if (!walks) _sheathed = false;
        PlayEnemyAnimation(StanceClip(art));
        if (walks && _enemyAnimation.Animation == WalkOf(art)) _enemyAnimation.SkipTo(_walkInto, still: false);
        return Mathf.Min(over / rate, delta);
    }
}
