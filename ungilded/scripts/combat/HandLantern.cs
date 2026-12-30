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

    /// <summary>How the room light burns where the figures throw shadows from it: its energy, its falloff, its height over the flame and how dark
    /// the shadows are, 0 to 1.</summary>
    public readonly record struct FigureLight(float Energy, float Falloff, float Lift, float Shade = 1f);

    private FigureLight? _figures;
    private GeometryInstance3D.ShadowCastingSetting? _bearerShadow;

    /// <summary>Let the people and creatures throw shadows from the room light. Its bearer throws none: the flame hangs right before the body,
    /// whose shadow would fill the wall behind.</summary>
    public void ThrowFigures(FigureLight light)
    {
        _figures = light;
        RoomLight.ShadowCasterMask = uint.MaxValue;
        RoomLight.ShadowBlur = 1.2f;
        RoomLight.ShadowOpacity = light.Shade;
        RoomLight.AuthoredEnergy = light.Energy;
        RoomLight.OmniAttenuation = light.Falloff;
        RoomLightLift = light.Lift;
    }

    /// <summary>The bearer's share of the lamps while the lantern lights the room and throws figures. The flame hangs right before the body and
    /// would wash out its face and shirt.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float BearerShare { get; set; } = 0.35f;

    private void SpareBearer(bool spared)
    {
        if (_body is BillboardSpriteAnimator bearer) bearer.LampShare = spared ? BearerShare : 1f;
        if (spared == _bearerShadow.HasValue || _body == null) return;
        if (spared)
        {
            _bearerShadow = _body.CastShadow;
            _body.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
            return;
        }
        _body.CastShadow = _bearerShadow!.Value;
        _bearerShadow = null;
    }

    /// <summary>True where no other fire burns: the lantern lights the room.</summary>
    public bool LightsRoom { get; set; }

    /// <summary>Burn as <paramref name="look"/> has it in the open (<see cref="Ungilded.Look.LookScene.OpenLantern"/>): out, or lit
    /// with a far light of that colour. The far light casts no shadow there, so the moon draws the only one.</summary>
    public void BurnInOpen(Ungilded.Look.LookScene look)
    {
        Lit = LightsRoom = look.OpenLantern != Colors.Black;
        if (!Lit) return;
        RoomLight.LightColor = look.OpenLantern;
        RoomLight.ShadowEnabled = false;
        SpareHeroes();
    }

    /// <summary>Be the lantern <paramref name="other"/> is: carried, and lit the same way.</summary>
    public void Match(HandLantern other)
    {
        _scripted = other._scripted;
        Lit = other.Lit;
        LightsRoom = other.LightsRoom;
        RoomLight.LightColor = other.RoomLight.LightColor;
        RoomLight.ShadowEnabled = other.RoomLight.ShadowEnabled;
        if (other.HeroFill.Visible) SpareHeroes();
        if (other._figures is { } figures) ThrowFigures(figures);
        _level = other._level;
        _hung = null;
        // One that has fallen lies where it is, whoever dropped it.
        _dropped = other._dropped;
        TopLevel = _dropped != null;
        if (_dropped != null) (GlobalPosition, PixelSize, FlipH, Offset, RollSeconds, DepthPull) = (other.GlobalPosition, other.PixelSize, other.FlipH, other.Offset, other.RollSeconds, other.DepthPull);
        else Position = Vector3.Zero;
        if (_body != null) Show(Current());
        // Its lights go to the place in this picture already.
        if (_dropped != null) Follow();
    }

    /// <summary>Be in the hand and shed its light at once, for a carrier who appears somewhere new within one picture.</summary>
    public void Follow()
    {
        _hung = null;
        KeepUp();
    }

    private bool _keepsUp;

    /// <summary>Go to the hand of the picture that shows now, before it is drawn. The body may change its picture after this node has had its turn.</summary>
    public void KeepUpSoon()
    {
        if (_keepsUp || _shown == Held.None) return;
        _keepsUp = true;
        CallDeferred(MethodName.KeepUp);
    }

    private void KeepUp()
    {
        _keepsUp = false;
        if (!IsInsideTree()) return;
        _Process(0.0);
        // Moved this late in a picture, they would reach the renderer one picture later.
        foreach (var part in new Node3D[] { this, Glow, Light, RoomLight, HeroFill }) part.ForceUpdateTransform();
    }

    /// <summary>How fast the lantern follows the hand across the picture, per second, for art whose hand jumps between frames. 0 hangs it on the hand.</summary>
    [Export] public float HandEase { get; set; }

    private Vector2? _hung;

    /// <summary>False puts the scripted lantern out, as by day under the open sky.</summary>
    public bool Lit { get; set; } = true;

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
    public bool IsCarried => _body != null && _scripted && _carried;

    /// <summary>What the body shows: nothing, the lantern or the torch.</summary>
    public string Shown => _shown switch { Held.Torch => "torch", Held.Lantern => "lantern", _ => "" };

    /// <summary>Seconds a dropped lantern falls, and the share of its light left on the ground.</summary>
    [Export] public float DropSeconds { get; set; } = 0.35f;
    [Export(PropertyHint.Range, "0,1,0.05")] public float DroppedLight { get; set; } = 0.5f;

    /// <summary>Seconds a dropped lantern rolls on.</summary>
    [Export] public float RollSeconds { get; set; } = 0.7f;

    /// <summary>The share of <see cref="LightLead"/> toward the camera that is left once it lies on the ground.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float DroppedLead { get; set; } = 0.3f;

    /// <summary>The share of its light it gives while a bright body is close to it.</summary>
    public float Strength { get; set; } = 1f;

    /// <summary>Metres nearer to the camera that the body is drawn than it stands. The lantern stays with the picture, and comes to rest on the ground under it.</summary>
    public float DepthPull { get; set; }

    /// <summary>The middle of the bearer's picture and the height of the ground there; the lantern's foot in that picture as it leaves the hand, and
    /// the ground's row, pixels from the middle.</summary>
    private readonly record struct Fall(Vector3 Middle, float Floor, Vector2 Foot, float Ground, float Roll, float Time);

    private Fall? _dropped;

    /// <summary>The lantern leaves the hand, falls and rolls <paramref name="metres"/> on, the way the body faces.</summary>
    public void Drop(float metres = 0f)
    {
        if (_dropped != null || _shown != Held.Lantern || _body == null || Texture == null) return;
        // The bearer's sprite is lifted so that its feet stand at the parent's origin.
        _dropped = new Fall(_body.GlobalPosition, _body.GlobalPosition.Y - _body.Position.Y, new Vector2(Offset.X, Offset.Y - Texture.GetHeight() * 0.5f),
            -_body.Position.Y / _body.PixelSize, metres / _body.PixelSize * (_body.FlipH ? -1f : 1f), 0f);
        TopLevel = true;
    }

    /// <summary>False while the carrier has not been given the scripted lantern yet: neither it nor its light shows.</summary>
    public bool Carried
    {
        get => _carried;
        set
        {
            _carried = value;
            if (_body != null) Show(Current());
        }
    }

    private bool _carried = true;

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
        if (_body != body)
        {
            if (_body != null && IsInstanceValid(_body))
            {
                SpareBearer(false);
                _body.TextureChanged -= KeepUpSoon;
                _body.FrameChanged -= KeepUpSoon;
            }
            _body = body;
            body.TextureChanged += KeepUpSoon;
            body.FrameChanged += KeepUpSoon;
        }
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
        Show(item != null ? KindOf(item) : _scripted && _carried ? Held.Lantern : Held.None);
        bool room = LightsRoom && _shown != Held.None && IsVisibleInTree();
        if (RoomLight.Visible != room)
        {
            RoomLight.Visible = room;
            _roomPlaced = false;
        }
        SpareBearer(room && _figures != null && _dropped == null);
        if (_shown == Held.None)
        {
            if (_body is BillboardSpriteAnimator bare) bare.HoldsLitTorch = false;
            return;
        }

        bool lit = item != null ? item.Light.Shedding : Lit && (_burning?.Invoke() ?? true);
        if (_body is BillboardSpriteAnimator walker) walker.HoldsLitTorch = lit && _shown == Held.Torch;
        _level = Mathf.MoveToward(_level, !lit ? 0f : _dropped != null ? DroppedLight : Strength, dt / Mathf.Max(FadeSeconds, 0.01f));
        Light.Level = _level;
        RoomLight.Level = Mathf.Lerp(RoomLightDownShare, 1f, _level);
        if (delta > 0.0)
        {
            var position = GlobalPosition;
            // Not the pull, which turns with the camera.
            if (_dropped == null && _body != null) position = _body.GlobalPosition;
            float speed = new Vector2(position.X - _lastPosition.X, position.Z - _lastPosition.Z).Length() / dt;
            _lastPosition = position;
            _sway = Mathf.Lerp(_sway, Mathf.Clamp(speed / FullSwaySpeed, 0f, 1f), 1f - Mathf.Exp(-SwayEase * dt));
        }
        _phase += dt * SwayRate * Mathf.Tau * _sway;
        _clock += dt;
        _dt = dt;

        if (_body.Texture is not { } sheet) return;
        int bodyWidth = sheet.GetWidth() / _body.Hframes, bodyHeight = sheet.GetHeight() / _body.Vframes;
        PickMaterials((_body as BillboardSpriteAnimator)?.HandBehind == true, (item != null || !Lit) && !lit);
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
        if (_dropped is { } fall)
        {
            _dropped = Falls(fall, dt);
            PlaceLights(this, Texture.GetHeight() * 0.5f - FlameRow);
            return;
        }
        PixelSize = _body.PixelSize;
        if (DepthPull > 0f || Position != Vector3.Zero) GlobalPosition = _body.GlobalPosition + TowardCamera(DepthPull);
        // A body that turns takes the lantern to its other side at once.
        if (FlipH != _body.FlipH) _hung = null;
        FlipH = _body.FlipH;
        if (HandEase > 0f)
        {
            _hung = (_hung ?? new Vector2(hookX, hookUp)).Lerp(new Vector2(hookX, hookUp), 1f - Mathf.Exp(-HandEase * dt));
            (hookX, hookUp) = (Mathf.Round(_hung.Value.X), Mathf.Round(_hung.Value.Y));
        }
        float swing = Mathf.Round(SwayPixels * _sway * Mathf.Sin(_phase));
        Offset = new Vector2(hookX + swing, hookUp - Texture.GetHeight() * 0.5f);
        PlaceLights(this, Texture.GetHeight() * 0.5f - FlameRow);
    }

    /// <summary>One step of the way from the hand to the ground. It stays in front of the body until it has rolled clear of the hands, and then goes back
    /// along the view to the ground that shows under it, so that it stands there in every later picture too.</summary>
    private Fall Falls(Fall fall, float dt)
    {
        float rolls = Mathf.Max(DropSeconds * 0.5f + RollSeconds, DropSeconds);
        if (fall.Time >= rolls || GetViewport()?.GetCamera3D() is not { } camera) return fall;
        fall = fall with { Time = fall.Time + dt };
        float down = Mathf.Min(1f, fall.Time / Mathf.Max(DropSeconds, 0.01f)), rolled = Mathf.Min(1f, fall.Time / Mathf.Max(rolls, 0.01f));
        var row = new Vector2(Mathf.Round(fall.Foot.X + fall.Roll * (1f - Mathf.Pow(1f - rolled, 1.5f))), Mathf.Lerp(fall.Foot.Y, Mathf.Min(fall.Foot.Y, fall.Ground), down * down));
        var basis = camera.GlobalBasis;
        var foot = fall.Middle + (basis.X * row.X + basis.Y * row.Y) * PixelSize;
        var view = (foot - camera.GlobalPosition).Normalized();
        var near = foot - (-basis.Z).Lerp(view, down) * DepthPull;
        var rests = view.Y < -0.05f ? foot + view * ((fall.Floor - foot.Y) / view.Y) : foot;
        GlobalPosition = near.Lerp(rests, Mathf.SmoothStep(0.6f, 1f, rolled));
        Offset = new Vector2(0f, Texture!.GetHeight() * 0.5f);
        return fall;
    }

    private Vector3 TowardCamera(float metres) => GetViewport()?.GetCamera3D() is { } camera ? camera.GlobalBasis.Z * metres : Vector3.Zero;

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
        return item != null ? KindOf(item) : _scripted && _carried ? Held.Lantern : Held.None;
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
        if (_body is BillboardSpriteAnimator bearer) bearer.HoldsLight = held != Held.None;
    }

    /// <summary>The sprite is a billboard, so its offset lies in the camera's plane; the light and
    /// glow follow it there. <paramref name="offsetToFlame"/> is the flame's height over the sprite's middle, pixels.</summary>
    private void PlaceLights(Sprite3D sprite, float offsetToFlame)
    {
        var camera = GetViewport()?.GetCamera3D();
        if (camera == null) return;
        var basis = camera.GlobalBasis;
        float flameUp = (sprite.Offset.Y + offsetToFlame) * sprite.PixelSize;
        var flame = GlobalPosition + basis.X * (sprite.Offset.X * sprite.PixelSize) + basis.Y * flameUp;
        // At the depth of the body, which leans about the middle of its picture.
        var stand = _body as BillboardSpriteAnimator;
        float lean = stand?.StandLean ?? SpriteStand.Upright, nearer = stand?.Nearer ?? 0f;
        SpriteStand.Set(sprite, lean, nearer: nearer);
        SpriteStand.Set((GeometryInstance3D)Glow, lean, -flameUp, nearer: nearer);
        Glow.GlobalPosition = flame + basis.Z * (_behind ? GlowLeadBehind : GlowLead);
        float lead = LightLead.Y * (_dropped is { } fall ? Mathf.Lerp(1f, DroppedLead, Mathf.Min(1f, fall.Time / Mathf.Max(DropSeconds, 0.01f))) : 1f);
        Light.GlobalPosition = flame + Vector3.Up * LightLead.X + basis.Z * lead;
        if (!RoomLight.Visible) return;
        var above = flame + Vector3.Up * RoomLightLift;
        bool jump = !_roomPlaced || RoomLight.GlobalPosition.DistanceTo(above) > 3f;
        RoomLight.GlobalPosition = jump ? above : RoomLight.GlobalPosition.Lerp(above, 1f - Mathf.Exp(-RoomLightEase * _dt));
        _roomPlaced = true;
    }
}
