using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Combat;
using Ungilded.Gathering;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The kind of work a swing is.</summary>
public enum FarmWork { Hoe, WateringCan, Scythe, Pickaxe, Axe, Sow, Pick, Refill, Pet }

/// <summary>What was pressed: the interact key, or the use button.</summary>
internal enum FarmPress { None, Key, Use }

/// <summary>The leader's body at work, one swing at a time. The blow lands at the clip's key picture, and the next swing waits for its end.
/// The leader stands still until just after the blow. Walking then cuts the rest of the clip, but not the wait.</summary>
public partial class FarmHands
{
    /// <summary>The clip of each action, for a leader whose art has it. A crop with a clip of its own has its id after the name.</summary>
    [Export] public Godot.Collections.Dictionary<FarmAction, StringName> Clips { get; set; } = new();

    /// <summary>The picture of the clip, from 0, in which the tool meets the ground.</summary>
    [Export] public Godot.Collections.Dictionary<FarmAction, int> KeyPictures { get; set; } = new();

    /// <summary>The clip of each tool that clears, and its key picture. A tool without one works at once.</summary>
    [Export] public Godot.Collections.Dictionary<string, StringName> ToolClips { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<string, int> ToolKeyPictures { get; set; } = new();

    /// <summary>The kind of work of each tool that clears, and of each action on a square.</summary>
    [Export] public Godot.Collections.Dictionary<string, FarmWork> ToolWorks { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<FarmAction, FarmWork> SquareWorks { get; set; } = new();

    /// <summary>Seconds a swing takes that has no clip, and the same for the bare hand.</summary>
    [Export] public float BlowSeconds { get; set; } = 0.5f;
    [Export] public float BareSeconds { get; set; } = 0.25f;

    /// <summary>A press this many seconds before the end of a swing starts the next one. An earlier press does nothing.</summary>
    [Export] public float BufferSeconds { get; set; } = 0.2f;

    /// <summary>Seconds the leader still stands after the blow.</summary>
    [Export] public float PlantSeconds { get; set; } = 0.1f;

    /// <summary>Metres the ridges of tilled soil stand over the floor.</summary>
    [Export] public float SoilRise { get; set; } = 0.18f;

    /// <summary>Asked before each swing. False stops it before the leader moves.</summary>
    public Func<FarmWork, bool>? MaySwing { get; set; }

    /// <summary>The blow of a swing fell, once for each swing, with whether it did anything.</summary>
    public event Action<FarmWork, bool>? Spent;

    private const string SideSuffix = "_side";

    private Func<bool>? _blow;
    private FarmWork _work;
    private FarmAction _repeats;
    private FarmPress _next;
    private StringName _clip = "";
    private float _toBlow, _toEnd;
    private bool _planted;

    private BillboardSpriteAnimator? Body => Field.Party.Walker?.Actor?.Sprite;

    /// <summary>A swing is under way.</summary>
    public bool Swinging => _toEnd > 0f;

    /// <summary>End the swing now, with its blow if that has not fallen yet. For when something else takes the leader or the map goes.</summary>
    public void Finish()
    {
        (_toEnd, _next, _repeats) = (0f, FarmPress.None, FarmAction.None);
        Fall();
        LetGo();
    }

    public override void _ExitTree() => Finish();

    /// <summary>The blow lands, once.</summary>
    private void Fall()
    {
        if (_blow is not { } blow) return;
        _blow = null;
        bool did = blow();
        Spent?.Invoke(_work, did);
    }

    /// <summary>Start a swing.</summary>
    /// <param name="with">The crop picked or the kind of thing struck.</param>
    /// <param name="tool">The tool that clears.</param>
    /// <param name="blow">Does the work. False when there was nothing left to do.</param>
    private void Begin(FarmWork work, FarmAction action, string? with, string? tool, Func<bool> blow)
    {
        if (MaySwing?.Invoke(work) == false || Field.Party.Walker is not { } leader) return;
        FaceTarget(leader);
        (_work, _blow, _repeats) = (work, blow, action);
        if (Body is not { } body || ClipOf(body, action, with, tool) is not { } clip)
        {
            _toEnd = tool == null ? BareSeconds : BlowSeconds;
            Fall();
            return;
        }
        int key = action == FarmAction.Clear ? ToolKeyPictures.GetValueOrDefault(tool ?? "") : KeyPictures.GetValueOrDefault(action);
        _planted = leader.Planted = true;
        body.HeldPose = "";
        body.HoldPose(clip, stays: true);
        _clip = clip;
        string side = $"{clip}{SideSuffix}";
        (_toBlow, _toEnd) = (BillboardSpriteAnimator.ClipSeconds(body.Pictures, side, key), BillboardSpriteAnimator.ClipSeconds(body.Pictures, side));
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
        if (Field.Party.Walker is not { } leader || Body is not { } body) return;
        float rise = Mathf.Max(RiseAt(Flat(leader.GlobalPosition)), RiseAt(AimedMiddle));
        if (body.GroundRise != rise) body.GroundRise = rise;
    }

    /// <summary>Metres the soil stands over the floor at a point, seen from above.</summary>
    public float RiseAt(Vector2 at) =>
        Ground?.ToLocal(new Vector3(at.X, 0f, at.Y)) is { } here && State.Farm.At(Mathf.FloorToInt(here.X), Mathf.FloorToInt(here.Z)) != null ? SoilRise : 0f;

    private void Swing(float delta, bool free)
    {
        if (!Swinging) return;
        if (!free)
        {
            Finish();
            return;
        }
        (_toBlow, _toEnd) = (_toBlow - delta, _toEnd - delta);
        if (_toBlow <= 0f || !Swinging) Fall();
        if (_toBlow <= -PlantSeconds || !Swinging) Unplant();
        if (!Swinging) LetGo();
    }

    private void Unplant()
    {
        if (_planted && Field.Party.Walker is { } leader) leader.Planted = false;
        _planted = false;
    }

    /// <summary>The leader stands or walks as usual again.</summary>
    private void LetGo()
    {
        Unplant();
        if (!_clip.IsEmpty && Body is { } body && body.HeldPose == _clip) body.HeldPose = "";
        _clip = "";
    }

    /// <summary>Do what was pressed, or keep it for the end of the swing when that is near.</summary>
    private void Take(FarmPress press)
    {
        if (!Swinging) Act(press);
        else if (_toEnd <= BufferSeconds) _next = press;
    }

    /// <summary>Once the hands are free, do the press that waited, or with a button held down the same work again where it can be done.</summary>
    private void GoOn()
    {
        bool uses = Input.IsActionPressed(InputNames.FarmUse);
        if (!uses && !Input.IsActionPressed(InputNames.Interact)) _repeats = FarmAction.None;
        if (Swinging) return;
        if (_next != FarmPress.None)
        {
            var press = _next;
            _next = FarmPress.None;
            Act(press);
            return;
        }
        if (_repeats == FarmAction.None || !uses && (_person || _place != null || Field.Interactions.KeyTarget() != null)) return;
        var same = _repeats;
        if (_thing != null ? same == FarmAction.Clear && _thing.Data.Works(State.Pack.Held) : _square is (int x, int y) && State.ActionAt(x, y) == same && State.CanWork(x, y)) UseHeld();
    }
}
