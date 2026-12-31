using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Audio;
using Ungilded.Combat;
using Ungilded.Story.Cutscene;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>The single moves of a <see cref="SceneStep"/>: who stands, walks, turns and holds a pose.</summary>
public partial class FieldScenes
{
    private void Do(SceneMove move)
    {
        if (move.Act == SceneAct.Cut)
        {
            Camera.CutDialogue(move.GlobalPosition, move.Distance, move.Pitch, move.PushIn);
            return;
        }
        if (move.Act == SceneAct.Glide)
        {
            Camera.GlideDialogue(move.GlobalPosition, move.Distance, move.Pitch, move.Eases);
            return;
        }
        if (move.Act == SceneAct.Shake)
        {
            if (_scene is { } shaken) Quake(move.Distance is > 0f and < 1f ? move.Distance : shaken.ShakeMetres, shaken.ShakeSeconds);
            return;
        }
        if (move.Act == SceneAct.Sound)
        {
            SoundBoard.Instance?.Play(move.Clip);
            return;
        }
        if (move.Act == SceneAct.EndFightMusic)
        {
            SoundBoard.Instance?.EndCarry(move.Eases);
            return;
        }
        if (move.Act == SceneAct.ClearPlants)
        {
            if (_scene is { } bare) ClearPlants(move.GlobalPosition, move.Distance, bare);
            return;
        }
        if (move.Act is SceneAct.Show or SceneAct.Clear)
        {
            if (move.Thing is not { } thing) return;
            if (thing is HeldThing held)
            {
                held.InHand = move.Act == SceneAct.Show;
                return;
            }
            thing.Visible = move.Act == SceneAct.Show;
            if (thing.Visible && _floor.Ground?.HeightAt(thing.GlobalPosition) is { } floor) thing.GlobalPosition = thing.GlobalPosition with { Y = floor };
            return;
        }
        if (_actors.ActorNode(move.Actor) is not { } person || FieldActors.ActorOf(person) is not { } actor) return;
        switch (move.Act)
        {
            case SceneAct.Stand:
                StandOn(person, move);
                // At the start of a step they wait until everyone has a place.
                if (move.At > 0f) TurnTo(move.Actor, move.Toward);
                break;
            case SceneAct.Go:
                Go(person, move);
                if (person is not FieldFigure && !move.Clip.IsEmpty) InClip(person, actor.Sprite, move, sprite => sprite.HoldPose(move.Then, stays: true));
                break;
            case SceneAct.Face:
                if (move.Eases > 0f) TurnSlowly(move.Actor, actor, _actors.PositionOf(move.Toward) is { } seen ? Flat(seen - person.GlobalPosition) : Flat(-move.GlobalBasis.Z), move.Eases);
                else if (move.Toward.IsEmpty) _actors.Face(move.Actor, Flat(-move.GlobalBasis.Z));
                else TurnTo(move.Actor, move.Toward);
                break;
            case SceneAct.Grip:
                actor.Sprite.SetHolding(true);
                break;
            case SceneAct.Bite:
                Blow(actor.Sprite, move, () => Bitten(actor.Sprite, move.Other));
                break;
            case SceneAct.Slay:
                Blow(actor.Sprite, move, () => Slain(_people.FigureOf(move.Other)));
                break;
            case SceneAct.Lie:
                actor.Sprite.SetLying(LyingPose.Awake);
                break;
            case SceneAct.Rise:
                // One who lies in a picture of his own gets up as one who lies awake does.
                if (!actor.Sprite.HeldPose.IsEmpty) actor.Sprite.SetLying(LyingPose.Awake);
                actor.Sprite.SetLying(LyingPose.None);
                actor.Sprite.HeldPose = move.Clip;
                break;
            case SceneAct.Back:
                Go(person, move, backwards: true);
                if (person is not FieldFigure && !move.Clip.IsEmpty) InClip(person, actor.Sprite, move, sprite => sprite.HoldPose(move.Clip, stays: true, move.EndsOn, still: true));
                break;
            case SceneAct.Pose:
                Upright(actor.Sprite);
                _waiting.Remove(move.Actor);
                float rest = move.AfterLoop && !actor.Sprite.HeldPose.IsEmpty && actor.Sprite.DrawnClip is { } running ? actor.Sprite.ClipSeconds(running) - actor.Sprite.ClipAt : 0f;
                if (rest <= 0f) TakePose(actor.Sprite, move);
                else
                {
                    _waiting[move.Actor] = move;
                    After(rest, () => { if (_waiting.GetValueOrDefault(move.Actor) == move) { _waiting.Remove(move.Actor); TakePose(actor.Sprite, move); } });
                }
                break;
            case SceneAct.Rewind:
                actor.Sprite.RewindPose(move.Clip);
                ThenHold(actor.Sprite, move);
                break;
            case SceneAct.TakePlace:
                TakePlace(person, move);
                break;
            case SceneAct.Hurt:
                if (move.Clip.IsEmpty) actor.Sprite.PlayHurt();
                else actor.Sprite.HoldPose(move.Clip, stays: true);
                if (!move.Other.IsEmpty) Struck(person, move);
                break;
            case SceneAct.Crawl:
                Crawl(person, actor.Sprite, move);
                break;
            case SceneAct.Hide:
                actor.Visible = false;
                break;
            case SceneAct.TakeLantern:
                if (FieldActors.ActorOf(_actors.ActorNode(move.Other)) is not { } bearer) break;
                actor.Lantern.Match(bearer.Lantern);
                // The lantern spares the heroes by their layer.
                actor.Sprite.Layers = bearer.Sprite.Layers;
                break;
            case SceneAct.Pull:
                if (move.Eases <= 0f) actor.SetDepthPull(move.Distance);
                else CreateTween().TweenMethod(Callable.From<float>(actor.SetDepthPull), actor.DepthPull, move.Distance, move.Eases);
                break;
            case SceneAct.DropLantern:
                actor.Lantern.Drop(move.Distance);
                break;
        }
        actor.Lantern.KeepUpSoon();
    }

