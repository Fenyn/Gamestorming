using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Combat;
using Ungilded.Gathering;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The leader's body at work. A swing stands him still up to its key picture, and there the square changes. Walking
/// ends the rest of it. On the move he also stands for a moment of the key picture.</summary>
public partial class FarmHands
{
    /// <summary>The clip of each action, for a leader whose art has it. A crop with a clip of its own has its id after the name.</summary>
    [Export] public Godot.Collections.Dictionary<FarmAction, StringName> Clips { get; set; } = new();

    /// <summary>The picture of the clip, from 0, in which the tool meets the ground.</summary>
    [Export] public Godot.Collections.Dictionary<FarmAction, int> KeyPictures { get; set; } = new();

    /// <summary>The clip of each tool that clears, and its key picture. A tool without one works at once.</summary>
    [Export] public Godot.Collections.Dictionary<string, StringName> ToolClips { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<string, int> ToolKeyPictures { get; set; } = new();

    /// <summary>Seconds between two blows on the same thing with the key held down.</summary>
    [Export] public float BlowSeconds { get; set; } = 0.35f;

    /// <summary>Seconds he stands after the key picture for a square he works on the move.</summary>
    [Export] public float PassingSeconds { get; set; } = 0.08f;

    /// <summary>Metres the ridges of tilled soil stand over the floor.</summary>
    [Export] public float SoilRise { get; set; } = 0.18f;

    private const string SideSuffix = "_side";

    private Action? _waiting;
    private GatherSpot? _struck;
    private float _rest;
    private FarmAction _repeats;
    private StringName _clip = "";
    private float _stands, _after;

    private BillboardSpriteAnimator? Body => Field.Walker?.Actor?.Sprite;

    /// <summary>Do the work of a swing that has not reached its key picture yet.</summary>
    public void Finish()
    {
        if (_waiting is not { } work) return;
        _waiting = null;
        work();
    }

    /// <summary>Start the swing. False when the work is to be done now.</summary>
    /// <param name="with">The crop picked or the kind of thing struck.</param>
    /// <param name="tool">The tool that clears.</param>
    private bool Begin(FarmAction action, string? with, Action work, string? tool = null)
    {
        if (Field.Walker is not { } leader || Body is not { } body || ClipOf(body, action, with, tool) is not { } clip) return false;
        int key = action == FarmAction.Clear ? ToolKeyPictures.GetValueOrDefault(tool ?? "") : KeyPictures.GetValueOrDefault(action);
        _after = leader.IsMoving ? PassingSeconds : 0f;
        leader.Planted = true;
        body.HeldPose = "";
        body.HoldPose(clip, stays: true);
        _clip = clip;
        _stands = BillboardSpriteAnimator.ClipSeconds(body.Pictures, $"{clip}{SideSuffix}", key);
        _waiting = work;
        return true;
    }

    private StringName? ClipOf(BillboardSpriteAnimator body, FarmAction action, string? with, string? tool)
    {
        if (action == FarmAction.Clear ? !ToolClips.TryGetValue(tool ?? "", out var clip) : !Clips.TryGetValue(action, out clip)) return null;
        foreach (string name in new[] { $"{clip}_{with}", clip!.ToString() })
            if (body.PicturesIn(name + SideSuffix) > 0) return name;
        return null;
    }

    /// <summary>At tilled soil the leader's boots and tool are drawn over its ridges.</summary>
    private void KeepOverSoil()
    {
        if (Field.Walker is not { } leader || Body is not { } body) return;
        var at = Flat(leader.GlobalPosition);
        float rise = IsTilled(at) || IsTilled(at + leader.Facing * Reach) ? SoilRise : 0f;
        if (body.GroundRise != rise) body.GroundRise = rise;
    }

    private bool IsTilled(Vector2 at) => Ground?.ToLocal(new Vector3(at.X, 0f, at.Y)) is { } here && State.Farm.At(Mathf.FloorToInt(here.X), Mathf.FloorToInt(here.Z)) != null;

    private void Swing(float delta, bool free)
    {
        _rest -= delta;
        if (_clip.IsEmpty || Field.Walker is not { } leader || Body is not { } body) return;
        _stands -= delta;
        if (_stands > 0f && free) return;
        Finish();
        if (_stands > -_after && free) return;
        leader.Planted = false;
        if (body.HeldPose == _clip && !body.ClipOver && free) return;
        if (body.HeldPose == _clip) body.HeldPose = "";
        _clip = "";
    }

    /// <summary>With the key held down, do the same work on each new square he comes to, and strike a spot until it gives.</summary>
    private void Repeat()
    {
        if (!Input.IsActionPressed(InputNames.Interact) && !Input.IsActionPressed(InputNames.FarmUse)) _repeats = FarmAction.None;
        if (_repeats == FarmAction.None || _waiting != null || _place != null || Field.CueOver != null) return;
        if (_thing != null)
        {
            if (_repeats == FarmAction.Clear && _thing.Data.Works(State.Pack.Held) && (_thing != _struck || _rest <= 0f)) UseHeld();
            return;
        }
        if (_square is (int x, int y) && State.ActionAt(x, y) == _repeats && State.CanWork(x, y)) UseHeld();
    }
}
