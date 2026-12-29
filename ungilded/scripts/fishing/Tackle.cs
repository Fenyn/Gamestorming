using System;
using Godot;
using Ungilded.Combat;
using Ungilded.Fx;
using Ungilded.World;

namespace Ungilded.Fishing;

public enum RodClip { Ready, Cast, Wait, Reel, Catch }

/// <summary>The rod, the line and the lure as they are seen, with the leader's clips. While the art has no clip with a rod in it,
/// a plain rod stands in his hand instead.</summary>
public partial class Tackle : Node3D
{
    /// <summary>The clip of each part, named without its side, and the one that plays while the art lacks it.</summary>
    [Export] public Godot.Collections.Dictionary<RodClip, StringName> Clips { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<RodClip, StringName> StandIns { get; set; } = new();

    /// <summary>The picture of the cast, from 0, in which the line flies out.</summary>
    [Export] public int ReleasePicture { get; set; } = 2;
    [Export] public int StandInReleasePicture { get; set; } = 2;
    [Export(PropertyHint.File, "*.json")] public string TipFile { get; set; } = "";

    [ExportGroup("Stand-in rod")]
    [Export] public float RodLength { get; set; } = 1.25f;

    /// <summary>The hand: metres ahead of the body, to its right and over the ground.</summary>
    [Export] public Vector3 Hand { get; set; } = new(0.06f, 0.1f, 0.72f);

    /// <summary>Degrees the rod leans forward from upright: drawn back, waiting, and winding.</summary>
    [Export] public float BackLean { get; set; } = -55f;
    [Export] public float WaitLean { get; set; } = 52f;
    [Export] public float ReelLean { get; set; } = 25f;

    /// <summary>Degrees the tip bends further than the hand at full strain.</summary>
    [Export] public float FullBend { get; set; } = 75f;
    [Export] public float TurnPerSecond { get; set; } = 7f;

    /// <summary>How far the rod points off to the side of a line that leads away from the camera, as a share of its way ahead.</summary>
    [Export] public float SideLean { get; set; } = 0.7f;

    /// <summary>Metres the water's surface is over the floor.</summary>
    [ExportGroup("Lure")]
    [Export] public float Surface { get; set; } = -0.125f;
    [Export] public float FlyHeight { get; set; } = 0.9f;
    [Export] public float Sag { get; set; } = 0.35f;

    /// <summary>Metres a lure at the bottom is under the surface.</summary>
    [Export] public float Bottom { get; set; } = 0.3f;
    [Export] public PackedScene Ring { get; set; } = null!;
    [Export] public float RingSeconds { get; set; } = 0.3f;

    private const int LinePoints = 12, RodPoints = 7;
    private Cord _line = null!, _rod = null!;
    private Node3D _lure = null!;
    private HeldFish _held = null!;
    private PicturePoints _tips = null!;
    private PartyWalker? _leader;
    private RodClip _clip;
    private float _lean, _bend, _ring, _side;

    private BillboardSpriteAnimator? Body => _leader?.Actor?.Sprite;

    public Vector3 LureAt { get; private set; }

    public override void _Ready()
    {
        (_line, _rod, _lure) = (GetNode<Cord>("%Line"), GetNode<Cord>("%Rod"), GetNode<Node3D>("%Lure"));
        _tips = new(TipFile);
        _held = GetNode<HeldFish>("%Held");
        _lure.Hide();
    }

    /// <summary>Hold up the fish of that item id.</summary>
    public void HoldUp(string fish)
    {
        Play(RodClip.Catch);
        if (Body is { } body) _held.Take(body, fish);
    }

    /// <summary>Tie on the lure whose model has that name.</summary>
    public void Tie(string lure)
    {
        foreach (var model in _lure.GetChildren()) ((Node3D)model).Visible = model.Name == lure;
    }

    /// <summary>Take the rod in hand and draw it back.</summary>
    /// <param name="side">The side the rod points to: 1 is his right, -1 his left and 0 straight ahead.</param>
    public void Take(PartyWalker leader, float side)
    {
        (_side, _leader, _lean, _bend) = (side, leader, Mathf.DegToRad(BackLean), 0f);
        Play(RodClip.Ready);
    }

    /// <summary>Throw. Gives the seconds until the line flies.</summary>
    public float Throw()
    {
        bool drawn = Play(RodClip.Cast);
        return Body is { } body ? BillboardSpriteAnimator.ClipSeconds(body.Pictures, body.DrawnClip ?? "", drawn ? ReleasePicture : StandInReleasePicture) : 0f;
    }

    /// <summary>Play the clip of a part, or its stand-in. True when the art has the clip.</summary>
    public bool Play(RodClip part)
    {
        _clip = part;
        if (Body is not { } body) return false;
        bool drawn = Draws(part);
        var clip = Named(drawn ? Clips : StandIns, part);
        body.HeldPose = "";
        if (Has(body, clip)) body.HoldPose(clip, stays: true);
        return drawn;
    }

    /// <summary>True when the art has the clip of the part, with the rod in it.</summary>
    public bool Draws(RodClip part) => Body is { } body && Has(body, Named(Clips, part));

    public void PutAway()
    {
        if (Body is { } body) body.HeldPose = "";
        _leader = null;
        _line.Clear();
        _rod.Clear();
        _held.Drop();
        _lure.Hide();
    }

    /// <summary>The lure on its way from the rod to <paramref name="to"/>, <paramref name="share"/> of it done.</summary>
    public void Fly(Vector3 to, float share)
        => LureAt = Tip().Lerp(OnWater(to), share) + Vector3.Up * (FlyHeight * 4f * share * (1f - share));

    public void Lie(Vector3 at) => LureAt = OnWater(at);

    /// <summary>Move the lure on to a place under the water.</summary>
    /// <param name="depth">From 0 at the surface to 1 at the bottom.</param>
    public void Sink(Vector3 at, float depth, float delta)
    {
        var to = at with { Y = Surface - 0.02f - Bottom * depth };
        LureAt = LureAt.Lerp(to, 1f - Mathf.Exp(-14f * delta));
    }

    public void Splash(float size)
    {
        var ring = Ring.Instantiate<OneShotFx>();
        ring.FxScale = size;
        AddChild(ring);
        ring.GlobalPosition = LureAt with { Y = Surface };
    }

    /// <summary>Draw it all as it is now.</summary>
    /// <param name="pull">How hard a hooked fish pulls, from 0 to 1, or null while the line hangs loose.</param>
    public void Show(float delta, bool flying, float? pull = null)
    {
        if (_leader == null) return;
        float turn = 1f - Mathf.Exp(-TurnPerSecond * delta);
        bool hanging = _clip == RodClip.Ready || _clip == RodClip.Cast && !flying;
        _lean = Mathf.LerpAngle(_lean, Mathf.DegToRad(hanging ? BackLean : pull == null ? WaitLean : ReelLean), turn);
        _bend = Mathf.Lerp(_bend, pull is { } hard ? Mathf.DegToRad(FullBend) * (0.35f + 0.65f * hard) : 0f, turn * 1.5f);
        var tip = Tip();
        if (hanging) LureAt = tip + Vector3.Down * 0.25f;
        if (pull != null && (_ring -= delta) <= 0f)
        {
            _ring = RingSeconds;
            Splash(1f);
        }
        _lure.GlobalPosition = LureAt;
        // The fish has it in its mouth.
        _lure.Visible = _clip != RodClip.Catch && pull == null;
        if (_clip == RodClip.Catch) _line.Clear();
        else DrawLine(tip, LureAt, pull != null ? 0f : flying ? Sag * 0.4f : hanging ? 0f : Sag);
        if (Draws(_clip)) _rod.Clear();
        else DrawRod();
    }

    private void DrawLine(Vector3 from, Vector3 to, float sag)
    {
        Span<Vector3> points = stackalloc Vector3[LinePoints];
        for (int i = 0; i < LinePoints; i++)
        {
            float t = i / (LinePoints - 1f);
            var at = from.Lerp(to, t) + Vector3.Down * (sag * 4f * t * (1f - t));
            points[i] = at with { Y = Mathf.Max(at.Y, Mathf.Min(from.Y, to.Y)) };
        }
        _line.Draw(points);
    }

    private void DrawRod()
    {
        Span<Vector3> points = stackalloc Vector3[RodPoints];
        for (int i = 0; i < RodPoints; i++) points[i] = RodAt(i / (RodPoints - 1f));
        _rod.Draw(points);
    }

    private Vector3 Tip()
    {
        if (Body is { } body && _tips.In(body.DrawnClip ?? "", body.DrawnFrame) is { } pixel)
            return body.OnBody(body.GlobalPosition - body.Position + body.PointOf(pixel));
        return RodAt(1f);
    }

    /// <summary>A point of the stand-in rod, from the hand at 0 to the tip at 1.</summary>
    private Vector3 RodAt(float share)
    {
        if (_leader is not { } leader) return Vector3.Zero;
        var (ahead, right) = (new Vector3(leader.Facing.X, 0f, leader.Facing.Y), new Vector3(-leader.Facing.Y, 0f, leader.Facing.X));
        var at = leader.GlobalPosition + ahead * Hand.X + right * (_side < 0f ? -Hand.Y : Hand.Y) + Vector3.Up * Hand.Z;
        ahead = (ahead + right * _side * SideLean).Normalized();
        const int parts = RodPoints - 1;
        for (int i = 0; i < parts * share - 0.001f; i++)
        {
            float lean = _lean + _bend * (i + 1) / parts;
            at += (ahead * Mathf.Sin(lean) + Vector3.Up * Mathf.Cos(lean)) * (RodLength / parts);
        }
        return at;
    }

    private Vector3 OnWater(Vector3 at) => at with { Y = Surface };

    private static StringName Named(Godot.Collections.Dictionary<RodClip, StringName> clips, RodClip part) => clips.TryGetValue(part, out var clip) ? clip : "";

    private static bool Has(BillboardSpriteAnimator body, StringName clip)
        => !clip.IsEmpty && (body.PicturesIn(clip) > 0 || body.PicturesIn(clip + FrontSuffix) > 0);

    private const string FrontSuffix = "_front";
}
