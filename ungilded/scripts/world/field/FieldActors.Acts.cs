using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A stretch of a talk that people act out without words: waits for a picture of a clip, the camera's own view, and the cut to its end.</summary>
public partial class FieldActors
{
    private sealed class PictureWait
    {
        public required StringName Id, Clip;
        public required int[] Pictures;
        public required Action Then;
        public double Left;
        public int Last = -1;
    }

    private readonly List<ClipThing> _clipThings = new();
    private readonly List<PictureWait> _pictureWaits = new();

    /// <summary>Goes up with each cut, so that what was still to come before it does not play.</summary>
    private int _act;

    public bool WhenPicture(StringName id, StringName clip, int[] pictures, float atMost, Action then)
    {
        if (ActorOf(ActorNode(id))?.Sprite is not { } sprite) return false;
        _pictureWaits.Add(new PictureWait { Id = id, Clip = clip, Pictures = pictures, Then = then, Left = atMost, Last = sprite.DrawnClip == clip ? sprite.DrawnFrame : -1 });
        return true;
    }

    internal void KeepPictureWaits(double delta)
    {
        foreach (var wait in _pictureWaits.ToList())
        {
            wait.Left -= delta;
            var sprite = ActorOf(ActorNode(wait.Id))?.Sprite;
            int now = sprite?.DrawnClip == wait.Clip ? sprite.DrawnFrame : -1;
            bool comes = now != wait.Last && wait.Pictures.Contains(now);
            wait.Last = now;
            if (!comes && wait.Left > 0) continue;
            _pictureWaits.Remove(wait);
            wait.Then();
        }
    }

    public bool StandAt(StringName id, StringName mark)
    {
        if (_marks.FirstOrDefault(m => m.MarkId == mark) is not { } place || ActorNode(id) is not { } node) return false;
        if (node is WardPerson { Actor: not null } person)
        {
            person.WalkIn(place.GlobalPosition, place.Facing, () => { }, "", 0f);
            person.FinishWay();
            return true;
        }
        if (node is not (PartyWalker or Follower)) return false;
        FieldParty.Place(node, place.GlobalPosition with { Y = node.GlobalPosition.Y });
        Turn(node, place.Facing);
        return true;
    }

    public bool SwingView(StringName mark, float yaw, float pitch, float metres, double seconds)
    {
        if (mark.IsEmpty)
        {
            Camera.SwingBack(seconds);
            return true;
        }
        if (_marks.FirstOrDefault(m => m.MarkId == mark) is not { } place) return false;
        Camera.SwingTo(place.GlobalPosition, yaw, pitch, metres, seconds);
        return true;
    }

    public void DropActs()
    {
        _act++;
        _later = 0;
        _arrivals.Clear();
        _runs.Clear();
        _pictureWaits.Clear();
        foreach (var hero in _approaches.Keys.ToList()) FinishApproach(hero);
        foreach (var person in _people.ByReach.Values.Where(IsInstanceValid)) person.DropWay();
        foreach (var hero in new[] { ActorOf(_party.Walker), ActorOf(_party.Companion) })
            if (hero != null) hero.Sprite.HeldPose = "";
        RestClipThings();
    }

    /// <summary>Take in what the talks of a new floor move: things, marks, and things that follow a clip.</summary>
    internal void WireThings()
    {
        _things.AddRange(_floor.OnMaps<StepThing>(StepThing.Group).Select(found => found.Node));
        _marks.AddRange(_floor.OnMaps<TalkMark>(TalkMark.Group).Select(found => found.Node));
        _clipThings.AddRange(_floor.OnMaps<ClipThing>(ClipThing.Group).Select(found => found.Node));
        foreach (var thing in _clipThings) thing.Worker = () => ActorOf(ActorNode(thing.HeroId))?.Sprite;
    }

    /// <summary>A talk is over: nobody goes on with its clips.</summary>
    internal void EndActs()
    {
        _runs.Clear();
        _pictureWaits.Clear();
        RestClipThings();
    }

    /// <summary>Things that follow a clip go back to how they lie when nobody uses them.</summary>
    private void RestClipThings()
    {
        foreach (var thing in _clipThings.Where(IsInstanceValid)) thing.Rest();
    }
}
