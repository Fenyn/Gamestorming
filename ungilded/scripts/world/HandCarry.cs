using System;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>A thing the leader carries between two story steps. It hangs from the hand the art places
/// (<see cref="BillboardSpriteAnimator.HandPixel"/>). A clip without a placed hand draws the thing itself, so nothing shows there.</summary>
public partial class HandCarry : Sprite3D
{
    [Export] public string From { get; set; } = "";
    [Export] public string Until { get; set; } = "";

    /// <summary>Pixels it sits above the hand's own, for a thing held from under and not by a handle.</summary>
    [Export] public int Raise { get; set; }

    /// <summary>The clips that give it away. It is gone from then on, before the step counts as done.</summary>
    [Export] public StringName[] GivenIn { get; set; } = Array.Empty<StringName>();

    private const int AfterEveryone = 1000;

    private BillboardSpriteAnimator? _body;
    private bool _carried;

    public override void _Ready() => ProcessPriority = AfterEveryone;

    public void Bind(BillboardSpriteAnimator body, WorldState state)
    {
        _body = body;
        body.AddChild(this);
        Follow(state);
    }

    public void Follow(WorldState state) => _carried = state.StepDone(From) && !state.StepDone(Until);

    public override void _Process(double delta)
    {
        if (_body?.Texture is not { } picture || Texture == null) return;
        if (GivenIn.Contains(_body.DrawnClip)) _carried = false;
        Visible = _carried && _body.HandPixel != null;
        if (!Visible || _body.HandPixel is not { } hand) return;
        PixelSize = _body.PixelSize;
        SpriteStand.Set(this, _body.StandLean, nearer: _body.Nearer);
        FlipH = _body.FlipH;
        float right = (hand.X + 0.5f - picture.GetWidth() * 0.5f) * (FlipH ? -1f : 1f);
        Offset = _body.Offset + new Vector2(right, (picture.GetHeight() - Texture.GetHeight()) * 0.5f - hand.Y + Raise);
        ForceUpdateTransform();
    }
}
