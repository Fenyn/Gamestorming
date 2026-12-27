using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Audio;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Fx;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>Plays a map's <see cref="MapScene"/>: the heroes and the map's figures take their marks, walk, strike and fall.</summary>
public partial class FieldSegment
{
    private const string AfterFight = ":after";

    private readonly List<MapScene> _scenes = new();
    private readonly HashSet<string> _fought = new();
    private WaveFightEnd? _fightEnd;
    private readonly Dictionary<string, StringName> _voices = new();
    private MapScene? _scene;

    /// <summary>The story fight of <paramref name="beat"/> is over: its pack is gone, and the map's scene for after it plays next.</summary>
    /// <param name="end">Where it left everyone, if the scene goes on from there.</param>
    public void StoryFightOver(string beat, WaveFightEnd? end = null)
    {
        _fightEnd = end;
        ClearPacks(beat);
        _fought.Add(beat);
    }

    /// <summary>Where each one of <paramref name="beat"/>'s talk stands who has a <see cref="FieldFigure.FightPlace"/>, in metres on the map.</summary>
    public IReadOnlyDictionary<int, (float X, float Z)> FightPlaces(string beat)
    {
        var places = new Dictionary<int, (float X, float Z)>();
        if (_scenes.FirstOrDefault(s => IsInstanceValid(s) && s.Beat == beat + AfterFight) is not { } map) return places;
        foreach (var figure in LiveFigures.Where(f => f.Beat == beat && f.Present && f.FightPlace >= 0))
        {
            var at = map.ToLocal(figure.Actor?.GlobalPosition ?? figure.GlobalPosition);
            places[figure.FightPlace] = (at.X, at.Z);
        }
        GD.Print("[FieldSegment] fight places " + string.Join(", ", places.Select(p => $"{p.Key}: {p.Value.X:0.0} {p.Value.Z:0.0}")));
        return places;
    }

    /// <summary>Set the scene of <paramref name="beat"/> while the screen is black, or while a still of the fight stands over it. False when the map
    /// has none.</summary>
    private async Task<bool> OpenSceneAsync(string beat)
    {
        string id = _fought.Contains(beat) ? beat + AfterFight : beat;
        if (_scenes.FirstOrDefault(s => IsInstanceValid(s) && s.Beat == id) is not { } scene) return false;
        _scene = scene;
        scene.Prepare(_fightEnd, at => Ground?.HeightAt(at) ?? at.Y, ClearFloor, ActorOf(Companion)?.Sprite.Pictures, ActorOf(Walker)?.Sprite.Pictures);
        foreach (var actor in LiveFigures.Select(f => f.Actor).Append(ActorOf(Companion))) actor?.Sprite.SetPale(scene.PaleEase, scene.KeyRimShare);
        // Nothing the Player wears or shows is as pale as the undead.
        ActorOf(Walker)?.Sprite.SetPale(scene.PaleEase * 0.4f, scene.KeyRimShare);
        if (scene.Opening is { } opening) Play(opening);
        if (_fightEnd?.View is { } view)
        {
            var pivot = scene.ToGlobal(new Vector3(view.X, 0f, view.Z));
            pivot.Y = (Ground?.HeightAt(pivot) ?? pivot.Y) + view.Up;
            Camera.JoinFrom(new CameraPose(pivot, view.Yaw, view.Pitch, view.Distance), new Vector2(view.ShiftX, view.ShiftY), scene.JoinSeconds);
            // Its lights and its first pictures are up before the still goes.
            for (int i = 0; i < 2; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return true;
        }
        await ToSignal(GetTree().CreateTimer(scene.OpeningSeconds), SceneTreeTimer.SignalName.Timeout);
        return true;
    }

    public bool PlayStep(StringName id)
    {
        if (_scene?.Step(id) is not { } step) return false;
        Play(step);
        return true;
    }

    public float StepSeconds(StringName id) => _scene?.Step(id)?.Length ?? 0f;

    /// <summary>The last line is over: play the scene's closing step up to the fade.</summary>
    public async Task PlayOutAsync()
    {
        if (_scene is not { Closing: { } closing } scene) return;
        Play(closing);
        await ToSignal(GetTree().CreateTimer(scene.ClosingSeconds), SceneTreeTimer.SignalName.Timeout);
    }

    /// <summary>End a scene the field outlived: both heroes stand, and the camera is the player's again.</summary>
    public void CloseScene()
    {
        if (_scene == null) return;
        _scene = null;
        _voices.Clear();
        _doubles.Clear();
        _waiting.Clear();
        foreach (var hero in new Node3D?[] { Walker, Companion })
        {
            FinishApproach(hero);
            if (ActorOf(hero) is not { } actor) continue;
            actor.Visible = true;
            actor.Sprite.SetLying(LyingPose.None);
            actor.Sprite.HeldPose = "";
            actor.Sprite.SetPale(0f, 1f);
            actor.SetDepthPull(0f);
        }
        ReleaseDialogue();
    }

    /// <summary>From now on <paramref name="id"/> speaks the lines of <paramref name="speaker"/>.</summary>
    public bool Voice(string speaker, StringName id)
    {
        _voices[speaker] = id;
        return true;
    }

    private void Play(SceneStep step)
    {
        if (step.View is { } view) Camera.FrameDialogue(view.GlobalPosition, step.ViewDistance);
        // The marks come first, so that whoever turns to someone finds them in place.
        var moves = step.Moves.Where(m => m.When == SceneWhen.Always || m.When == SceneWhen.PlayerFell == (_fightEnd?.PlayerFell == true)).ToList();
        foreach (var move in moves.OrderBy(m => m.At).ThenBy(m => m.Act == SceneAct.Stand ? 0 : 1))
        {
            if (move.At <= 0f) Do(move);
            else After(move.At, () => Do(move));
        }
        foreach (var move in moves)
            if (move is { Act: SceneAct.Stand, At: <= 0f }) TurnTo(move.Actor, move.Toward);
    }

    private void After(float seconds, Action act)
    {
        var scene = _scene;
        GetTree().CreateTimer(seconds).Timeout += () =>
        {
            if (IsInstanceValid(this) && _scene == scene && IsInstanceValid(scene)) act();
        };
    }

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
            if (thing.Visible && Ground?.HeightAt(thing.GlobalPosition) is { } floor) thing.GlobalPosition = thing.GlobalPosition with { Y = floor };
            return;
        }
        if (ActorNode(move.Actor) is not { } person || ActorOf(person) is not { } actor) return;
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
                if (move.Eases > 0f) TurnSlowly(move.Actor, actor, PositionOf(move.Toward) is { } seen ? Flat(seen - person.GlobalPosition) : Flat(-move.GlobalBasis.Z), move.Eases);
                else if (move.Toward.IsEmpty) Face(move.Actor, Flat(-move.GlobalBasis.Z));
                else TurnTo(move.Actor, move.Toward);
                break;
            case SceneAct.Grip:
                actor.Sprite.SetHolding(true);
                break;
            case SceneAct.Bite:
                Blow(actor.Sprite, move, () => Bitten(actor.Sprite, move.Other));
                break;
            case SceneAct.Slay:
                Blow(actor.Sprite, move, () => Slain(FigureOf(move.Other)));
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
                if (ActorOf(ActorNode(move.Other)) is not { } bearer) break;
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
        float metres = _approaches.TryGetValue(person, out var approach) ? Flat(approach.End - person.GlobalPosition).Length() : 0f;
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

