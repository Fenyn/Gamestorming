using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Content;
using Ungilded.Story;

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
public partial class FieldSegment
{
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
        if (_scene != null || FrameDrowned()) return;
        if (FiguresInFrame() is { Count: > 0 } figures)
        {
            Camera.FrameDialogue(Figures().Concat(figures).ToList());
            return;
        }
        var pack = SteppedOutPacks;
        if (pack.Count == 0)
        {
            var ahead = waiting ? PackFigures().ToList() : new List<Vector3>();
            if (ahead.Count == 0)
            {
                // Someone who comes in later widens the view.
                if (waiting && !LiveFigures.Any(f => f.InFrame && _screens.Keys.Any(id => BeatPlayed(id, f.Beat)))) FrameTalk(close: true);
                else Camera.FrameDialogue();
                return;
            }
            Camera.FrameDialogue(Figures().Concat(ahead).ToList());
            Camera.LowerDialogue();
            return;
        }
        Camera.FrameDialogue(Figures().Concat(pack.Select(p => p.Standing)).ToList());
    }

    /// <summary>Give the camera back to the player after a dialogue or a contact, clear the cut and put
    /// away what the heroes hold.</summary>
    public void ReleaseDialogue()
    {
        _talkView = _closeTalk = false;
        if (_scene != null) return;
        foreach (var hero in _followers.Select(ActorOf).Prepend(ActorOf(Walker)))
            if (hero != null && !HeldInMoment(hero.Sprite.HeldPose)) hero.Sprite.HeldPose = "";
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
        var leader = _leader?.GlobalPosition ?? Camera.GlobalPosition;
        var point = _roamerOfFight.TryGetValue(fight.Id, out var roamer) && IsInstanceValid(roamer)
            ? (leader + roamer.GlobalPosition) / 2f
            : leader;
        return ContactAsync(point);
    }

    /// <summary>The contact before the story fight of <paramref name="beat"/>: the centre of its
    /// pack, or the leader when the pack is gone.</summary>
    public Task ContactAsync(string beat)
    {
        var pack = PacksFor(beat);
        var point = pack.Count > 0
            ? pack.Aggregate(Vector3.Zero, (sum, p) => sum + p.Standing) / pack.Count
            : _leader?.GlobalPosition ?? Camera.GlobalPosition;
        return ContactAsync(point);
    }

    private Task ContactAsync(Vector3 point)
    {
        foreach (var roamer in _roamers) roamer.Actor?.Freeze(true);
        foreach (var pack in _packs) pack.Freeze();
        foreach (var figure in LiveFigures.Where(f => f.Present && f.FightPlace >= 0)) figure.Actor?.Freeze(true);
        GD.Print($"[FieldSegment] contact at {point}");
        ContactStarted?.Invoke(point);
        ContactCut.Play(Camera.Camera, point, ContactFlashAlpha, ContactFlashSeconds, ContactPushSeconds);
        return Camera.PushToward(point, ContactPushShare, ContactPushSeconds);
    }
}
