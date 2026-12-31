using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.Fishing;

/// <summary>The fish that swim in the water near the party, on any map that has some.</summary>
public partial class Shoal : Node3D
{
    [Export] public PackedScene ShadowScene { get; set; } = null!;

    /// <summary>The world height the shadows are drawn at.</summary>
    [Export] public float Height { get; set; } = -0.115f;

    /// <summary>Metres a fish keeps from land.</summary>
    [Export] public float Margin { get; set; } = 0.6f;

    /// <summary>Tries for a place a frame, when the map names none.</summary>
    [Export] public int Tries { get; set; } = 6;

    private readonly List<FishShadow> _shadows = new();
    private FieldSegment? _field;
    private FishingData _data = null!;
    private readonly List<double> _empty = new();
    private double _time;
    private string _screen = "";
    private float _next;

    public IEnumerable<ShoalFish> Fish => _shadows.Select(shadow => shadow.Fish!);

    public void Open(FishingData data) => _data = data;

    /// <summary>Let them swim.</summary>
    /// <param name="minute">The time of day, which decides who comes.</param>
    /// <param name="busy">The fish at the lure or on the hook, which is led by the angler.</param>
    public void Step(float delta, FieldSegment field, int minute, ShoalFish? busy)
    {
        _field = field;
        _time += delta;
        _empty.RemoveAll(until => until <= _time);
        if (field.Party.Walker == null || field.Floor.ActiveScreen != _screen) Clear(field.Floor.ActiveScreen);
        if (field.Party.Walker is not { } walker) return;
        var at = Flat(walker.GlobalPosition);
        for (int i = _shadows.Count - 1; i >= 0; i--)
        {
            var fish = _shadows[i].Fish!;
            if (fish != busy) fish.Swim(delta);
            bool leaves = fish != busy && (fish.Stays <= 0f || fish.At.DistanceTo(at) > _data.Shoal.Gone);
            if (!_shadows[i].Show(delta, Height, leaves)) Remove(fish);
        }
        int room = _data.Shoal.Count - _empty.Count;
        if (_shadows.Count >= room || (_next -= delta) > 0f) return;
        for (int i = 0; i < Tries && _shadows.Count < room; i++)
            if (Spawn(at, minute) && _shadows.Count >= room) _next = _data.Shoal.EverySeconds;
    }

    /// <summary>Take a caught fish out of the water. No other comes for some time.</summary>
    public void Catch(ShoalFish fish)
    {
        Remove(fish);
        _empty.Add(_time + _data.Shoal.EmptySeconds);
    }

    private void Remove(ShoalFish fish)
    {
        if (_shadows.Find(shadow => shadow.Fish == fish) is not { } gone) return;
        _shadows.Remove(gone);
        gone.QueueFree();
        _next = _data.Shoal.EverySeconds;
    }

    private void Clear(string screen)
    {
        foreach (var shadow in _shadows) shadow.QueueFree();
        _shadows.Clear();
        (_screen, _next) = (screen, 0f);
    }

    private bool Spawn(Vector2 leader, int minute)
    {
        if (_field is not { Party.Walker.Ground: { } ground } field || !field.Floor.Screens.TryGetValue(_screen, out var screen)) return false;
        var random = Random.Shared;
        var corner = Flat(screen.GlobalPosition);
        var homes = _data.Waters.GetValueOrDefault(_screen)?.Homes?.Where(home => (corner + new Vector2(home.X, home.Y)).DistanceTo(leader) <= _data.Shoal.Near).ToArray();
        var home = homes is { Length: > 0 } ? homes[random.Next(homes.Length)] : null;
        float reach = home?.Reach ?? _data.Shoal.Near * 0.8f;
        var middle = home != null ? corner + new Vector2(home.X, home.Y) : leader;
        var at = middle + Vector2.FromAngle(random.NextSingle() * Mathf.Tau) * reach * Mathf.Sqrt(random.NextSingle());
        if (!IsWide(at)) return false;
        var water = Casting.WaterAt(field, ground, screen, _data, new(at.X, screen.GlobalPosition.Y, at.Y));
        if (_data.Pick(water, minute, random, home?.Near ?? "") is not { } kind) return false;
        var fish = new ShoalFish(kind, _data.Shoal, at, home != null ? middle : at, home != null ? reach : 2f, IsWide, random);
        var shadow = ShadowScene.Instantiate<FishShadow>();
        shadow.Take(fish);
        AddChild(shadow);
        _shadows.Add(shadow);
        return true;
    }

    /// <summary>Water here and on every side.</summary>
    private bool IsWide(Vector2 at) => IsOpen(at) && IsOpen(at + Vector2.Up * Margin) && IsOpen(at + Vector2.Down * Margin) && IsOpen(at + Vector2.Left * Margin) && IsOpen(at + Vector2.Right * Margin);

    public bool IsOpen(Vector2 at) => _field is { } field && Casting.IsOpen(field, _data, new(at.X, 0f, at.Y));

    private static Vector2 Flat(Vector3 at) => new(at.X, at.Z);
}