    /// <summary>Who acts under a name in place of the one it belongs to.</summary>
    private readonly Dictionary<StringName, StringName> _doubles = new();

    private void TakePlace(Node3D person, SceneMove move)
    {
        if (person is not FieldFigure figure || ActorNode(move.Other) is not { } first || ActorOf(first) is not { } body || first == person) return;
        FinishApproach(first);
        figure.StandAt(first.GlobalPosition, body.Facing);
        body.Visible = false;
        if (figure.Actor is { } own) own.Sprite.Layers = body.Sprite.Layers;
        _doubles[move.Other] = move.Actor;
    }

    private void StandOn(Node3D person, SceneMove move)
    {
        var ahead = Flat(-move.GlobalBasis.Z);
        if (person is FieldFigure figure) figure.StandAt(move.GlobalPosition, ahead);
        else
        {
            FinishApproach(person);
            Place(person, move.GlobalPosition);
            Turn(person, ahead);
            if (ActorOf(person) is { } actor) actor.Visible = true;
        }
    }

    private void Go(Node3D person, SceneMove move, bool backwards = false)
    {
        var end = move.GlobalPosition;
        var from = PositionOf(move.Actor) ?? end;
        var facing = move.Toward.IsEmpty || PositionOf(move.Toward) is not { } other ? backwards ? Flat(-move.GlobalBasis.Z) : Flat(end - from) : Flat(other - end);
        if (person is FieldFigure figure && (move.Eases > 0f || move.StartsOn >= 0))
        {
            float metres = Flat(end - (figure.Actor?.GlobalPosition ?? end)).Length();
            if (metres > 0.03f) figure.GoEased(end, new WalkPace(metres, move.Speed, move.Eases), facing, move.Clip, move.ClipSpeed, move.EndsOn, move.StaysOn, backwards, move.StartsOn);
        }
        else if (person is FieldFigure walker) walker.Go(end, move.Speed, facing, move.Clip, backwards);
        else if (!WalkTo(person, end, facing, move.Speed, backwards, move.Eases)) { Place(person, end); Turn(person, facing); }
        // Kept while the walk lasts, and taken when it ends.
        if (!move.Then.IsEmpty) ActorOf(person)?.Sprite.HoldPose(move.Then, stays: true);
    }

    /// <summary>The hit of a blow from <see cref="SceneMove.Other"/>, which drives a hero to the mark.</summary>
    private void Struck(Node3D person, SceneMove move)
    {
        if (_scene is not { } scene || PositionOf(move.Other) is not { } from) return;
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
        FinishApproach(person);
        var end = move.GlobalPosition;
        void Shift(float share)
        {
            var at = start.Lerp(end, share);
            person.GlobalPosition = at with { Y = Ground?.HeightAt(at) ?? at.Y };
        }
        if (!move.Clip.IsEmpty && scene.FallSteps.Length > 0 && ActorOf(person)?.Sprite is { } sprite)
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

    private void TurnTo(StringName id, StringName toward)
    {
        if (toward.IsEmpty || PositionOf(id) is not { } from || PositionOf(toward) is not { } to) return;
        Face(id, Flat(to - from));
    }

    /// <summary>Turn on the spot the short way round, past the sides in between that the art has.</summary>
    private void TurnSlowly(StringName id, CutsceneActor actor, Vector2 toward, float seconds)
    {
        if (toward == Vector2.Zero || actor.Facing == Vector2.Zero) return;
        float from = actor.Facing.Angle(), turn = Mathf.AngleDifference(from, toward.Angle());
        CreateTween().TweenMethod(Callable.From<float>(share => Face(id, Vector2.FromAngle(from + turn * share))), 0f, 1f, seconds);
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
        if (_scene is not { } scene || ActorOf(ActorNode(id)) is not { } victim) return;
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
