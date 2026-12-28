using System;
using Godot;

namespace Ungilded.Living;

/// <summary>
/// A few insects that keep to one place: each drifts to a point in <see cref="Room"/>, stays there and goes on to the next. The
/// node stands on the ground in the middle. With a <see cref="Hole"/> every other point is the hole, where they are out of sight.
/// They are far too small to touch, and stand still while the camera is far off.
/// </summary>
public partial class Insects : Node3D
{
    /// <summary>One strip of wing pictures for each colour; they take turns.</summary>
    [Export] public Texture2D[] Looks { get; set; } = Array.Empty<Texture2D>();
    [Export] public int Pictures { get; set; } = 1;
    [Export] public int Count { get; set; } = 3;
    [Export] public float PixelSize { get; set; } = 0.0125f;

    /// <summary>Metres they reach to each side, along X and Z, and the least and most above the ground.</summary>
    [Export] public Vector2 Room { get; set; } = new(2f, 1.5f);
    [Export] public Vector2 Heights { get; set; } = new(0.4f, 1.1f);

    /// <summary>Metres per second, least and most.</summary>
    [Export] public Vector2 Speed { get; set; } = new(0.25f, 0.5f);

    /// <summary>Seconds they stay at a point, least and most.</summary>
    [Export] public Vector2 Stay { get; set; } = new(1f, 4f);

    /// <summary>Wing pictures each second in flight, and at rest.</summary>
    [Export] public float WingBeats { get; set; } = 9f;
    [Export] public float RestBeats { get; set; } = 1.5f;

    /// <summary>Metres they bob about their line, and how often each second.</summary>
    [Export] public float Weave { get; set; } = 0.08f;
    [Export] public float WeaveRate { get; set; } = 0.9f;

    /// <summary>Where they go in and out, in this node's metres.</summary>
    [Export] public bool HasHole { get; set; }
    [Export] public Vector3 Hole { get; set; }

    /// <summary>Seconds from one glow to the next, least and most. 0: they do not glow and take the light of the map.</summary>
    [Export] public Vector2 GlowSeconds { get; set; }
    [Export] public Color Glow { get; set; } = Colors.White;

    [Export] public float SeenMetres { get; set; } = 40f;

    private sealed class One
    {
        public Sprite3D Body = null!;
        public Vector3 From, To;
        public float Clock, Travel, Rest, Phase, Beat, GlowEvery;
        public bool AtHole, ToHole;
    }

    private readonly RandomNumberGenerator _rng = new();
    private One[] _all = Array.Empty<One>();

    public override void _Ready()
    {
        if (Looks.Length == 0) return;
        _all = new One[Count];
        for (int i = 0; i < Count; i++)
        {
            var body = new Sprite3D
            {
                Texture = Looks[i % Looks.Length], Hframes = Pictures, PixelSize = PixelSize, Billboard = BaseMaterial3D.BillboardModeEnum.Enabled,
                TextureFilter = BaseMaterial3D.TextureFilterEnum.Nearest, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
                Shaded = GlowSeconds.Y <= 0f, AlphaCut = GlowSeconds.Y <= 0f ? SpriteBase3D.AlphaCutMode.Discard : SpriteBase3D.AlphaCutMode.Disabled,
            };
            AddChild(body);
            var one = new One { Body = body, Phase = _rng.RandfRange(0f, Mathf.Tau), To = Place(), GlowEvery = _rng.RandfRange(GlowSeconds.X, GlowSeconds.Y) };
            _all[i] = one;
            Send(one);
            one.Clock = _rng.RandfRange(0f, one.Travel + one.Rest);
        }
    }

    private Vector3 Place() => new(_rng.RandfRange(-Room.X, Room.X), _rng.RandfRange(Heights.X, Heights.Y), _rng.RandfRange(-Room.Y, Room.Y));

    private void Send(One one)
    {
        one.From = one.To;
        one.AtHole = one.ToHole;
        one.ToHole = HasHole && !one.AtHole;
        one.To = one.ToHole ? Hole : Place();
        one.Travel = Mathf.Max(one.From.DistanceTo(one.To) / _rng.RandfRange(Speed.X, Speed.Y), 0.2f);
        one.Rest = _rng.RandfRange(Stay.X, Stay.Y);
        one.Clock = 0f;
        if (Mathf.Abs(one.To.X - one.From.X) > 0.05f) one.Body.FlipH = one.To.X < one.From.X;
    }

    public override void _Process(double delta)
    {
        bool seen = GetViewport().GetCamera3D() is { } camera && camera.GlobalPosition.DistanceSquaredTo(GlobalPosition) < SeenMetres * SeenMetres;
        float time = Time.GetTicksMsec() * 0.001f;
        foreach (var one in _all)
        {
            one.Body.Visible = seen;
            if (!seen) continue;
            one.Clock += (float)delta;
            if (one.Clock > one.Travel + one.Rest) Send(one);
            bool flies = one.Clock < one.Travel;
            float share = Mathf.SmoothStep(0f, 1f, Mathf.Min(one.Clock / one.Travel, 1f));
            float loose = Mathf.Sin(share * Mathf.Pi);
            float bob = Weave * (flies ? 0.35f + 0.65f * loose : 0.35f);
            var sway = new Vector3(Mathf.Sin(time * WeaveRate * 2.1f + one.Phase), Mathf.Sin(time * WeaveRate * Mathf.Tau + one.Phase * 2f), Mathf.Cos(time * WeaveRate * 1.7f + one.Phase)) * bob;
            one.Body.Position = one.From.Lerp(one.To, share) + sway;
            one.Beat = Mathf.PosMod(one.Beat + (flies ? WingBeats : RestBeats) * (float)delta, Pictures);
            one.Body.Frame = (int)one.Beat % Pictures;
            if (HasHole) one.Body.Visible = !(one.ToHole && !flies || one.AtHole && one.Clock < 0.15f);
            if (GlowSeconds.Y <= 0f) continue;
            // A slow swell that is dark for about a third of its round.
            float swell = Mathf.Clamp(0.35f + Mathf.Sin(time / one.GlowEvery * Mathf.Tau + one.Phase), 0f, 1f);
            one.Body.Modulate = Glow with { A = swell };
        }
    }
}
