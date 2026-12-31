using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;

namespace Ungilded.World;

/// <summary>Plays a map's <see cref="MapScene"/>: the heroes and the map's figures take their marks, walk, strike and fall.</summary>
public partial class FieldScenes : Node3D
{
    private FieldInputs _inputs = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;
    private FieldRoamers _roamers = null!;
    private FieldPeople _people = null!;
    private FieldActors _actors = null!;

    internal void Wire(FieldInputs inputs, BuiltFloor floor, FieldParty party, FieldRoamers roamers, FieldPeople people, FieldActors actors)
    {
        _inputs = inputs;
        _floor = floor;
        _party = party;
        _roamers = roamers;
        _people = people;
        _actors = actors;
    }

    private OrbitCameraRig Camera => _inputs.Camera;

    /// <summary>A scene has ended before its beat did, and the camera is still in it.</summary>
    internal event Action? Closed;

    private const string AfterFight = ":after";

    private readonly List<MapScene> _scenes = new();
    private readonly HashSet<string> _fought = new();
    private WaveFightEnd? _fightEnd;
    private MapScene? _scene;

    internal MapScene? Playing => _scene;

    /// <summary>Before the landmarks of a new floor stand.</summary>
    internal void Forget()
    {
        _stands.Clear();
        _scenes.Clear();
        _scene = null;
    }

    internal void Adopt(FieldLandmark landmark)
    {
        _stands.AddRange(landmark.Stands);
        _scenes.AddRange(landmark.Scenes);
    }

    /// <summary>The story fight of <paramref name="beat"/> is over: its pack is gone, and the map's scene for after it plays next.</summary>
    /// <param name="end">Where it left everyone, if the scene goes on from there.</param>
    public void StoryFightOver(string beat, WaveFightEnd? end = null)
    {
        _fightEnd = end;
        _roamers.ClearPacks(beat);
        _fought.Add(beat);
    }

    /// <summary>Where each one of <paramref name="beat"/>'s talk stands who has a <see cref="FieldFigure.FightPlace"/>, in metres on the map.</summary>
    public IReadOnlyDictionary<int, (float X, float Z)> FightPlaces(string beat)
    {
        var places = new Dictionary<int, (float X, float Z)>();
        if (_scenes.FirstOrDefault(s => IsInstanceValid(s) && s.Beat == beat + AfterFight) is not { } map) return places;
        foreach (var figure in _people.LiveFigures.Where(f => f.Beat == beat && f.Present && f.FightPlace >= 0))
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
        scene.Prepare(_fightEnd, at => _floor.Ground?.HeightAt(at) ?? at.Y, _party.ClearFloor, FieldActors.ActorOf(_party.Companion)?.Sprite.Pictures, FieldActors.ActorOf(_party.Walker)?.Sprite.Pictures);
        foreach (var actor in _people.LiveFigures.Select(f => f.Actor).Append(FieldActors.ActorOf(_party.Companion))) actor?.Sprite.SetPale(scene.PaleEase, scene.KeyRimShare);
        // Nothing the Player wears or shows is as pale as the undead.
        FieldActors.ActorOf(_party.Walker)?.Sprite.SetPale(scene.PaleEase * 0.4f, scene.KeyRimShare);
        if (scene.Opening is { } opening) Play(opening);
        if (_fightEnd?.View is { } view)
        {
            var pivot = scene.ToGlobal(new Vector3(view.X, 0f, view.Z));
            pivot.Y = (_floor.Ground?.HeightAt(pivot) ?? pivot.Y) + view.Up;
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
        _actors.ForgetParts();
        _waiting.Clear();
        foreach (var hero in new Node3D?[] { _party.Walker, _party.Companion })
        {
            _actors.FinishApproach(hero);
            if (FieldActors.ActorOf(hero) is not { } actor) continue;
            actor.Visible = true;
            actor.Sprite.SetLying(LyingPose.None);
            actor.Sprite.HeldPose = "";
            actor.Sprite.SetPale(0f, 1f);
            actor.SetDepthPull(0f);
        }
        Closed?.Invoke();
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
}
