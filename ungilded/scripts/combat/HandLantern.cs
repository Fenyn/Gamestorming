using System;
using System.Linq;
using Godot;
using PF2e.Equipment;
using Ungilded.Props;

namespace Ungilded.Combat;

/// <summary>
/// The light a hero body holds (scenes/combat/hand_lantern.tscn): a lantern hung from the hand or a
/// torch gripped in it, its flame glow and its light. It sits on the body's billboard in the body's
/// own pixel grid, so the body's frames stay untouched, and follows the body's flip. A lantern sways
/// while its carrier moves and hangs still at rest.
/// It shows the light item the character holds in a hand (Core <see cref="ItemInstance.Light"/>). A
/// character in <see cref="Carriers"/> that holds none carries the scripted lantern instead, whose
/// rule radii come from <see cref="Rule"/>.
/// </summary>
public partial class HandLantern : Sprite3D
{
    /// <summary>Hero ids that carry the scripted lantern when they hold no light item.</summary>
    [Export] public string[] Carriers { get; set; } = { "friend" };

    /// <summary>Body frame pixel (from the top left, facing right) the light hangs from or is gripped at,
    /// for a body not in <see cref="HandPixels"/> whose art does not place the hand in the drawn frame
    /// (<see cref="BillboardSpriteAnimator.HandPixel"/>).</summary>
    [Export] public Vector2I HookPixel { get; set; } = new(29, 45);

    /// <summary>The free hand's pixel per body id, where it differs from <see cref="HookPixel"/>.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector2I> HandPixels { get; set; } = new();

    /// <summary>Largest sideways swing of a lantern, body pixels.</summary>
    [Export] public float SwayPixels { get; set; } = 2f;

    /// <summary>Swings per second while the carrier walks.</summary>
    [Export] public float SwayRate { get; set; } = 1.6f;

    /// <summary>Carrier speed, metres per second, at which the sway is full.</summary>
    [Export] public float FullSwaySpeed { get; set; } = 1.5f;

    /// <summary>How fast the sway follows the carrier's speed, per second.</summary>
    [Export] public float SwayEase { get; set; } = 6f;

    /// <summary>The light's place from the flame: x up, y toward the camera, metres.</summary>
    [Export] public Vector2 LightLead { get; set; } = new(0.15f, 0.3f);

    /// <summary>The glow's distance toward the camera from the flame, metres.</summary>
    [Export] public float GlowLead { get; set; } = 0.05f;

    /// <summary>The same for a light behind the body: between the lantern and the figure.</summary>
    [Export] public float GlowLeadBehind { get; set; } = -0.02f;

    /// <summary>Materials that draw the lantern and the torch behind the figure, while the art holds the
    /// light in the far hand (<see cref="BillboardSpriteAnimator.HandBehind"/>).</summary>
    [Export] public Material BehindMaterial { get; set; } = null!;
    [Export] public Material TorchBehindMaterial { get; set; } = null!;

    /// <summary>The same two for a lantern item that is out or shut.</summary>
    [Export] public Material OutMaterial { get; set; } = null!;
    [Export] public Material OutBehindMaterial { get; set; } = null!;

    /// <summary>Lantern pixel rows from its top edge to the flame's middle.</summary>
    [Export] public int FlameRow { get; set; } = 6;

    /// <summary>Seconds the light and glow take to go out, or to light again.</summary>
    [Export] public float FadeSeconds { get; set; } = 1f;

    [Export] public FlickerLight Light { get; set; } = null!;
    [Export] public Node3D Glow { get; set; } = null!;

    /// <summary>The light a party carries through dark rooms: far-reaching and shadowed. Off until
    /// <see cref="LightsRoom"/>.</summary>
    [Export] public FlickerLight RoomLight { get; set; } = null!;

    /// <summary>The render layer of the hero sprites (billboard_sprite.tscn).</summary>
    private const uint HeroLayer = 2;

    /// <summary>The heroes' share of the room light, on their layer alone, for <see cref="SpareHeroes"/>.</summary>
    [Export] public OmniLight3D HeroFill { get; set; } = null!;

    /// <summary>Take the heroes out of <see cref="RoomLight"/>, which burns them out where they walk close
    /// to its bearer, and light them with the weaker <see cref="HeroFill"/>.</summary>
    public void SpareHeroes()
    {
        RoomLight.LightCullMask &= ~HeroLayer;
        HeroFill.Visible = true;
    }

    /// <summary>The room light's height over the flame, metres, so it rakes the floor less.</summary>
    [Export] public float RoomLightLift { get; set; } = 0.9f;

