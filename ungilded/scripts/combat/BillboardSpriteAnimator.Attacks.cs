using System.Linq;
using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    /// <summary>A strike, throw or hurt clip is playing. It outranks the idle and move clips until it ends.</summary>
    private bool _enemyActing;
    private double _hurtSpeed = 1;
    private EnemyActionClip? _actionClip;

    /// <summary>The mark of the Strike that plays now.</summary>
    public PackedScene? AttackEffect => _actionClip != null ? _actionClip.Effect : _enemyDefinition?.AttackEffect;

    /// <summary>Start the art's own clip for a Strike and return the time to its contact frame.</summary>
    /// <returns>False when the art has none, so the caller can play the attack.</returns>
    public bool PlayStrikeClip(string strike, bool ranged, out float impactDelay, string ability = "")
    {
        if (ability != "" && ability == _swung)
        {
            impactDelay = 0;
            return true;
        }
        string part = EnemyActionClip.StrikePrefix + ability;
        if (ability != "" && !StrikesFromGrip(ability, strike) && PlayActionClip(out impactDelay, $"{part}/{++_strikes}", part))
        {
            if (_actionClip!.OneSwing) _swung = ability;
            return true;
        }
        string key = CreatureSlug.Normalize(strike);
        // A Strike after a grab that took nobody comes from the open hand.
        if (_gripShown && !_holding) _gripShown = false;
        if (_gripShown && PlayActionClip(out impactDelay, EnemyActionClip.HeldPrefix + key)) return true;
        return ranged ? PlayActionClip(out impactDelay, EnemyActionClip.RangedPrefix + key, key, EnemyActionClip.AnyRanged)
            : PlayActionClip(out impactDelay, key, EnemyActionClip.AnyMelee);
    }

    /// <summary>True for the Strike of a move the creature made with someone in its grip.</summary>
    private bool StrikesFromGrip(string ability, string strike) => _gripShown && _holding
        && _enemyDefinition?.ActionClip(EnemyActionClip.MovePrefix + ability) != null
        && _enemyDefinition.ActionClip(EnemyActionClip.HeldPrefix + CreatureSlug.Normalize(strike)) != null;

    /// <summary>The longest a dodge waits for the blow it answers.</summary>
    [Export] public double BlowWaitSeconds { get; set; } = 6;
    private double _blowWait;

    /// <summary>The blow is on its way: a dodge that waits for it goes on.</summary>
    public void BlowComes() => _blowWait = 0;

    private bool WaitForBlow(double delta)
    {
        if (!StopsForBlow) return false;
        _blowWait -= delta;
        return true;
    }

    private bool StopsForBlow => _blowWait > 0 && _enemyActing && _actionClip is { WaitsForBlow: true } clip
        && _enemyAnimation.Animation == clip.Animation && _enemyAnimation.FrameIndex >= clip.ImpactFrame;

    /// <summary>The ability whose single swing is done. Its Strikes at further targets show no new one until it is used again.</summary>
    private string _swung = "";
    /// <summary>Strikes shown since the ability began.</summary>
    private int _strikes;

    /// <summary>Start the art's own clip for an ability and return the time to its contact frame.</summary>
    /// <returns>False when the art has none.</returns>
    public bool PlayAbilityClip(string abilityId, out float impactDelay)
    {
        _swung = "";
        _strikes = 0;
        // Grab on someone already held keeps the hold going: the grip tightens.
        if (Grabs(abilityId) && _gripShown && _holding && PlayActionClip(out impactDelay, SqueezeAbility)) return true;
        _coatShown |= abilityId != "" && abilityId == CoatEffect;
        bool played = PlayActionClip(out impactDelay, abilityId);
        // The rule decides after the clip starts. The grip waits for it, then lets go when nobody is held.
        if (played && Grabs(abilityId)) { _gripShown = true; _gripWait = GripWaitSeconds; }
        return played;
    }

    /// <summary>True when the art has a clip in which the creature comes into view.</summary>
    public bool ComesIntoView => !_isHero && _enemyDefinition is { } art && art.ActionClips.Any(c => c.Reveals);

    /// <summary>True for Grab, and for an ability of its own that plays the same clip.</summary>
    private bool Grabs(string abilityId) =>
        HoldsArt && _enemyDefinition!.ActionClip(abilityId) is { } clip && clip == _enemyDefinition.ActionClip(GrabAbility);

    private StringName _moveClip = "";
    private float _stepSeconds;
    private string _moveAbility = "";
    private double _landedFor;

    /// <summary>How long the last pose of an ability's move waits for the Strike that ends it.</summary>
    [Export] public double LandingSeconds { get; set; } = 0.25;

    /// <summary>Seconds to cross one square in the walk it plays now, an ability's or its own, or 0 for the usual pace.</summary>
    public float StepSeconds => !_moving ? 0f : _moveClip != "" ? _stepSeconds : HeroPace && StepByStep ? HeroStepSeconds : AuthoredStepSeconds / WalkRate;

    /// <summary>Seconds to cross one square in the body's own walk as it was drawn, or 0 when it plays another clip.</summary>
    private float AuthoredStepSeconds => _moving && _moveClip == "" && !_isHero
        && _enemyDefinition is { } art && StanceClip(art) == WalkOf(art) ? FightRunOf(art) == WalkOf(art) ? RunStepSeconds(art) : art.MoveStepSeconds : 0f;

    /// <summary>Move inside an ability, with the art's own clip when it has one. The wind-up gives way to it.</summary>
    /// <returns>False when the art has none, or the creature drags who it holds, and it moves as usual.</returns>
    public bool SetAbilityMoving(string ability)
    {
        if (_isHero || Frozen || _gripShown && _holding || _enemyDefinition?.ActionClip(EnemyActionClip.MovePrefix + ability) is not { } clip
            || _enemyDefinition.Frames?.HasAnimation(clip.Animation) != true)
        {
            SetMoving(true, carries: _gripShown && _holding);
            return false;
        }
        SetMoving(true);
        _enemyActing = false;
        _moveClip = clip.Animation;
        _moveAbility = ability;
        _stepSeconds = clip.StepSeconds;
        PlayEnemyAnimation(_moveClip);
        return true;
    }

    /// <summary>The clip of an ability's move is over: its own ending plays, or its last pose stays up until the Strike
    /// or for a moment.</summary>
    private bool WaitForLanding(double delta)
    {
        if (_moveClip == "" || _moving) return false;
        _landedFor += delta;
        if (!_enemyActing && PlayActionClip(out _, EnemyActionClip.EndPrefix + _moveAbility))
        {
            _moveClip = "";
            return false;
        }
        if (!_enemyActing && _landedFor < LandingSeconds) return true;
        _moveClip = "";
        if (!_enemyActing) PlayEnemyAnimation(StanceClip(_enemyDefinition!));
        return false;
    }

    private const string GrabAbility = "grab", SqueezeAbility = "constrict";
    private bool _holding, _gripShown;
    private double _gripWait;

    /// <summary>The longest a grab stays closed while the game shows its rolls.</summary>
    [Export] public double GripWaitSeconds { get; set; } = 8;
    /// <summary>How long it stays closed once the result is known, so the condition can appear first.</summary>
    [Export] public double GripResultSeconds { get; set; } = 0.3;

    /// <summary>The grab's result is on screen: a grip that took nobody opens soon.</summary>
    public void GrabResolved() => _gripWait = System.Math.Min(_gripWait, GripResultSeconds);

    /// <summary>Count down a closed grip that holds nobody yet, and open it when the time is up.</summary>
    private void WaitForGrip(double delta)
    {
        if (!_gripShown || _holding || _enemyActing || _gripWait <= 0) return;
        _gripWait -= delta;
        if (_gripWait <= 0) LetGo();
    }

    /// <summary>True when the art has a pose for holding someone.</summary>
    public bool HoldsArt => !_isHero && _enemyDefinition is { Frames: { } frames } definition && frames.HasAnimation(definition.HeldAnimation);

    /// <summary>Keep the held pose in place of the idle while the creature holds someone, and let go when the
    /// hold ends. A grab or squeeze in flight finishes first.</summary>
    public void SetHolding(bool holding)
    {
        if (_holding == holding || !HoldsArt) return;
        _holding = holding;
        _gripWait = 0;
        if (holding && !_gripShown && !_moving)
        {
            _gripShown = true;
            if (Frozen) return;
            // No grab played: the Strike that took hold goes into the pose, or the body grabs from rest.
            if (!_enemyActing && PlayActionClip(out _, GrabAbility)) return;
            _enemyActing = false;
        }
        if (!_enemyActing && !Frozen && !LetGo()) PlayEnemyAnimation(StanceClip(_enemyDefinition!));
    }

    /// <summary>Start the release when the grip is drawn and nobody is held any more.</summary>
    private bool LetGo()
    {
        if (!_gripShown || _holding || _gripWait > 0) return false;
        _gripShown = false;
        return PlayStrike(_enemyDefinition!.ReleaseAnimation, 0, out _);
    }

    /// <summary>True while a creature plays a clip of an act of its own.</summary>
    public bool Acting => _enemyActing;
    /// <summary>True while a clip plays in which the creature comes into view.</summary>
    public bool ComingIntoView => _enemyActing && _actionClip is { Reveals: true };

    /// <summary>See <see cref="EnemyActionClip.OutInFront"/>. 0 when no such clip plays.</summary>
    public float OutInFront => _enemyActing && _actionClip is { } clip && clip.Animation == _enemyAnimation.Animation ? clip.OutInFront : 0f;

    private double _endHeld;

    /// <summary>See <see cref="EnemyActionClip.HoldSeconds"/>.</summary>
    private bool HoldsEnd(double delta)
        => _actionClip is { HoldSeconds: > 0f } clip && clip.Animation == _enemyAnimation.Animation && (_endHeld += delta) < clip.HoldSeconds;

    private bool _alternates;

    private bool PlayActionClip(out float impactDelay, params string[] keys)
    {
        impactDelay = 0;
        if (_isHero || Frozen || _enemyDefinition?.ActionClip(keys) is not { } clip
            || !PlayStrike(clip.Alternate.IsEmpty || !_alternates ? clip.Animation : clip.Alternate, clip.ImpactFrame, out impactDelay)) return false;
        if (!clip.Alternate.IsEmpty) _alternates = !_alternates;
        _actionClip = clip;
        _endHeld = 0;
        _blowWait = clip.WaitsForBlow ? BlowWaitSeconds : 0;
        return true;
    }

    /// <summary>Start the configured strike and return the time to its contact frame.</summary>
    public bool PlayAttack(out float impactDelay)
    {
        impactDelay = 0;
        if (Frozen) return false;
        if (_isHero)
        {
            if (!PlaySwing()) return false;
            impactDelay = SwingImpactDelay;
            return true;
        }
        return _enemyDefinition is { } definition
            && PlayStrike(definition.AttackAnimation, definition.AttackImpactFrame, out impactDelay);
    }

    /// <summary>Start the authored throw and return the time to the frame the flask leaves the hand.</summary>
    /// <returns>False when the art has no throw, so the caller can play the attack.</returns>
    public bool PlayThrow(out float releaseDelay)
    {
        releaseDelay = 0;
        return !_isHero && !Frozen && _enemyDefinition is { } definition
            && PlayStrike(definition.ThrowAnimation, definition.ThrowReleaseFrame, out releaseDelay);
    }

    /// <summary>World point where the flask leaves the drawn hand, or null when the art has no throw or no
    /// camera draws it. The sprite is a full billboard, so the point lies in the camera's plane.</summary>
    public Vector3? ThrowReleasePoint
        => !_isHero && Lying == LyingPose.None && _enemyDefinition is { Frames: { } frames } definition
            && IsStrike(frames, definition.ThrowAnimation, definition.ThrowReleaseFrame) && PixelPoint(definition.ThrowReleasePixel) is { } point ? OnBody(point) : null;

    /// <summary>What the playing clip throws, and the world point it leaves from.</summary>
    public (PackedScene Scene, Vector3 From)? Projectile
        => _actionClip is { Projectile: { } scene } clip && PixelPoint(clip.ReleasePixel) is { } from ? (scene, OnBody(from)) : null;

    /// <summary>World point of a pixel of the drawn frame, or null when no camera draws it.</summary>
    private Vector3? PixelPoint(Vector2I pixel)
    {
        if (Texture == null || ResolveCamera() is not { } camera) return null;
        int column = FlipH ? Texture.GetWidth() - 1 - pixel.X : pixel.X;
        var basis = camera.GlobalBasis.Orthonormalized();
        return GlobalPosition + PixelSize * (basis.X * (column + 0.5f - Texture.GetWidth() * 0.5f + Offset.X)
            + basis.Y * (Texture.GetHeight() * 0.5f - pixel.Y - 0.5f + Offset.Y));
    }

    private static bool IsStrike(SpriteFrames frames, StringName name, int keyFrame)
        => frames.HasAnimation(name) && !frames.GetAnimationLoop(name) && frames.GetAnimationSpeed(name) > 0
            && keyFrame >= 0 && keyFrame < frames.GetFrameCount(name);

    /// <summary>Play a non-looping clip from its start and return the time to <paramref name="keyFrame"/>.</summary>
    private bool PlayStrike(StringName name, int keyFrame, out float delay)
    {
        delay = 0;
        if (Lying != LyingPose.None || _enemyDefinition?.Frames is not { } frames || !IsStrike(frames, name, keyFrame)) return false;
        double holds = 0;
        for (int i = 0; i < keyFrame; i++) holds += frames.GetFrameDuration(name, i);
        delay = (float)(holds / frames.GetAnimationSpeed(name));
        _actionClip = null;
        // A new strike restarts its wind-up, even if the previous recovery is still playing.
        _hurtSpeed = 1;
        float ease = EaseInto(name);
        delay += ease;
        if (ease > 0f) return _enemyActing = true;
        _enemyActing = _enemyAnimation.Play(Pages(name), name);
        ApplyEnemyTexture();
        return _enemyActing;
    }

    /// <summary>Start the authored hurt clip at <paramref name="pace"/> times its length, then return to
    /// the idle or move clip. A second hit restarts it.</summary>
    /// <returns>False when the art has no hurt clip, so the caller can shake the sprite.</returns>
    public bool PlayHurt(float pace = 1f)
    {
        // A creature that holds someone shakes instead, so its grip stays closed.
        if (_isHero || Frozen || _gripShown || Lying != LyingPose.None || pace <= 0 || _enemyDefinition is not { Frames: { } frames } definition) return false;
        var name = definition.HurtAnimation;
        if (!frames.HasAnimation(name) || frames.GetAnimationLoop(name) || frames.GetAnimationSpeed(name) <= 0
            || !_enemyAnimation.Play(Pages(name), name)) return false;
        _hurtSpeed = 1 / pace;
        _enemyActing = true;
        ApplyEnemyTexture();
        return true;
    }
}
