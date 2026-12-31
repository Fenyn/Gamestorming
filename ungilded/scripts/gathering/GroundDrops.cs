using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Audio;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Gathering;

/// <summary>What was struck loose and nobody has yet: it bursts out, lies on the ground, and comes to the leader who walks near. The list
/// of the map says what lies there, and this shows it. An item is on that list from the blow on, so a save has it while a tree still falls.</summary>
public partial class GroundDrops : Node3D
{
    /// <summary>The field it lies on, or null while none is open.</summary>
    [Export] public FieldSegment? Field { get; set; }
    [Export] public PackedScene DropScene { get; set; } = null!;
    [Export] public ItemIconCatalog Icons { get; set; } = null!;

    /// <summary>Pictures one burst has at the most. A bigger one has several items to a picture.</summary>
    [Export] public int MostPictures { get; set; } = 8;

    /// <summary>Metres from the middle of the burst at which they land, and degrees to either side of the way to the leader.</summary>
    [Export] public Vector2 LandMetres { get; set; } = new(0.55f, 1.25f);
    [Export] public float LandDegrees { get; set; } = 75f;

    /// <summary>Metres the ground can differ from the leader's where they land, and the room they need there.</summary>
    [Export] public float StepMetres { get; set; } = 0.3f;
    [Export] public float RoomMetres { get; set; } = 0.18f;

    /// <summary>Seconds they lie before they can come, from how near they come, and how near they are taken.</summary>
    [Export] public float RestSeconds { get; set; } = 0.4f;
    [Export] public float PullMetres { get; set; } = 1.6f;
    [Export] public float TakeMetres { get; set; } = 0.3f;

    /// <summary>Metres inside that distance at which they land.</summary>
    [Export] public float PullSpare { get; set; } = 0.3f;

    [Export] public string TakeSound { get; set; } = "";

    /// <summary>What the sound loses when the last one was less than so many seconds ago.</summary>
    [Export] public float SoftDb { get; set; } = -9f;
    [Export] public float SoftSeconds { get; set; } = 0.4f;

    /// <summary>Metres the ground stands over the floor at a point, as tilled soil does.</summary>
    public Func<Vector2, float> RiseAt { get; set; } = _ => 0f;

    /// <summary>Seconds without a new item after which the count on the screen starts over.</summary>
    [Export] public float CountSeconds { get; set; } = 1.2f;

    /// <summary>What an item is called on screen.</summary>
    public Func<string, string> NameOf { get; set; } = item => item;

    /// <summary>False while everything stands still and nothing can be taken.</summary>
    public Func<bool> Moves { get; set; } = () => true;

    /// <summary>The leader took an item of so many.</summary>
    public event Action<string, int>? Taken;

    /// <summary>Items that are still inside what falls or breaks.</summary>
    private sealed class Burst(Vector3 at, List<GroundItem> holds, float wait)
    {
        public readonly Vector3 At = at;
        public readonly List<GroundItem> Holds = holds;
        public float Wait = wait;
    }

    private const int Tries = 8;

    private List<GroundItem> _here = new();
    private string _map = "";
    private Vector3 _corner;
    private readonly List<Burst> _bursts = new();
    private readonly List<GroundDrop> _drops = new();
    private readonly Random _chance = new();
    private SphereShape3D? _room;
    private double _quiet;
    private readonly List<(string Item, int Count)> _counted = new();

    /// <summary>Some of it is in the air, or has only just landed.</summary>
    public bool Busy => _bursts.Count > 0 || _drops.Any(drop => drop.Flies || drop.Lain < RestSeconds);

    /// <summary>All that nobody has yet on the open map, what a falling tree holds too.</summary>
    public IReadOnlyList<GroundItem> Lying => _here;

    /// <summary>The party came to a map. What the list has lies there already.</summary>
    /// <param name="here">The list of the map, which this changes.</param>
    /// <param name="corner">Where the map is put.</param>
    public void Show(string map, List<GroundItem> here, Vector3 corner)
    {
        PutAway();
        (_map, _here, _corner) = (map, here, corner);
        foreach (var item in here)
        {
            var drop = Add();
            drop.Lay(item, Icons.For(item.Item), corner + new Vector3(item.X, item.Y, item.Z));
        }
    }

    /// <summary>Show nothing. The list keeps what it has.</summary>
    public void PutAway()
    {
        foreach (var drop in _drops) drop.QueueFree();
        _drops.Clear();
        _bursts.Clear();
        (_map, _here) = ("", new());
    }

    /// <summary>Let items burst out of a thing. Where each will lie is settled now.</summary>
    /// <param name="wait">Seconds until they do.</param>
    public void Drop(Node3D from, string item, int count, float wait)
    {
        var at = PlaceOf(from);
        var leader = IsInsideTree() && Field is { Suspended: false } field && field.Floor.ActiveScreen == _map && field.Party.Walker is { } walker && walker.IsInsideTree() ? walker : null;
        int pictures = Math.Min(count, MostPictures);
        var holds = new List<GroundItem>();
        for (int i = 0; i < pictures; i++)
        {
            // Each has a slice of the fan of its own, so they do not land in one heap.
            float slice = Mathf.Lerp(-LandDegrees, LandDegrees, (i + _chance.NextSingle()) / pictures);
            var to = (leader == null ? at : LandingOf(at, slice, leader)) - _corner;
            holds.Add(new() { Item = item, Count = count / pictures + (i < count % pictures ? 1 : 0), X = to.X, Y = to.Y, Z = to.Z });
        }
        _here.AddRange(holds);
        _bursts.Add(new(at, holds, wait));
    }