    /// <summary>How fast the room light follows the flame, per second. A turn of the body moves the
    /// flame across it at once; the room's shadows follow over a moment.</summary>
    [Export] public float RoomLightEase { get; set; } = 6f;

    /// <summary>Share of the room light left once its carrier is down, so the board still reads.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoomLightDownShare { get; set; } = 0.6f;

    /// <summary>True where no other fire burns: the lantern lights the room.</summary>
    public bool LightsRoom { get; set; }

    /// <summary>The scripted lantern's rule radii. The combat rules move this light with its carrier.</summary>
    [Export] public RuleLight? Rule { get; set; }

    /// <summary>The held torch sprite: a strip of flicker frames, then one with no flame.</summary>
    [Export] public Sprite3D Torch { get; set; } = null!;

    /// <summary>Torch frames per second.</summary>
    [Export] public float TorchFps { get; set; } = 7f;

    /// <summary>Torch pixel rows from its top edge to the hand's grip and to the flame's middle.</summary>
    [Export] public int TorchGripRow { get; set; } = 26;
    [Export] public int TorchFlameRow { get; set; } = 12;

    /// <summary>Torch texel size over the body's; the pack torch is drawn larger than the cast.</summary>
    [Export] public float TorchScale { get; set; } = 1f;

    private bool _drawn = true;

    /// <summary>Draw the lantern, the torch and the glow, or only shed their light.</summary>
    public void DrawBody(bool drawn)
    {
        if (_drawn == drawn) return;
        _drawn = drawn;
        foreach (var part in new[] { this, Torch, (GeometryInstance3D)Glow }) UnitVisual3D.Draw(part, drawn);
    }

    /// <summary>Bound to a body whose character carries the scripted lantern.</summary>
    public bool IsCarried => _body != null && _scripted;

    /// <summary>What the body shows: nothing, the lantern or the torch.</summary>
    public string Shown => _shown switch { Held.Torch => "torch", Held.Lantern => "lantern", _ => "" };

    private enum Held { None, Lantern, Torch }

    private Sprite3D? _body;
    private Func<bool>? _burning;
    private Func<ItemInstance?>? _heldLight;
    private Texture2D? _lanternTexture;
    private Material? _frontMaterial;
    private Material? _torchFrontMaterial;
    private bool _behind;
    private bool _dark;
    private Vector2I _hand;
    private bool _scripted;
    private Held _shown;
    private Vector3 _lastPosition;
    private float _sway;
    private float _phase;
    private float _clock;
    private float _level = 1f;
    private float _dt;
    private bool _roomPlaced;

    /// <summary>Hang the light on <paramref name="body"/>. <paramref name="heldLight"/> returns the light item
    /// the character holds, or null. While <paramref name="burning"/> returns false (the carrier is dying or
    /// dead) a scripted lantern's light and glow fade out; the sprite stays.</summary>
    public void Bind(Sprite3D body, string carrierId, Func<bool>? burning = null, Func<ItemInstance?>? heldLight = null)
    {
        _body = body;
        _burning = burning;
        _heldLight = heldLight;
        _lanternTexture ??= Texture;
        _frontMaterial ??= MaterialOverride;
        _torchFrontMaterial ??= Torch.MaterialOverride;
        _hand = HandPixels.TryGetValue(carrierId, out var hand) ? hand : HookPixel;
        _scripted = Carriers.Contains(carrierId) && heldLight?.Invoke() == null;
        _lastPosition = GlobalPosition;
        Show(Current(), force: true);
    }

