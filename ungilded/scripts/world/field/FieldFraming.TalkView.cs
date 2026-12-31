using System.Collections.Generic;
using System.Linq;
using Godot;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>What the camera looks at while the player talks to someone or reads a thing (<see cref="Combat.OrbitCameraRig.FrameTalk"/>):
/// the party, the one talked to and everyone else who speaks nearby.</summary>
public partial class FieldFraming
{
    /// <summary>The one talked to, for the dialogue camera. A thing does not widen the view.</summary>
    private IEnumerable<Vector3> TalkerInFrame()
    {
        if (Talk?.Person is { Actor: not null } person && IsInstanceValid(person)) yield return person.GlobalPosition + person.FrameOffset;
    }

    /// <summary>Metres from the leader within which someone who speaks is taken into the view.</summary>
    [Export] public float TalkViewReach { get; set; } = 7f;

    private bool _talkView;

    /// <summary>The camera is close to those who talk: from the first line of a story talk, or since a cue that goes closer.</summary>
    private bool _closeTalk;

    /// <summary>The leader is still on the way to the one they talk to. The view is that of the two together.</summary>
    private bool _meets;

    /// <summary>Show those in the talk under way clear of the text box. The party HP rows are off until <see cref="ReleaseDialogue"/>.</summary>
    /// <param name="close">A story talk (<see cref="TalkEntry.FramesClose"/>): the camera closes in on them.</param>
    public void FrameTalk(bool close = false)
    {
        if (PartyHp is { } rows) rows.Quiet = true;
        if (_scenes.Playing != null || FrameDrowned()) return;
        _talkView = true;
        _closeTalk |= close;
        LookAtTalk();
    }

    /// <summary>Show the two together while the leader still walks up to the one they talk to.</summary>
    internal void FrameMeeting(bool close)
    {
        _meets = true;
        FrameTalk(close);
        _meets = false;
    }

    public void FrameQuiet(float metres)
    {
        if (_talkView) Camera.FrameQuiet(metres);
    }

    /// <summary>Go closer to those who talk, until <see cref="ReleaseDialogue"/>.</summary>
    public void FrameClose(float metres, double seconds)
    {
        if (_scenes.Playing != null || TalkBox() is not { } box) return;
        _talkView = _closeTalk = true;
        Camera.FrameClose(box.GetCenter(), metres, seconds);
    }

    internal void LookAtTalk()
    {
        if (!_talkView) return;
        if (!_closeTalk)
        {
            Camera.FrameTalk(TalkersNear().ToList());
            return;
        }
        if (TalkBox() is not { } box) return;
        Camera.FrameTalkClose(box.GetCenter(), _meets ? 0f : new Vector2(box.Size.X, box.Size.Z).Length());
    }

    private Aabb? TalkBox()
    {
        var all = TalkersNear().ToList();
        if (all.Count == 0) return null;
        var box = new Aabb(all[0], Vector3.Zero);
        foreach (var at in all) box = box.Expand(at);
        return box;
    }

    private IEnumerable<Vector3> TalkersNear()
    {
        if (_party.Walker is not { } leader) yield break;
        var from = leader.GlobalPosition;
        yield return from;
        foreach (var friend in _party.Followers.Where(f => !f.Posted && Near(f.GlobalPosition))) yield return friend.GlobalPosition;
        foreach (var at in TalkerInFrame()) yield return at;
        foreach (var guest in _people.Guests.Where(g => Near(g.GlobalPosition))) yield return guest.GlobalPosition;
        foreach (var speaker in Talk?.Entry.Sequence?.Lines.Select(line => line.Speaker).Distinct() ?? Enumerable.Empty<string>())
            if (_actors.HeroOf(speaker) is { Visible: true } actor && Near(actor.GlobalPosition)) yield return actor.GlobalPosition;

        bool Near(Vector3 at) => Flat(at - from).Length() <= TalkViewReach;
    }
}
