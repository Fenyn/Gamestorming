using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>The party spawn of a <see cref="FieldSegment"/>, where the party lands at an exit, and
/// the camera yaw each room starts with.</summary>
public partial class FieldSegment
{
    /// <summary>Seconds the camera takes to turn to a newly entered room's start yaw.</summary>
    [Export] public float RoomTurnSeconds { get; set; } = 0.8f;

    /// <summary>The friend's lantern burns and lights the rooms. Off by day in the open.</summary>
    [Export] public bool LanternLit { get; set; } = true;

    /// <summary>The maps lie under the open sky: the party sheds no light of its own, and the friend's lantern burns only in a
    /// look that calls for it (<see cref="Ungilded.Look.LookScene.OpenLantern"/>).</summary>
    [Export] public bool UnderOpenSky { get; set; }

    private Color? _openLantern;

    private void KeepOpenLantern()
    {
        if (!UnderOpenSky || Stage.Look is not { } look || look.OpenLantern == _openLantern || Companion?.Actor is not { } bearer) return;
        _openLantern = look.OpenLantern;
        bearer.Lantern.BurnInOpen(look);
    }

    /// <summary>The spawned leader, or null when <see cref="WalkerScene"/> is not set.</summary>
    public PartyWalker? Walker { get; private set; }

    /// <summary>The spawned follower, or null when <see cref="FollowerScene"/> is not set.</summary>
    public Follower? Companion { get; private set; }

    /// <summary>The floor of the whole segment, in world coordinates.</summary>
    public FieldGround Ground { get; private set; } = null!;


    /// <summary>The yaw the segment last turned the camera to. While the camera still holds it the
    /// player has not orbited, and entering a room turns the camera to that room's start yaw.</summary>
    private float _yawSet;

    /// <summary>Put the walker and follower one tile in from the start exit, the walker leading and
    /// the camera on it at the start screen's yaw. Standing on an interact exit at the start would
    /// let one key press use it.</summary>
    private IEnumerable<Func<bool>?> SpawnParty()
    {
        if (WalkerScene == null) yield break;
        var (at, inward) = Arrival(StartScreen, StartExit);

        var walker = WalkerScene.Instantiate<PartyWalker>();
        var follower = Together ? FollowerScene?.Instantiate<Follower>() : null;
        if (HeroIds.Count > 0) walker.HeroId = HeroIds[0];
        if (HeroIds.Count > 1 && follower != null) follower.HeroId = HeroIds[1];
        yield return HeroReady(walker.HeroId);
        walker.Ground = Ground;
        walker.OpenFloor = OpenFloor;
        Party.AddChild(walker);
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
        Camera.Follow(walker, StartYawOf(StartScreen));
        _yawSet = Camera.Yaw;
        SetRoomView();
    }

    private static Func<bool> HeroReady(StringName hero)
    {
        string folder = HeroSpriteMap.FolderFor(hero);
        EnemySpriteMap.Request(folder);
        return () => EnemySpriteMap.IsReady(folder);
    }

    /// <summary>Stand the party where a walk from the start exit stops: on the nearest floor tile of the
    /// start screen's spot whose beat is <paramref name="beat"/>. A spot that waits for a key press
    /// leaves the party at the exit.</summary>
    public void StandAt(string beat)
    {
        if (Walker == null) return;
        var from = Walker.GlobalPosition;
        var tiles = new List<Vector3>();
        foreach (var spot in Plan.Screens[StartScreen].Spots)
        {
            if (spot.BeatId != beat || spot.Kind is not (StorySpotKind.Enter or StorySpotKind.Cross)) continue;
            for (int x = 0; x < spot.Size.x; x++)
                for (int y = 0; y < spot.Size.y; y++)
                {
                    var tile = new PF2eVec(spot.Tile.x + x, spot.Tile.y + y);
                    if (OpenFor(StartScreen, Plan.Global(StartScreen, tile))) tiles.Add(TileCentre(StartScreen, tile));
                }
        }
        if (tiles.Count == 0) return;
        var at = tiles.MinBy(t => Flat(t - from).LengthSquared());
        var way = Flat(at - from);
        Walker.Teleport(at);
        Walker.Face(way);
        Companion?.PlaceBehind(at, way);
        Camera.SnapToFollowTarget();
    }

    /// <summary>The world point the party lands on for an exit, and the inward direction (x along
    /// world X, y along world Z): the centre of the floor tile beside the exit on the side away from
    /// the wall or screen edge, or the exit tile itself when no such floor exists.</summary>
    public (Vector3 At, Vector2 Inward) Arrival(string screenId, string exitId)
    {
        var (tile, inward) = MadeRooms != null ? DoorArrival(screenId, exitId)
            : DoorLanding(screenId, exitId) ?? Plan.ArrivalTile(screenId, exitId);
        return (WorldCentre(tile), new Vector2(inward.x, inward.y));
    }

    private Vector3 WorldCentre(PF2eVec global) =>
        Terrain.GridSpace.GridToWorld(Plan.Merged(global), Stage.HeightMap) + Stage.Position;

    /// <summary>Turn to a newly entered room's start yaw, unless the player has orbited since the
    /// segment last set the yaw.</summary>
    private void TurnForRoom(string screenId)
    {
        if (Walker == null || !Camera.Following || !SameYaw(Camera.Yaw, _yawSet)) return;
        float yaw = StartYawOf(screenId);
        if (SameYaw(yaw, _yawSet)) return;
        Camera.TurnTo(yaw, RoomTurnSeconds);
        _yawSet = yaw;
    }

    /// <summary>Turn to <paramref name="yaw"/> at once, as after a climb.</summary>
    private void TurnCamera(float yaw)
    {
        if (Walker == null || !Camera.Following) return;
        Camera.TurnTo(yaw, 0);
        _yawSet = yaw;
    }

    private static bool SameYaw(float a, float b) => Mathf.Abs(Mathf.Wrap(a - b, -180f, 180f)) < YawTolerance;

    /// <summary>Degrees within which two yaws count as the same.</summary>
    private const float YawTolerance = 0.01f;
}