    /// <summary>Where a thing stands. While the scene closes it can be out of the tree already.</summary>
    private static Vector3 PlaceOf(Node3D thing)
    {
        if (thing.IsInsideTree()) return thing.GlobalPosition;
        var at = thing.Transform;
        for (var over = thing.GetParent() as Node3D; over != null; over = over.GetParent() as Node3D) at = over.Transform * at;
        return at.Origin;
    }

    public override void _Process(double delta)
    {
        _quiet += delta;
        Visible = Field is { Suspended: false };
        // A new day or a new trip empties the list.
        foreach (var gone in _drops.Where(drop => !_here.Contains(drop.Holds)).ToArray())
        {
            _drops.Remove(gone);
            gone.QueueFree();
        }
        if (!Visible || !Moves() || Field!.Party.Walker is not { } leader) return;
        foreach (var burst in _bursts.ToArray())
            if ((burst.Wait -= (float)delta) <= 0f && _bursts.Remove(burst)) Open(burst);
        var to = leader.GlobalPosition;
        foreach (var drop in _drops.ToArray())
        {
            if (!drop.Flies && (drop.Lain < RestSeconds || drop.GlobalPosition.DistanceTo(to) > PullMetres)) drop.Step((float)delta);
            else if (drop.Fly((float)delta, to, TakeMetres)) Take(drop);
        }
    }

    private void Take(GroundDrop drop)
    {
        var (item, count) = (drop.Holds.Item, drop.Holds.Count);
        _here.Remove(drop.Holds);
        _drops.Remove(drop);
        drop.QueueFree();
        if (TakeSound.Length > 0) SoundBoard.Instance?.Play(TakeSound, _quiet < SoftSeconds ? SoftDb : 0f);
        if (_quiet > CountSeconds) _counted.Clear();
        _quiet = 0;
        int i = _counted.FindIndex(one => one.Item == item);
        if (i < 0) _counted.Add((item, count));
        else _counted[i] = (item, _counted[i].Count + count);
        Taken?.Invoke(item, count);
        Field?.Say(string.Join(" · ", _counted.Select(one => $"{NameOf(one.Item)} +{one.Count}")));
    }

    private void Open(Burst burst)
    {
        foreach (var item in burst.Holds.Where(_here.Contains))
            Add().Launch(item, Icons.For(item.Item), burst.At, _corner + new Vector3(item.X, item.Y, item.Z));
    }

    private GroundDrop Add()
    {
        var drop = DropScene.Instantiate<GroundDrop>();
        AddChild(drop);
        _drops.Add(drop);
        return drop;
    }

    /// <summary>A place on open floor on the leader's side. When none is found, beside a leader who is near.</summary>
    private Vector3 LandingOf(Vector3 from, float degrees, PartyWalker leader)
    {
        var home = leader.GlobalPosition;
        // Someone who is far off by the time the blow falls has to come back for it.
        bool stays = from.DistanceTo(home) <= PullMetres + LandMetres.Y;
        var way = (home - from) with { Y = 0f };
        way = way.LengthSquared() > 0.01f ? way.Normalized() : Vector3.Back;
        for (int i = 0; i < Tries; i++)
        {
            float turn = degrees * (1f - i / (float)Tries);
            var at = from + way.Rotated(Vector3.Up, Mathf.DegToRad(turn)) * Mathf.Lerp(LandMetres.X, LandMetres.Y, _chance.NextSingle());
            // A wide thing is worked from farther off, and what it gives still lands near enough to come.
            if (stays) at = home + (at - home).LimitLength(PullMetres - PullSpare);
            if (IsOpen(ref at, leader)) return at;
        }
        return !stays ? from : home + new Vector3(_chance.NextSingle() - 0.5f, 0f, _chance.NextSingle() - 0.5f) * RoomMetres;
    }

    private bool IsOpen(ref Vector3 at, PartyWalker leader)
    {
        if (leader.Ground is not { } ground || !ground.TryHeightAt(at, out float height) || Mathf.Abs(height - leader.GlobalPosition.Y) > StepMetres || ground.Clearance(at) < RoomMetres) return false;
        at.Y = height + RiseAt(new(at.X, at.Z));
        _room ??= new SphereShape3D { Radius = RoomMetres };
        using var query = new PhysicsShapeQueryParameters3D
        {
            Shape = _room, Transform = new(Basis.Identity, at with { Y = height + 0.45f }), CollisionMask = leader.CollisionMask, Exclude = [leader.GetRid()],
        };
        return GetWorld3D().DirectSpaceState.IntersectShape(query, 1).Count == 0;
    }
}
