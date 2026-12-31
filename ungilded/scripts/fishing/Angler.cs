using System;
using System.Linq;
using Godot;
using Ungilded.Audio;
using Ungilded.Homestead;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Fishing;

public enum RodSound { Cast, Land, Bite, Lost, Catch }

/// <summary>Fishing with the rod in hand: the power of the cast, the flight, the lure in the water and the fight. The leader stands still
/// for it.</summary>
public partial class Angler : Node3D
{
    [Export(PropertyHint.File, "*.json")] public string DataFile { get; set; } = "";
    [Export] public Godot.Collections.Dictionary<RodSound, string> Sounds { get; set; } = new();

    /// <summary>Seconds he shows the catch, once the art has a clip for it.</summary>
    [Export] public float CatchSeconds { get; set; } = 1.2f;

    /// <summary>Where the mark of a bite is: metres across the screen, and up, and how long it stays.</summary>
    [Export] public Vector2 MarkAt { get; set; } = new(0f, 2f);
    [Export] public float MarkSeconds { get; set; } = 0.6f;

    /// <summary>Metres the line comes in to the side when it leads away from the camera, so that the leader does not hide the lure.</summary>
    [Export] public float SideRun { get; set; } = 1.1f;

    /// <summary>Pixels a cast keeps from the edge of a screen 1080 pixels high: from the sides and the top, and from the bottom, where the
    /// bars are.</summary>
    [Export] public Vector2 ScreenMargin { get; set; } = new(70f, 250f);

    /// <summary>How far the stick is pushed, from 0 to 1, before the leader walks off. A press of the stick tilts it a little.</summary>
    [Export] public float WalkOff { get; set; } = 0.75f;

    /// <summary>The lure is on its way.</summary>
    public event Action? Thrown;

    /// <summary>A fish is landed, with its length in centimetres.</summary>
    public event Action<FishData, int>? Caught;

    /// <summary>A fish got away with the lure.</summary>
    public event Action<LureData>? Lost;

    /// <summary>How many of a lure there are.</summary>
    public Func<string, int> Count { get; set; } = _ => 0;

    private enum Part { None, Power, Throw, Fly, Lure, Fight, Catch }

    private const float ScreenHeight = 1080f;

    private FishingData _data = null!;
    private Tackle _tackle = null!;
    private Shoal _shoal = null!;
    private FishingBars _bars = null!;
    private Node3D _mark = null!;
    private PartyWalker? _leader;
    private RodData _rod = null!;
    private LureData _kind = null!;
    private CastSpot _spot;
    private Vector3 _bank;
    private Part _part;
    private float _left, _time;
    private bool _stood;

    /// <summary>True from the first press until the line is in again.</summary>
    public bool Out => _part != Part.None;

    /// <summary>The power bar runs, and the lure can be changed.</summary>
    public bool Aims => _part == Part.Power;

    /// <summary>What there is to tie on.</summary>
    private LureData[] Lures => _data.Lures.Where(lure => lure.Endless || Count(lure.Id) > 0).ToArray();

    /// <summary>The power of the cast, from 0 to 1 and back.</summary>
    private float Power => 1f - Mathf.Abs(1f - _time / _data.Cast.BarSeconds % 2f);

    public override void _Ready()
    {
        _data = FishingData.Read<FishingData>(FileAccess.GetFileAsString(DataFile));
        _kind = _data.Lures[0];
        (_tackle, _shoal, _bars, _mark) = (GetNode<Tackle>("%Tackle"), GetNode<Shoal>("%Shoal"), GetNode<FishingBars>("%Bars"), GetNode<Node3D>("%Mark"));
        _shoal.Open(_data);
        _mark.Hide();
    }

    /// <summary>Where a full cast from here lands, or null when no rod is in hand or no water is in reach.</summary>
    public CastSpot? Aim(FieldSegment field, string? held)
        => _data.Rod(held) is { } rod && field.Party.Walker is { } leader ? Casting.Find(field, leader, _data, rod.Reach, IsSeen) : null;

    /// <summary>Draw the rod back and start the power bar.</summary>
    public void Begin(FieldSegment field, PartyWalker leader, CastSpot spot, string rod)
    {
        PullIn();
        if (_data.Rod(rod) is not { } used) return;
        (_leader, _spot, _rod, _stood, _part, _time) = (leader, spot, used, false, Part.Power, 0f);
        if (!Lures.Contains(_kind)) _kind = _data.Lures[0];
        (float side, _bank) = Beside(field, leader, spot);
        leader.Planted = true;
        _tackle.Take(leader, side);
        _tackle.Tie(_kind.Id);
    }

    /// <summary>Tie on the lure before or after.</summary>
    public void Change(int by)
    {
        var lures = Lures;
        _kind = lures[((Array.IndexOf(lures, _kind) + by) % lures.Length + lures.Length) % lures.Length];
        _tackle.Tie(_kind.Id);
    }

    /// <summary>The use key. While the power bar runs it throws.</summary>
    public void Press()
    {
        if (_part != Part.Power || _time <= 0f) return;
        var (from, ahead) = (_leader!.GlobalPosition, new Vector3(_leader.Facing.X, 0f, _leader.Facing.Y));
        float far = ahead.Dot(_spot.Square - from), near = Mathf.Min(far, Mathf.Max(_data.Cast.Nearest, ahead.Dot(_spot.Bank - from) + _data.LureMove.Bank));
        _spot = _spot with { Square = from + ahead * Mathf.Lerp(near, far, Power) };
        (_part, _left) = (Part.Throw, _tackle.Throw());
        Play(RodSound.Cast);
        Thrown?.Invoke();
    }