    public override void _Process(double delta)
    {
        if (_body == null) return;
        float dt = Mathf.Max((float)delta, 0.0001f);
        var item = _heldLight?.Invoke();
        Show(item != null ? KindOf(item) : _scripted ? Held.Lantern : Held.None);
        bool room = LightsRoom && _shown != Held.None && IsVisibleInTree();
        if (RoomLight.Visible != room)
        {
            RoomLight.Visible = room;
            _roomPlaced = false;
        }
        if (_shown == Held.None) return;

        bool lit = item != null ? item.Light.Shedding : _burning?.Invoke() ?? true;
        _level = Mathf.MoveToward(_level, lit ? 1f : 0f, dt / Mathf.Max(FadeSeconds, 0.01f));
        Light.Level = _level;
        RoomLight.Level = Mathf.Lerp(RoomLightDownShare, 1f, _level);
        var position = GlobalPosition;
        float speed = new Vector2(position.X - _lastPosition.X, position.Z - _lastPosition.Z).Length() / dt;
        _lastPosition = position;
        _sway = Mathf.Lerp(_sway, Mathf.Clamp(speed / FullSwaySpeed, 0f, 1f), 1f - Mathf.Exp(-SwayEase * dt));
        _phase += dt * SwayRate * Mathf.Tau * _sway;
        _clock += dt;
        _dt = dt;

        if (_body.Texture is not { } sheet) return;
        int bodyWidth = sheet.GetWidth() / _body.Hframes, bodyHeight = sheet.GetHeight() / _body.Vframes;
        PickMaterials((_body as BillboardSpriteAnimator)?.HandBehind == true, item != null && !lit);
        var hand = (_body as BillboardSpriteAnimator)?.HandPixel ?? _hand;
        int column = _body.FlipH ? bodyWidth - 1 - hand.X : hand.X;
        float hookUp = bodyHeight * 0.5f - hand.Y + _body.Offset.Y;
        float hookX = column + 0.5f - bodyWidth * 0.5f + _body.Offset.X;

        if (_shown == Held.Torch)
        {
            float scale = Mathf.Max(TorchScale, 0.01f);
            Torch.PixelSize = _body.PixelSize * scale;
            Torch.FlipH = _body.FlipH;
            int flames = Math.Max(1, Torch.Hframes - 1);
            Torch.Frame = _dark ? flames : (int)(_clock * TorchFps) % flames;
            int height = Torch.Texture.GetHeight();
            // The hook is in body pixels; the offset is in torch pixels.
            Torch.Offset = new Vector2(hookX / scale, hookUp / scale - height * 0.5f + TorchGripRow);
            PlaceLights(Torch, height * 0.5f - TorchFlameRow);
            return;
        }
        if (Texture == null) return;
        PixelSize = _body.PixelSize;
        FlipH = _body.FlipH;
        float swing = Mathf.Round(SwayPixels * _sway * Mathf.Sin(_phase));
        Offset = new Vector2(hookX + swing, hookUp - Texture.GetHeight() * 0.5f);
        PlaceLights(this, Texture.GetHeight() * 0.5f - FlameRow);
    }

    private void PickMaterials(bool behind, bool dark)
    {
        if (behind == _behind && dark == _dark) return;
        _behind = behind;
        _dark = dark;
        MaterialOverride = dark ? behind ? OutBehindMaterial : OutMaterial : behind ? BehindMaterial : _frontMaterial;
        Torch.MaterialOverride = behind ? TorchBehindMaterial : _torchFrontMaterial;
    }

    private Held Current()
    {
        var item = _heldLight?.Invoke();
        return item != null ? KindOf(item) : _scripted ? Held.Lantern : Held.None;
    }

    /// <summary>A torch shows the torch sprite; every other light item shows the lantern.</summary>
    private static Held KindOf(ItemInstance item) => item.Light.Profile.ImprovisedWeapon ? Held.Torch : Held.Lantern;

    private void Show(Held held, bool force = false)
    {
        if (held == _shown && !force) return;
        _shown = held;
        Visible = held != Held.None;
        Texture = held == Held.Lantern ? _lanternTexture : null;
        Torch.Visible = held == Held.Torch;
    }

    /// <summary>The sprite is a billboard, so its offset lies in the camera's plane; the light and
    /// glow follow it there. <paramref name="offsetToFlame"/> is the flame's height over the sprite's middle, pixels.</summary>
    private void PlaceLights(Sprite3D sprite, float offsetToFlame)
    {
        var camera = GetViewport()?.GetCamera3D();
        if (camera == null) return;
        var basis = camera.GlobalBasis;
        var flame = GlobalPosition + (basis.X * sprite.Offset.X + basis.Y * (sprite.Offset.Y + offsetToFlame)) * sprite.PixelSize;
        Glow.GlobalPosition = flame + basis.Z * (_behind ? GlowLeadBehind : GlowLead);
        Light.GlobalPosition = flame + Vector3.Up * LightLead.X + basis.Z * LightLead.Y;
        if (!RoomLight.Visible) return;
        var above = flame + Vector3.Up * RoomLightLift;
        bool jump = !_roomPlaced || RoomLight.GlobalPosition.DistanceTo(above) > 3f;
        RoomLight.GlobalPosition = jump ? above : RoomLight.GlobalPosition.Lerp(above, 1f - Mathf.Exp(-RoomLightEase * _dt));
        _roomPlaced = true;
    }
}
