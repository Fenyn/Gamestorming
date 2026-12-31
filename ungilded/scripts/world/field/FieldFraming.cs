using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Story;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// The field's staging around story beats and fights. A dialogue frames the party, and with it the
/// story pack that stepped out for the beat when there is one. The contact that starts a fight
/// holds the creatures' sprites on their frame, pushes the camera <see cref="ContactPushShare"/> of
/// the way toward where the two sides meet over <see cref="ContactPushSeconds"/>, and runs the
/// battle cut on that point (<see cref="ContactCut"/>): an exposure flash at
/// <see cref="ContactFlashAlpha"/> gone in <see cref="ContactFlashSeconds"/>, and the zoom blur
/// and vignette over the push. The host then brings the black up. The party is already held by the
/// host. <see cref="ReleaseDialogue"/> gives the camera back after either and clears the cut.
/// </summary>
public partial class FieldFraming : Node3D
{
    private FieldInputs _inputs = null!;
    private PartyHold _hold = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;
    private FieldRoamers _roamers = null!;
    private FieldPeople _people = null!;
    private FieldOverhead _overhead = null!;
    private FieldActors _actors = null!;
    private FieldScenes _scenes = null!;

    internal void Wire(FieldInputs inputs, PartyHold hold, BuiltFloor floor, FieldParty party, FieldRoamers roamers, FieldPeople people, FieldOverhead overhead, FieldActors actors, FieldScenes scenes)
    {
        _inputs = inputs;
        _hold = hold;
        _floor = floor;
        _party = party;
        _roamers = roamers;
        _people = people;
        _overhead = overhead;
        _actors = actors;
        _scenes = scenes;
    }

    private TerrainStage Stage => _inputs.Stage;
    private OrbitCameraRig Camera => _inputs.Camera;
    private FieldPartyHp? PartyHp => GetNodeOrNull<FieldPartyHp>("%PartyHp");

    /// <summary>The talk under way, as <see cref="FieldTalk"/> set it.</summary>
    internal CurrentTalk? Talk { get; set; }

    /// <summary>Everyone the dialogue camera has to take in: those of the beat now playing who are there or on their way in.</summary>
    private List<Vector3> FiguresInFrame() => _people.LiveFigures
        .Where(f => f.InFrame && f.Present && _floor.Screens.Keys.Any(id => _people.BeatPlayed(id, f.Beat)))
        .Select(f => f.GlobalPosition + f.FrameOffset).Concat(TalkerInFrame()).ToList();

    public bool Enter(StringName id, float seconds)
    {
        var all = _people.LiveFigures.Where(f => f.ActorId == id).ToList();
        foreach (var figure in all) figure.Enter(seconds);
        // The view widens to whoever comes in.
        if (_scenes.Playing == null && !_talkView && Camera.DialogueFramed && all.Any(f => f.InFrame)) Camera.FrameDialogue(_party.Figures().Concat(FiguresInFrame()).ToList());
        return all.Count > 0;
    }

    /// <summary>Share of the way from the camera to the contact point it moves before a fight.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float ContactPushShare { get; set; } = 0.25f;

    [Export] public float ContactPushSeconds { get; set; } = 0.35f;

    /// <summary>Strength the flash starts at: an exposure pulse (battle_cut.gdshader's flash_gain),
    /// so black stays black and 0.07 multiplies the light by 1.42.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float ContactFlashAlpha { get; set; } = 0.07f;

    /// <summary>Seconds the flash takes to fade.</summary>
    [Export] public float ContactFlashSeconds { get; set; } = 0.1f;

    /// <summary>The flash, zoom blur and vignette the contact shows.</summary>
    public BattleCut ContactCut => GetNode<BattleCut>("%BattleCut");

    /// <summary>Fires with the contact point as a contact starts.</summary>
    public event Action<Vector3>? ContactStarted;

    /// <summary>Frame a dialogue on the party and on the pack that stepped out last, if it still stands.
    /// With <paramref name="waiting"/>, a pack that still waits in the lit room is framed too, from a
    /// lower camera, and with none the camera closes in on the party. The party HP rows are off until <see cref="ReleaseDialogue"/>.</summary>
    public void FrameDialogue(bool waiting = false)
    {
        if (PartyHp is { } rows) rows.Quiet = true;
        // A scene sets its own view.
        if (_scenes.Playing != null || FrameDrowned()) return;
        if (FiguresInFrame() is { Count: > 0 } figures)
        {
            Camera.FrameDialogue(_party.Figures().Concat(figures).ToList());
            return;
        }
        var pack = _roamers.SteppedOutPacks;
        if (pack.Count == 0)
        {
            var ahead = waiting ? _roamers.PackFigures().ToList() : new List<Vector3>();
            if (ahead.Count == 0)
            {
                // Someone who comes in later widens the view.
                if (waiting && !_people.LiveFigures.Any(f => f.InFrame && _floor.Screens.Keys.Any(id => _people.BeatPlayed(id, f.Beat)))) FrameTalk(close: true);
                else Camera.FrameDialogue();
                return;
            }
            Camera.FrameDialogue(_party.Figures().Concat(ahead).ToList());
            Camera.LowerDialogue();
            return;
        }
        Camera.FrameDialogue(_party.Figures().Concat(pack.Select(p => p.Standing)).ToList());
    }

    /// <summary>Give the camera back to the player after a dialogue or a contact, clear the cut and put
    /// away what the heroes hold.</summary>
    public void ReleaseDialogue()
    {
        _talkView = _closeTalk = false;
        if (_scenes.Playing != null) return;
        foreach (var hero in _party.Followers.Select(FieldActors.ActorOf).Prepend(FieldActors.ActorOf(_party.Walker)))
            if (hero != null && !_people.HeldInMoment(hero.Sprite.HeldPose)) hero.Sprite.HeldPose = "";
        if (PartyHp is { } rows) rows.Quiet = false;
        Camera.ReleaseHold();
        Camera.ReleaseDialogue();
        HardenCamera(SoftBlendSeconds);
        // A field without fights has no cut.
        GetNodeOrNull<BattleCut>("%BattleCut")?.Clear();
    }

    /// <summary>The contact before a roamer fight: where the leader and the roamer that touched meet.</summary>
    public Task ContactAsync(FieldEncounter fight)
    {
        var leader = _party.Leader?.GlobalPosition ?? Camera.GlobalPosition;
        return ContactAsync(_roamers.PlaceOf(fight) is { } roamer ? (leader + roamer) / 2f : leader);
    }

    /// <summary>The contact before the story fight of <paramref name="beat"/>: the centre of its
    /// pack, or the leader when the pack is gone.</summary>
    public Task ContactAsync(string beat)
    {
        var pack = _roamers.PacksFor(beat);
        var point = pack.Count > 0
            ? pack.Aggregate(Vector3.Zero, (sum, p) => sum + p.Standing) / pack.Count
            : _party.Leader?.GlobalPosition ?? Camera.GlobalPosition;
        return ContactAsync(point);
    }

    private Task ContactAsync(Vector3 point)
    {
        _roamers.FreezeSprites();
        foreach (var figure in _people.LiveFigures.Where(f => f.Present && f.FightPlace >= 0)) figure.Actor?.Freeze(true);
        GD.Print($"[FieldSegment] contact at {point}");
        ContactStarted?.Invoke(point);
        ContactCut.Play(Camera.Camera, point, ContactFlashAlpha, ContactFlashSeconds, ContactPushSeconds);
        return Camera.PushToward(point, ContactPushShare, ContactPushSeconds);
    }
}
