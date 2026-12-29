using System.Collections.Generic;
using Godot;
using Ungilded.Combat;
using Ungilded.Look;

namespace Ungilded.Fishing;

/// <summary>The caught fish in the leader's hand. Its mouth hangs from the hand in each picture of the clip.</summary>
public partial class HeldFish : Sprite3D
{
    /// <summary>The picture of each fish, by its item id.</summary>
    [Export] public Godot.Collections.Dictionary<string, Texture2D> Pictures { get; set; } = new();

    /// <summary>The hand in each picture of a clip.</summary>
    [Export(PropertyHint.File, "*.json")] public string HandFile { get; set; } = "";

    /// <summary>The mouth of each fish: a pixel x, y from the top left.</summary>
    [Export(PropertyHint.File, "*.json")] public string MouthFile { get; set; } = "";

    /// <summary>The first picture of the clip, from 0, with the fish in it.</summary>
    [Export] public int FromPicture { get; set; } = 1;

    private const int AfterEveryone = 1000;
    private static readonly StringName PictureName = "sprite_tex", RimName = "rim_key", AmbientName = "ambient_share", LampName = "lamp_share";

    private PicturePoints _hands = null!;
    private Dictionary<string, int[]> _mouths = null!;
    private BillboardSpriteAnimator? _body;
    private int[] _mouth = [0, 0];

    public override void _Ready()
    {
        ProcessPriority = AfterEveryone;
        _hands = new(HandFile);
        _mouths = FishingData.Read<Dictionary<string, int[]>>(FileAccess.GetFileAsString(MouthFile));
        Hide();
    }

    public void Take(BillboardSpriteAnimator body, string fish)
    {
        if (!Pictures.TryGetValue(fish, out var picture) || !_mouths.TryGetValue(fish, out var mouth)) return;
        (_body, _mouth, Texture) = (body, mouth, picture);
        var lit = (ShaderMaterial)MaterialOverride;
        lit.SetShaderParameter(PictureName, picture);
        lit.SetShaderParameter(RimName, LookScene.ActiveKeyRim);
        lit.SetShaderParameter(AmbientName, LookScene.ActiveSpriteAmbient);
        lit.SetShaderParameter(LampName, LookScene.ActiveSpriteLamps * body.LampShare);
    }

    public void Drop()
    {
        _body = null;
        Hide();
    }

    public override void _Process(double delta)
    {
        if (!IsInstanceValid(_body)) _body = null;
        if (_body is not { Texture: { } drawn } body) return;
        Visible = body.DrawnFrame >= FromPicture && _hands.In(body.DrawnClip ?? "", body.DrawnFrame) is not null;
        if (!Visible || _hands.In(body.DrawnClip ?? "", body.DrawnFrame) is not { } hand) return;
        (PixelSize, FlipH, GlobalPosition) = (body.PixelSize, body.FlipH, body.GlobalPosition);
        SpriteStand.Set(this, body.StandLean, 0f, -body.Position.Y);
        float right = hand.X - _mouth[0] + (Texture.GetWidth() - drawn.GetWidth()) * 0.5f, down = hand.Y - _mouth[1] + (Texture.GetHeight() - drawn.GetHeight()) * 0.5f;
        Offset = body.Offset + new Vector2(FlipH ? -right : right, -down);
        ForceUpdateTransform();
    }
}
