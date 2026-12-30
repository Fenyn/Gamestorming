using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Data;
using Ungilded.Story.Cutscene;

namespace Ungilded.Combat;

/// <summary>The end of a walk for art with a stop clip: the walk is timed to end on the picture the stop starts from.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>Pictures either side of <see cref="EnemySpriteDefinition.StopFrom"/> from which the stop still fits.</summary>
    private const int StopReach = 1;

    /// <summary>The place in the walk to aim for, in seconds from the start of <see cref="EnemySpriteDefinition.StopFrom"/>. A walk runs a frame or two past its last step.</summary>
    private const float StopAim = -0.01f;

    private readonly Queue<float> _stepsLeft = new();
    private float _walkFit = 1f;
    private bool _planned;
    private bool _stopping;

    /// <summary>Fit the walk that has just begun to <paramref name="steps"/>, so that it ends where the stop starts. The rate changes
    /// by a quarter at most, and the walk starts on a later picture where that is not enough.</summary>
    /// <param name="steps">Each step in world X and Z, in squares.</param>
    public void PlanWalk(IEnumerable<Vector2> steps)
    {
        if (PlannedArt is not { } art || !InWalk(art)) return;
        _stepsLeft.Clear();
        foreach (var step in steps) _stepsLeft.Enqueue(StepSeconds * step.Length() * PlayRate(step));
        float plays = _stepsLeft.Sum() - StowLeft;
        if (plays <= 0f) return;
        _planned = true;
        int pictures = PicturesIn(WalkOf(art));
        (_walkFit, int from) = new WalkPace(plays, 1f, 0f).Fit(art.Frames, WalkOf(art), (EndsOn(art) + 1) % pictures, EndsOn(art), 1f);
        if (PuttingAway)
        {
            _walkInto = from;
            return;
        }
        _enemyAnimation.SkipTo(from, still: false);
        Texture = _enemyAnimation.Texture;
        ApplyGroundAnchor();
    }

    /// <summary>Fit the rest of the walk again as each step starts, so that time lost between steps does not add up.</summary>
    private void FitStep()
    {
        if (!_planned || _stepsLeft.Count == 0 || PlannedArt is not { } art || !InWalk(art)) return;
        float plain = _stepsLeft.Sum() - StowLeft, loop = ClipSeconds(WalkOf(art));
        if (plain <= 0f || loop <= 0f) return;
        float at = PuttingAway ? ClipSeconds(art.Frames, WalkOf(art), _walkInto) : _enemyAnimation.At;
        float ahead = Mathf.PosMod(ClipSeconds(art.Frames, WalkOf(art), EndsOn(art)) + StopAim - at, loop);
        float loops = Mathf.Max(0f, Mathf.Round((plain * _walkFit - ahead) / loop));
        _walkFit = Mathf.Clamp((ahead + loops * loop) / plain, 0.8f, 1.25f);
    }

    private void EndPlan()
    {
        _stepsLeft.Clear();
        _planned = false;
        _walkFit = 1f;
    }

    /// <summary>Art whose walk is timed to end on a certain picture. A run is not.</summary>
    private EnemySpriteDefinition? PlannedArt => _enemyDefinition is { } art && FightRunOf(art) != null ? null : StowArt ?? StopArt;

    private int EndsOn(EnemySpriteDefinition art) => StowArt == null ? art.StopFrom : art.StowTo;

    private bool InWalk(EnemySpriteDefinition art) => WalksOwnClip
        && (PuttingAway || !_enemyActing && _enemyAnimation.Animation == WalkOf(art));

    private EnemySpriteDefinition? StopArt => !_isHero && _enemyDefinition is { Frames: { } frames } art
        && IsStrike(frames, art.StopAnimation, 0) && frames.HasAnimation(art.MoveAnimation) ? art : null;

    /// <summary>Bring the feet in from a planned walk. A story scene plays its own stop. A strike or a new walk cuts it short.</summary>
    /// <returns>False when the walk is on another picture, and the body stands at once.</returns>
    private bool PlayStop()
    {
        if (StowArt is { } stowed) return TakeOut(stowed);
        if (!_planned || _enemyActing || Frozen || Lying != LyingPose.None || StopArt is not { } art || _enemyAnimation.Animation != WalkOf(art)) return false;
        int pictures = PicturesIn(WalkOf(art)), off = Math.Abs(_enemyAnimation.FrameIndex - art.StopFrom);
        if (Math.Min(off, pictures - off) > StopReach || !_enemyAnimation.Play(Pages(art.StopAnimation), art.StopAnimation)) return false;
        _hurtSpeed = 1;
        _enemyActing = _stopping = true;
        ApplyEnemyTexture();
        return true;
    }

    /// <summary>A body that walks on leaves its stop.</summary>
    private void EndStop()
    {
        if (_stopping && _enemyActing && _enemyAnimation.Animation == _enemyDefinition?.StopAnimation) _enemyActing = false;
        _stopping = false;
    }
}
