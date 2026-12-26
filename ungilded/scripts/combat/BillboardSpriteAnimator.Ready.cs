using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>A fighter's weapons over a whole fight: away before it, drawn once as it starts, in hand on every walk and
/// stop, and away again once it is over. Only art with an <see cref="EnemySpriteDefinition.AwayAnimation"/> does this.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>The body stands with its weapons away.</summary>
    private bool _away;
    /// <summary>The weapons are away, going away or on their way out, so a stop or a walk uses the stow clip.</summary>
    private bool _sheathed;
    private bool _sheatheNext;
    private ArmsLeft _armsLeft;
    private bool _handsEmpty => _armsLeft != ArmsLeft.Armed;

    /// <summary>What the body still has of the weapons it began the fight with.</summary>
    public ArmsLeft ArmsLeft
    {
        get => _armsLeft;
        set
        {
            if (_armsLeft == value) return;
            _armsLeft = value;
            if (!_isHero && _enemyDefinition is { } art && !Frozen && !_enemyActing) PlayEnemyAnimation(StanceClip(art));
        }
    }

    private bool _offHandEmpty;

    /// <summary>True while the other hand holds no shield or second weapon, whatever the art draws in it.</summary>
    public bool OffHandEmpty
    {
        get => _offHandEmpty;
        set
        {
            if (_offHandEmpty == value) return;
            _offHandEmpty = value;
            if (!_isHero && _enemyDefinition is { } art && !Frozen && !_enemyActing) PlayEnemyAnimation(StanceClip(art));
        }
    }

    private StringName IdleOf(EnemySpriteDefinition art) => WithOffHand(art, art.IdleAnimation);
    private StringName WithOffHand(EnemySpriteDefinition art, StringName clip) => _offHandEmpty ? art.OffHandEmptyClip(clip) : clip;
    private StringName ReadyWalkOf(EnemySpriteDefinition art) => WithTorch(art, art.ReadyMoveAnimation) is var torch && torch != art.ReadyMoveAnimation
        ? torch : WithOffHand(art, art.ReadyMoveAnimation);

    private StringName AwayStandOf(EnemySpriteDefinition art)
    {
        var clip = _armsLeft == ArmsLeft.Bare && HasClip(art.BareAnimation) ? art.BareAnimation
            : _armsLeft >= ArmsLeft.MainLost && HasClip(art.LostAnimation) ? art.LostAnimation : art.AwayAnimation;
        return HoldsLitTorch ? art.TorchClip(clip) : clip;
    }

    private StringName EmptyWalkOf(EnemySpriteDefinition art) => _armsLeft == ArmsLeft.Bare && HasClip(art.BareMoveAnimation) ? art.BareMoveAnimation
        : _armsLeft >= ArmsLeft.MainLost && HasClip(art.LostMoveAnimation) ? art.LostMoveAnimation : art.AwayMoveAnimation;

    private bool HasClip(StringName clip) => !clip.IsEmpty && _enemyDefinition?.Frames?.HasAnimation(clip) == true;

    /// <summary>True for art that draws its weapons at the start of a fight. A staff has no pictures of going away.</summary>
    private bool Sheathes => _enemyDefinition is { } art && HasClip(art.AwayAnimation) && PicturesIn(art.StowAnimation) > 1;

    private bool StandsAway => _enemyDefinition is { } art && (!_moving || _waiting) && (_away || _handsEmpty) && HasClip(art.AwayAnimation);

    /// <summary>The walk with the weapons in hand. Empty hands have walks of their own.</summary>
    private bool WalksReady(EnemySpriteDefinition art) => !_sheathed && !_handsEmpty && HasClip(art.ReadyMoveAnimation);

    private StringName DryWalkOf(EnemySpriteDefinition art) => WalksReady(art) ? ReadyWalkOf(art)
        : WithTorch(art, WalksEmpty(art) ? EmptyWalkOf(art) : art.MoveAnimation);

    /// <summary>A body with no place for its weapon has no torch arm in its empty-handed walk, so it keeps its usual torch walk.</summary>
    private bool WalksEmpty(EnemySpriteDefinition art) => _handsEmpty && HasClip(EmptyWalkOf(art)) && (!_torchWalk || HasClip(art.LostMoveAnimation));

    /// <summary>Stand with the weapons away until <see cref="DrawWeapons"/>.</summary>
    public void StandAway()
    {
        if (!Sheathes || _handsEmpty || !CanStow || _moving) return;
        _stowWay = 0;
        _enemyActing = false;
        _away = _sheathed = true;
        _torchWalk = HoldsLitTorch;
        PlayEnemyAnimation(StanceClip(_enemyDefinition!));
    }

    /// <summary>Take the weapons in hand after <see cref="StandAway"/>.</summary>
    public void DrawWeapons()
    {
        if (!_away) return;
        _away = false;
        _torchWalk = HoldsLitTorch;
        _stowAt = ClipSeconds(StowOf(_enemyDefinition!));
        if (StowArt is not { } art || !CanStow || !ShowStow(art, -1)) _sheathed = false;
    }

    /// <summary>Put the weapons away for good, after the clip now playing.</summary>
    public void SheatheWeapons()
    {
        if (!Sheathes || _away || _handsEmpty) return;
        _sheatheNext = true;
    }

    private void TickSheathe()
    {
        if (!_sheatheNext || _enemyActing || _moving || !CanStow) return;
        _sheatheNext = false;
        _torchWalk = HoldsLitTorch;
        _away = _sheathed = true;
        _stowAt = 0;
        if (StowArt is { } art) ShowStow(art, 1);
    }

    private void ForgetSheathe()
    {
        _away = _sheathed = _sheatheNext = false;
        _armsLeft = ArmsLeft.Armed;
    }
}

/// <summary>What a body has left of the weapons it began the fight with, from all of them to none.</summary>
public enum ArmsLeft
{
    Armed,
    /// <summary>The main weapon is back in its sheath or pack.</summary>
    MainAway,
    /// <summary>The main weapon is no longer on the body.</summary>
    MainLost,
    /// <summary>The main weapon is gone and the other hand has no weapon or shield.</summary>
    Bare,
}
