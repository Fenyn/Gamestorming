using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Data;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>The party of a <see cref="FieldSegment"/>: who leads, who follows, the lantern, and where they land and stand.
/// Its members are children of this node.</summary>
public partial class FieldParty : Node3D
{
    private FieldInputs _inputs = null!;
    private BuiltFloor _floor = null!;
    private Func<IEnumerable<Node3D>> _others = null!;

    /// <param name="others">The people of the map, who also take up room.</param>
    internal void Wire(FieldInputs inputs, BuiltFloor floor, Func<IEnumerable<Node3D>> others)
    {
        _inputs = inputs;
        _floor = floor;
        _others = others;
    }

    private TerrainStage Stage => _inputs.Stage;

    private WorldState State => _inputs.State;
    private IMadeRooms? MadeRooms => _inputs.MadeRooms;

    /// <summary>Collision layers of the party bodies; the exits and spots watch these.</summary>
    [Export(PropertyHint.Layers3DPhysics)] public uint PartyLayers { get; set; }

    [Export] public PackedScene? WalkerScene { get; set; }

    [Export] public PackedScene? FollowerScene { get; set; }

    /// <summary>The leader is set, or everything that watches for it is new.</summary>
    internal event Action? LeaderChanged;

    /// <summary>The follower has just come into the party.</summary>
    internal event Action? Joined;

    /// <summary>The body whose tile picks the lit room and which uses exits and spots. The spawn
    /// sets it to the walker; a host may set its own.</summary>
    public Node3D? Leader
    {
        get => _leader;
        set
        {
            _leader = value;
            LeaderChanged?.Invoke();
        }
    }
    private Node3D? _leader;

    /// <summary>Name the leader again to what a new floor brought.</summary>
    internal void ShareLeader() => LeaderChanged?.Invoke();

    /// <summary>The walker and the followers walk on the ground of the floor just built.</summary>
    internal void TakeGround()
    {
        if (Walker != null) Walker.Ground = _floor.Ground;
        foreach (var follower in _followers) follower.Ground = _floor.Ground;
    }

    /// <summary>A follower goes on while the leader marches, as down a road.</summary>
    internal void Freeze(bool frozen)
    {
        if (Walker != null) Walker.Frozen = frozen;
        foreach (var follower in _followers) follower.Frozen = frozen && Walker?.March == null;
    }

    /// <summary>Where the party stands, for the cutaway to keep in view: the leader, the walker and
    /// the follower, each once.</summary>
    internal IEnumerable<Vector3> Figures()
    {
        if (_leader != null) yield return _leader.GlobalPosition;
        if (Walker != null && Walker != _leader) yield return Walker.GlobalPosition;
        foreach (var follower in _followers) yield return follower.GlobalPosition;
    }

    /// <summary>The friend's lantern burns and lights the rooms. Off by day in the open.</summary>
    [Export] public bool LanternLit { get; set; } = true;

    /// <summary>The maps lie under the open sky: the party sheds no light of its own, and the friend's lantern burns only in a
    /// look that calls for it (<see cref="Ungilded.Look.LookScene.OpenLantern"/>).</summary>
    [Export] public bool UnderOpenSky { get; set; }

    private Color? _openLantern;

    internal void KeepOpenLantern()
    {
        if (!UnderOpenSky || Stage.Look is not { } look || look.OpenLantern == _openLantern || Companion?.Actor is not { } bearer) return;
        _openLantern = look.OpenLantern;
        bearer.Lantern.BurnInOpen(look);
    }

    /// <summary>The spawned leader, or null when <see cref="WalkerScene"/> is not set.</summary>
    public PartyWalker? Walker { get; private set; }

    /// <summary>The spawned follower, or null when <see cref="FollowerScene"/> is not set.</summary>
    public Follower? Companion { get; private set; }

    /// <summary>Put the walker and follower one tile in from an exit, the walker leading. Standing on an interact exit at the
    /// start would let one key press use it.</summary>
    internal IEnumerable<Func<bool>?> SpawnParty(string screen, string exit)
    {
        if (WalkerScene == null) yield break;
        var (at, inward) = Arrival(screen, exit);

        var walker = WalkerScene.Instantiate<PartyWalker>();
        var follower = Together ? FollowerScene?.Instantiate<Follower>() : null;
        if (HeroIds.Count > 0) walker.HeroId = HeroIds[0];
        if (HeroIds.Count > 1 && follower != null) follower.HeroId = HeroIds[1];
        yield return HeroReady(walker.HeroId);
        walker.Ground = _floor.Ground;
        walker.OpenFloor = OpenFloor;
        AddChild(walker);
        GiveCarries(walker);
        if (UnderOpenSky) foreach (var light in walker.PartyLights) light.Visible = false;
        walker.Teleport(at);
        Walker = walker;

        if (follower != null)
        {
            yield return HeroReady(follower.HeroId);
            AddCompanion(follower, walker);
            follower.PlaceBehind(at, inward);
        }
        foreach (var step in SpawnFollowers(at)) yield return step;
        Leader = walker;
        PlaceCrowd(inward);
    }

    private static Func<bool> HeroReady(StringName hero)
    {
        string folder = HeroSpriteMap.FolderFor(hero);
        EnemySpriteMap.Request(folder);
        return () => EnemySpriteMap.IsReady(folder);
    }

    /// <summary>The world point the party lands on for an exit, and the inward direction (x along
    /// world X, y along world Z): the centre of the floor tile beside the exit on the side away from
    /// the wall or screen edge, or the exit tile itself when no such floor exists.</summary>
    public (Vector3 At, Vector2 Inward) Arrival(string screenId, string exitId)
    {
        var (tile, inward) = MadeRooms != null ? DoorArrival(screenId, exitId)
            : DoorLanding(screenId, exitId) ?? _floor.Plan.ArrivalTile(screenId, exitId);
        return (_floor.WorldCentre(tile), new Vector2(inward.x, inward.y));
    }
}