    /// <summary>Take the line in with nothing on it.</summary>
    public void PullIn()
    {
        if (!Out) return;
        _part = Part.None;
        LetGo();
        _tackle.PutAway();
        _bars.Clear();
        _mark.Hide();
        if (IsInstanceValid(_leader)) _leader!.Planted = false;
        _leader = null;
    }

    /// <summary>Go on with it.</summary>
    /// <param name="free">False once something else takes the party, which ends it.</param>
    /// <param name="minute">The time of day, which decides what swims.</param>
    public void Step(float delta, bool free, FieldSegment field, int minute)
    {
        _shoal.Step(delta, field, minute, _prey);
        if (!Out) return;
        if (!free || !IsInstanceValid(_leader) || WalksOff())
        {
            PullIn();
            return;
        }
        (_left, _time) = (_left - delta, _time + delta);
        switch (_part)
        {
            case Part.Power: _bars.ShowCast(_kind, Count(_kind.Id), Power); break;
            case Part.Throw:
                if (_left <= 0f) (_part, _left) = (Part.Fly, _data.Cast.FlySeconds);
                break;
            case Part.Fly: Fly(delta); break;
            case Part.Lure: Work(delta); break;
            case Part.Fight: Pull(delta); break;
            case Part.Catch when _left <= 0f: PullIn(); break;
        }
        if (!Out) return;
        _tackle.Show(delta, _part == Part.Fly, _fight is { } fight ? fight.Over ? 0.4f : 1f : null);
        PlaceMark(delta);
    }

    private void Fly(float delta)
    {
        var aside = _spot.Square + Across(Keys) * _data.Cast.Steer * delta;
        if (_shoal.IsOpen(Flat(aside))) _spot = _spot with { Square = aside };
        _tackle.Fly(_spot.Square, Mathf.Clamp(1f - _left / _data.Cast.FlySeconds, 0f, 1f));
        if (_left <= 0f) Drop();
    }

    /// <summary>True for a place the player can see, clear of the bars.</summary>
    private bool IsSeen(Vector3 at)
    {
        if (GetViewport().GetCamera3D() is not { } camera) return true;
        var (size, on) = (GetViewport().GetVisibleRect().Size, camera.UnprojectPosition(at));
        var margin = ScreenMargin * size.Y / ScreenHeight;
        return on.X >= margin.X && on.X <= size.X - margin.X && on.Y >= margin.X && on.Y <= size.Y - margin.Y;
    }

    /// <summary>A new press of the walk keys before the throw or while he shows the catch. Keys held since before do not count.</summary>
    private bool WalksOff()
    {
        var keys = Keys;
        if (keys == Vector2.Zero) _stood = true;
        return keys.Length() >= WalkOff && _stood && _part is (Part.Power or Part.Catch);
    }

    private static Vector2 Keys => Input.GetVector(InputNames.WalkLeft, InputNames.WalkRight, InputNames.WalkUp, InputNames.WalkDown);

    /// <summary>The part of the keys that leads across the line, as seen on the screen.</summary>
    private Vector3 Across(Vector2 keys)
    {
        if (keys == Vector2.Zero || GetViewport().GetCamera3D() is not { } camera) return Vector3.Zero;
        var way = (camera.GlobalBasis.X with { Y = 0f }).Normalized() * keys.X + (camera.GlobalBasis.Z with { Y = 0f }).Normalized() * keys.Y;
        var line = ((_spot.Square - _bank) with { Y = 0f }).Normalized();
        return way - line * way.Dot(line);
    }

    /// <summary>The side a line away from the camera goes to, and where the fish then comes in.</summary>
    private (float Side, Vector3 Bank) Beside(FieldSegment field, PartyWalker leader, CastSpot spot)
    {
        if (GetViewport().GetCamera3D() is not { } camera) return (0f, spot.Bank);
        var ahead = new Vector3(leader.Facing.X, 0f, leader.Facing.Y);
        var right = new Vector3(-ahead.Z, 0f, ahead.X);
        float away = Mathf.Clamp(1f - 2f * Mathf.Abs(ahead.Dot(camera.GlobalBasis.X)), 0f, 1f);
        if (away <= 0f || ahead.Dot(camera.GlobalBasis.Z) >= 0f) return (0f, spot.Bank);
        foreach (float side in new[] { away, -away })
            if (spot.Bank + right * side * SideRun is var at && Casting.IsOpen(field, _data, at)) return (side, at);
        return (away, spot.Bank);
    }

    private void PlaceMark(float delta)
    {
        if (!_mark.Visible || GetViewport().GetCamera3D() is not { } camera) return;
        _mark.GlobalPosition = _leader!.GlobalPosition + camera.GlobalBasis.X * MarkAt.X + Vector3.Up * MarkAt.Y;
        if ((_marked -= delta) <= 0f) _mark.Hide();
    }

    private void Play(RodSound sound)
    {
        if (Sounds.TryGetValue(sound, out string? name) && name.Length > 0) SoundBoard.Instance?.Play(name);
    }

    private static Vector2 Flat(Vector3 at) => new(at.X, at.Z);
}
