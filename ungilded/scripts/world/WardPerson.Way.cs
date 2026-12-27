using System;
using Godot;

namespace Ungilded.World;

/// <summary>Their walks inside a talk. Once it is over they go back to their own place and take up their work.</summary>
public partial class WardPerson
{
    private Stop? _way;
    private Action? _arrived;
    private bool _strayed;
    private StringName _wayClip = "";
    private float _wayClipSpeed;

    /// <summary>True while they walk to a place of the talk.</summary>
    public bool OnWay => _way != null;

    /// <summary>What is left of that walk.</summary>
    public float WaySeconds => _way is { } way ? (Plane(way.At) - Plane(GlobalPosition)).Length() / WalkSpeed : 0f;

    /// <summary>Walk to a place of the talk, with <paramref name="clip"/> or, when that is empty, as usual.</summary>
    public void WalkIn(Vector3 at, Vector2 facing, Action arrived, StringName clip, float clipSpeed)
    {
        FinishWay();
        (_wayClip, _wayClipSpeed) = clip.IsEmpty ? (WalkClip, WalkClipSpeed) : (clip, clipSpeed);
        (_talking, _strayed) = (true, true);
        _way = new Stop(OnGround(at), facing, "");
        _arrived = arrived;
    }

    /// <summary>Stand at the end of the walk under way.</summary>
    public void FinishWay()
    {
        if (_way is not { } way || Actor is not { } actor) return;
        var arrived = _arrived;
        (_way, _arrived, _walking) = (null, null, false);
        GlobalPosition = way.At;
        actor.Sprite.SetPace(false, 0f, 0f);
        actor.Sprite.WalkClip = "";
        Rest("");
        Face(way.Facing);
        arrived?.Invoke();
    }

    /// <summary>The same, with nothing that was to follow the walk.</summary>
    public void DropWay()
    {
        _arrived = null;
        FinishWay();
    }

    /// <summary>After a talk that moved them they walk home. False when none did.</summary>
    private bool GoHome()
    {
        if (!_strayed) return false;
        (_way, _arrived, _strayed, _settled) = (null, null, false, false);
        return true;
    }
}
