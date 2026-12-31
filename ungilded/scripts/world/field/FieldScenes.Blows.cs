using System;
using Godot;
using Ungilded.Audio;
using Ungilded.Combat;
using Ungilded.Fx;

namespace Ungilded.World;

/// <summary>Blows in a <see cref="MapScene"/>, and what they do to whoever they hit.</summary>
public partial class FieldScenes
{
    /// <summary>The hit of a blow from <see cref="SceneMove.Other"/>, which drives a hero to the mark.</summary>
    private void Struck(Node3D person, SceneMove move)
    {
        if (_scene is not { } scene || _actors.PositionOf(move.Other) is not { } from) return;
        var start = person.GlobalPosition;
        if (scene.HitFx?.Instantiate<StockSpellFx>() is { } hit)
        {
            hit.FxScale = scene.HitFxScale;
            hit.CastYaw = Mathf.Atan2(start.X - from.X, start.Z - from.Z);
            hit.Position = ToLocal(start);
            hit.GroundPosition = start;
            AddChild(hit);
        }
        if (person is FieldFigure) return;
        _actors.FinishApproach(person);
        var end = move.GlobalPosition;
        void Shift(float share)
        {
            var at = start.Lerp(end, share);
            person.GlobalPosition = at with { Y = _floor.Ground?.HeightAt(at) ?? at.Y };
        }
        if (!move.Clip.IsEmpty && scene.FallSteps.Length > 0 && FieldActors.ActorOf(person)?.Sprite is { } sprite)
        {
            var steps = scene.FallSteps;
            CreateTween().TweenMethod(Callable.From<float>(_ =>
            {
                if (sprite.DrawnClip == move.Clip) Shift(steps[Mathf.Min(sprite.DrawnFrame, steps.Length - 1)] / steps[^1]);
            }), 0f, 1f, sprite.ClipSeconds(move.Clip));
            return;
        }
        CreateTween().TweenMethod(Callable.From<float>(Shift), 0f, 1f, scene.KnockSeconds).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.Out);
    }

    private void Blow(BillboardSpriteAnimator striker, SceneMove move, Action lands)
    {
        if (move.Clip.IsEmpty || !striker.PlayStrikeClip(move.Clip, ranged: false, out float impact)) striker.PlayAttack(out impact);
        if (impact <= 0f) lands();
        else After(impact, lands);
    }

    private void Slain(FieldFigure? target)
    {
        if (target is not { Gone: false }) return;
        SoundBoard.Instance?.Play("hit_slashing");
        if (target.Definition?.ResourcePath.GetBaseDir() is { } folder) SoundBoard.Instance?.PlayVoice("death", folder);
        target.Crumble();
    }

    private void Bitten(BillboardSpriteAnimator biter, StringName id)
    {
        if (_scene is not { } scene || FieldActors.ActorOf(_actors.ActorNode(id)) is not { } victim) return;
        Quake(scene.ShakeMetres, scene.ShakeSeconds);
        SoundBoard.Instance?.Play("hit_piercing");
        victim.Sprite.PlayHurt();
        After(scene.FallSeconds, () =>
        {
            biter.SetHolding(false);
            victim.Sprite.SetLying(LyingPose.Awake);
        });
    }
}