    /// <summary>Off the floor at once, without the clip of getting up: a picture of the scene's own follows.</summary>
    private static void Upright(BillboardSpriteAnimator sprite)
    {
        if (sprite.Lying == LyingPose.None) return;
        sprite.SetLying(LyingPose.Unconscious);
        sprite.SetLying(LyingPose.None);
    }

    /// <summary>A hero goes with a clip of the art's own in place of the walk, and then stands as <paramref name="then"/> says.</summary>
    private void InClip(Node3D person, BillboardSpriteAnimator sprite, SceneMove move, Action<BillboardSpriteAnimator> then)
    {
        float metres = _actors.MetresLeft(person);
        sprite.SetPace(false, 0f, 0f);
        var pace = new WalkPace(Mathf.Max(metres, 0.01f), Mathf.Max(0.1f, move.Speed), move.Eases);
        float rate = pace.Speed / Mathf.Max(0.1f, move.ClipSpeed);
        int start = 0;
        if (move.StartsOn >= 0) (rate, start) = (pace.FitFrom(sprite.Pictures, move.Clip, move.StartsOn, move.EndsOn, rate), move.StartsOn);
        else if (move.Eases > 0f) (rate, start) = pace.Fit(sprite.Pictures, move.Clip, 0, move.EndsOn, rate);
        sprite.HoldPose(move.Clip, stays: true, start);
        sprite.AnimationSpeed = rate;
        After(pace.Seconds, () =>
        {
            // Another clip may have taken over in this very picture.
            if (sprite.HeldPose != move.Clip) return;
            sprite.AnimationSpeed = 1f;
            then(sprite);
        });
    }

    /// <summary>The pose each person takes next, once the clip now running is over.</summary>
    private readonly Dictionary<StringName, SceneMove> _waiting = new();

    private void TakePose(BillboardSpriteAnimator sprite, SceneMove move)
    {
        sprite.HoldPose(move.Clip, stays: true, move.EndsOn);
        ThenHold(sprite, move);
    }

    private void ThenHold(BillboardSpriteAnimator sprite, SceneMove move)
    {
        if (move.Then.IsEmpty) return;
        After(sprite.ClipSeconds(move.Clip), () => { if (sprite.HeldPose == move.Clip || sprite.HeldPose.IsEmpty) sprite.HoldPose(move.Then, stays: true); });
    }

    private void TakePlace(Node3D person, SceneMove move)
    {
        if (person is not FieldFigure figure || _actors.ActorNode(move.Other) is not { } first || FieldActors.ActorOf(first) is not { } body || first == person) return;
        _actors.FinishApproach(first);
        figure.StandAt(first.GlobalPosition, body.Facing);
        body.Visible = false;
        if (figure.Actor is { } own) own.Sprite.Layers = body.Sprite.Layers;
        _actors.Double(move.Other, move.Actor);
    }

    private void StandOn(Node3D person, SceneMove move)
    {
        var ahead = Flat(-move.GlobalBasis.Z);
        if (person is FieldFigure figure) figure.StandAt(move.GlobalPosition, ahead);
        else
        {
            _actors.FinishApproach(person);
            FieldParty.Place(person, move.GlobalPosition);
            FieldActors.Turn(person, ahead);
            if (FieldActors.ActorOf(person) is { } actor) actor.Visible = true;
        }
    }

    private void Go(Node3D person, SceneMove move, bool backwards = false)
    {
        var end = move.GlobalPosition;
        var from = _actors.PositionOf(move.Actor) ?? end;
        var facing = move.Toward.IsEmpty || _actors.PositionOf(move.Toward) is not { } other ? backwards ? Flat(-move.GlobalBasis.Z) : Flat(end - from) : Flat(other - end);
        if (person is FieldFigure figure && (move.Eases > 0f || move.StartsOn >= 0))
        {
            float metres = Flat(end - (figure.Actor?.GlobalPosition ?? end)).Length();
            if (metres > 0.03f) figure.GoEased(end, new WalkPace(metres, move.Speed, move.Eases), facing, move.Clip, move.ClipSpeed, move.EndsOn, move.StaysOn, backwards, move.StartsOn);
        }
        else if (person is FieldFigure walker) walker.Go(end, move.Speed, facing, move.Clip, backwards);
        else if (!_actors.WalkTo(person, end, facing, move.Speed, backwards, move.Eases)) { FieldParty.Place(person, end); FieldActors.Turn(person, facing); }
        // Kept while the walk lasts, and taken when it ends.
        if (!move.Then.IsEmpty) FieldActors.ActorOf(person)?.Sprite.HoldPose(move.Then, stays: true);
    }

    private void TurnTo(StringName id, StringName toward)
    {
        if (toward.IsEmpty || _actors.PositionOf(id) is not { } from || _actors.PositionOf(toward) is not { } to) return;
        _actors.Face(id, Flat(to - from));
    }

    /// <summary>Turn on the spot the short way round, past the sides in between that the art has.</summary>
    private void TurnSlowly(StringName id, CutsceneActor actor, Vector2 toward, float seconds)
    {
        if (toward == Vector2.Zero || actor.Facing == Vector2.Zero) return;
        float from = actor.Facing.Angle(), turn = Mathf.AngleDifference(from, toward.Angle());
        CreateTween().TweenMethod(Callable.From<float>(share => _actors.Face(id, Vector2.FromAngle(from + turn * share))), 0f, 1f, seconds);
    }
}
