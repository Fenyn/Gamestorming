using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using Ungilded.Autoload;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Look;
using Ungilded.Terrain;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Freeplay;

/// <summary>The rooms of a <see cref="DungeonRun"/> for the walked field: the floor the party is on, one room to a field floor.</summary>
public sealed partial class DungeonRooms : IMadeRooms
{
    /// <summary>Metres the trigger of a door is high.</summary>
    private const float DoorHeight = 2f;

    /// <summary>Tiles a spot reaches past its own on each side, so the party stands beside the model.</summary>
    private const int SpotReach = 1;

    private readonly DungeonRun _run;
    private readonly DungeonKit _kit;
    private readonly Dictionary<string, (string Shape, MapLayout Layout)> _painted = new();
    private readonly Dictionary<string, DungeonPlaces> _places = new();

    /// <summary>The heroes of the run, who nobody in a room looks like.</summary>
    public IReadOnlyList<StringName> Party { get; init; } = Array.Empty<StringName>();

    /// <summary>Whether someone still lies wounded in the boss's room. Null when nobody ever does.</summary>
    public Func<bool>? HasWounded { get; init; }

    /// <summary>The party goes into a room, by id and exit.</summary>
    public event Action<string, string>? Entered;

    public DungeonRooms(DungeonRun run, DungeonKit kit) => (_run, _kit) = (run, kit);

    public IReadOnlyList<ScreenDefinition> Definitions => Enumerable.Range(0, _run.CurrentFloor.Rooms.Length).Select(room => Define(_run.Floor, room)).ToList();

    public void Entering(string room, string exit) => Entered?.Invoke(room, exit);

    /// <summary>The room as it stands: doors nobody uses and secret doors nobody has found are wall.</summary>
    public MapLayout Layout(int floor, int room)
    {
        string id = DungeonRun.RoomId(floor, room);
        string shape = string.Join(",", Secrets(floor, room).Select(door => door.Link));
        if (_painted.TryGetValue(id, out var painted) && painted.Shape == shape) return painted.Layout;
        var layout = Paint(floor, room, _ => false);
        _painted[id] = (shape, layout);
        return layout;
    }

    /// <summary>The secret doors of a room that nobody has opened.</summary>
    private IEnumerable<DungeonDoor> Secrets(int floor, int room) =>
        _run.Layout.Floors[floor].Rooms[room].Doors.Where(door => door.Used && door.Link >= 0 && _run.IsHidden(floor, door.Link));

    /// <summary>A room with the secret doors in <paramref name="open"/> open, whether the party has opened them or not.</summary>
    private MapLayout Paint(int floor, int room, Func<DungeonDoor, bool> open)
    {
        var data = _run.Layout.Floors[floor].Rooms[room];
        var layout = data.Build();
        layout.Name = DungeonRun.RoomId(floor, room);
        foreach (var door in data.Doors.Where(door => !door.Used)) RoomWalk.WallUp(layout, door.Exit);
        foreach (var exit in RoomWalk.Added(data)) RoomWalk.WallUp(layout, exit);
        bool grown = BackdropThemes.Get(data.BiomeId).WallsAreTrees;
        foreach (var door in Secrets(floor, room).Where(door => !open(door))) RoomWalk.WallUp(layout, door.Exit, secret: true, grown);
        return layout;
    }

    /// <summary>The things in a room, whether used or not. The wounded show once the boss is beaten, unless <paramref name="always"/>.</summary>
    public IEnumerable<DungeonThing> Things(int floor, int room, bool always = false)
    {
        if (HasWounded is { } lies && floor == _run.Layout.Floors.Length - 1 && room == _run.Layout.Floors[floor].BossRoom
            && (always || _run.State(floor, room).Cleared && lies())) yield return new DungeonThing(DungeonThing.Wounded);
        foreach (var held in _run.OpenedFrom(floor, room))
            yield return new DungeonThing(held.Kind == DungeonLockKind.Key ? DungeonThing.Key : DungeonThing.Lever, held.Link);
        string? kind = _run.RoleOf(_run.Layout.Floors[floor].Rooms[room]) switch
        {
            DungeonRole.Treasure => DungeonThing.Treasure,
            DungeonRole.Camp => DungeonThing.Camp,
            DungeonRole.Shop => DungeonThing.Shop,
            DungeonRole.Retraining => DungeonThing.Retraining,
            _ => null,
        };
        if (kind != null) yield return new DungeonThing(kind);
    }

    public bool IsUsed(int floor, int room, DungeonThing thing) => thing.Kind switch
    {
        DungeonThing.Treasure => _run.State(floor, room).Looted,
        DungeonThing.Key => _run.HasKey(floor, thing.Link),
        DungeonThing.Lever => !_run.IsShut(floor, thing.Link),
        _ => false,
    };

    public DungeonPlaces Places(int floor, int room)
    {
        string id = DungeonRun.RoomId(floor, room);
        if (_places.TryGetValue(id, out var places)) return places;
        var data = _run.Layout.Floors[floor].Rooms[room];
        var layout = data.Build();
        foreach (var door in data.Doors.Where(door => !door.Used)) RoomWalk.WallUp(layout, door.Exit);
        foreach (var exit in RoomWalk.Added(data)) RoomWalk.WallUp(layout, exit);
        var finds = Dressing(floor, room)?.Finds.Select(find => RoomDressing.SquareOf(find, layout.Mirrored)).ToList();
        return _places[id] = DungeonPlaces.Of(layout, data, Stairs(floor, room, always: true).Concat(Things(floor, room, always: true).Select(thing => thing.Id)), finds);
    }

    /// <summary>The stairs of a room. The ones in the boss's room show once the boss is beaten, unless <paramref name="always"/>.</summary>
    private IEnumerable<string> Stairs(int floor, int room, bool always = false)
    {
        var data = _run.Layout.Floors[floor];
        if (room == data.StartRoom && !data.Rooms[room].Doors.Any(door => door.Outside)) yield return DungeonRun.Up;
        if (room == data.BossRoom && (always || _run.State(floor, room).Cleared)) yield return DungeonRun.Down;
    }

    private ScreenDefinition Define(int floor, int room)
    {
        string id = DungeonRun.RoomId(floor, room);
        var data = _run.Layout.Floors[floor].Rooms[room];
        var layout = Floor(floor, room);
        var places = Places(floor, room);
        var state = _run.State(floor, room);
        var exits = new List<ScreenExitData>();
        for (int i = 0; i < data.Doors.Length; i++)
        {
            var door = data.Doors[i];
            if (!door.Used) continue;
            var tile = Middle(layout, door.Exit);
            if (door.Outside) exits.Add(new(DungeonRun.DoorId(i), tile, ScreenExitData.LeaveTarget, ""));
            else
            {
                var (to, at) = _run.Beyond(floor, door.Link, room);
                exits.Add(new(DungeonRun.DoorId(i), tile, DungeonRun.RoomId(floor, to), DungeonRun.DoorId(at), Doorway: true));
            }
        }
        exits.AddRange(Stairs(floor, room).Select(stairs => new ScreenExitData(stairs, places.At[stairs], ScreenExitData.LeaveTarget, "")));
        return new ScreenDefinition
        {
            Layout = layout,
            Halo = new HaloPlan(),
            BiomeId = data.BiomeId,
            Seed = layout.Seed,
            StartExit = exits.Count > 0 ? exits[0].Id : "",
            Origin = new PF2eVec(0, 0),
            Exits = exits,
            Spots = Things(floor, room).Select(thing => new ScreenSpotData(thing.Id, places.At[thing.Id] - new PF2eVec(SpotReach, SpotReach),
                StorySpotKind.Examine, thing.Id, new PF2eVec(SpotReach * 2 + 1, SpotReach * 2 + 1)))
                .Concat(Finds(floor, room).Select(find => new ScreenSpotData(find.Id, RoomDressing.SquareOf(find, layout.Mirrored) - new PF2eVec(SpotReach, SpotReach),
                    StorySpotKind.Examine, find.Id, new PF2eVec(SpotReach * 2 + 1, SpotReach * 2 + 1))))
                .Concat(Secrets(floor, room).Select(door => SecretSpot(door, layout))).ToList(),
            // Each room is a floor of its own, so the field builds one at a time.
            Floor = room,
            StartYaw = _kit.StartYaw,
            Torches = Array.Empty<AuthoredTorch>(),
            Props = Array.Empty<PropSite>(),
            Roamers = state.Foes.Count == 0 ? Array.Empty<ScreenRoamerData>()
                : new[] { new ScreenRoamerData($"foes{state.Wins}", places.Foes, "", _kit.FoeRange) },
        };
    }

    /// <summary>The square of a door nearest its middle that the party can stand on.</summary>
    private static PF2eVec Middle(MapLayout layout, RoomExit exit)
    {
        var squares = RoomWalk.Squares(exit, layout.Width, layout.Height).ToList();
        var middle = squares[squares.Count / 2];
        return squares.OrderBy(at => RoomWalk.CanStand(layout, at) ? 0 : 1).ThenBy(at => DungeonPlaces.Far(at, middle)).First();
    }

    public ScreenScene Scene(string id)
    {
        var (floor, room) = DungeonRun.Parse(id);
        var def = Define(floor, room);
        var scene = _kit.RoomScene.Instantiate<ScreenScene>();
        scene.Name = id;
        scene.ScreenId = id;
        scene.BiomeId = def.BiomeId;
        var data = _run.Layout.Floors[floor].Rooms[room];
        foreach (var exit in def.Exits)
        {
            var node = _kit.DoorScene.Instantiate<ScreenExit>();
            node.Name = node.Id = exit.Id;
            node.TargetScreen = exit.TargetScreen;
            node.TargetExit = exit.TargetExit;
            node.Monitoring = !IsSecret(floor, room, exit.Id);
            var shape = node.GetNode<CollisionShape3D>("%Shape");
            if (exit.Id is DungeonRun.Up or DungeonRun.Down)
            {
                node.Position = Centre(exit.Tile);
                shape.Shape = new BoxShape3D { Size = new Vector3(SpotReach * 2 + 1, DoorHeight, SpotReach * 2 + 1) };
                var model = (_kit.Models.GetValueOrDefault($"stairs_{def.BiomeId}") ?? _kit.Models[exit.Id]).Instantiate<DungeonModel>();
                if (model.Stone != null) model.Stone.BiomeId = def.BiomeId;
                node.AddChild(model);
            }
            else SpanDoor(node, shape, data.Doors[int.Parse(exit.Id[1..])], floor, def);
            scene.Exits.AddChild(node);
        }
        foreach (var thing in Things(floor, room))
        {
            var spot = _kit.SpotScene.Instantiate<DungeonSpot>();
            spot.Name = spot.Id = spot.BeatId = thing.Id;
            spot.Kind = StorySpotKind.Examine;
            spot.Verb = CueVerbs.ForDungeon(thing.Kind);
            spot.Position = Centre(Places(floor, room).At[thing.Id]);
            var model = spot.Stand(_kit.Models[thing.Kind], IsUsed(floor, room, thing));
            if (model.GetNodeOrNull<DungeonPerson>("%Person") is { } person) person.Avoid = Party;
            scene.Spots.AddChild(spot);
        }
        foreach (var find in Finds(floor, room))
        {
            var spot = _kit.SpotScene.Instantiate<DungeonSpot>();
            spot.Name = spot.Id = spot.BeatId = find.Id;
            spot.Kind = StorySpotKind.Examine;
            spot.CueHeight = find.CueHeight;
            spot.LookOnly = find.Kind == RoomFindKind.Look;
            spot.Verb = StateOf(floor, room, find.Id)?.Reward == DungeonReward.Tunnel ? CueVerbs.Open : CueVerbs.For(find.Kind);
            var place = PlaceOf(find, floor, room);
            spot.Position = place with { Y = 0f };
            if (find.Kind == RoomFindKind.Search) spot.Hang(_kit.GlintScene, place.Y, StateOf(floor, room, find.Id) is { Seen: true, Done: false });
            scene.Spots.AddChild(spot);
        }
        foreach (var door in Secrets(floor, room)) StandSecret(scene, floor, door, def.Layout);
        StandHazards(scene, floor, room);
        return scene;
    }

    /// <summary>Lay a door's trigger over all its squares, with bars on them while it is shut.</summary>
    private void SpanDoor(ScreenExit node, CollisionShape3D shape, DungeonDoor door, int floor, ScreenDefinition def)
    {
        var tile = def.Exits.First(exit => exit.Id == node.Id).Tile;
        var at = Centre(tile);
        node.Position = at;
        var squares = RoomWalk.Squares(door.Exit, def.Width, def.Height).ToList();
        var step = RoomWalk.Out(door.Exit);
        bool along = step.x != 0;
        shape.Shape = new BoxShape3D { Size = along ? new Vector3(1f, DoorHeight, squares.Count) : new Vector3(squares.Count, DoorHeight, 1f) };
        shape.Position = (Centre(squares[0]) + Centre(squares[^1])) / 2f - at + Vector3.Up * DoorHeight / 2f;
        if (door.Link < 0 || !_run.IsShut(floor, door.Link)) return;
        foreach (var square in squares)
        {
            var bars = _kit.BarsScene.Instantiate<Node3D>();
            bars.Position = Centre(square) - at + new Vector3(step.x, 0f, step.y) * 0.5f;
            bars.Rotation = new Vector3(0f, Mathf.Atan2(step.x, step.y), 0f);
            node.AddChild(bars);
        }
    }

    private static Vector3 Centre(PF2eVec tile) => new(tile.x + 0.5f, 0f, tile.y + 0.5f);

    public bool CanStand(string room, PF2eVec square)
    {
        var (floor, index) = DungeonRun.Parse(room);
        return RoomWalk.CanStand(Layout(floor, index), square) && !Taken(floor, index).Contains(square);
    }

    /// <summary>The squares under the things and stairs of a room.</summary>
    public IReadOnlyCollection<PF2eVec> Taken(int floor, int room)
        => Stairs(floor, room).Concat(Things(floor, room).Select(thing => thing.Id)).SelectMany(id => DungeonPlaces.Under(id, Places(floor, room).At[id])).Concat(Columns(floor, room)).ToHashSet();

    public FieldEncounter FightOf(string room, ScreenRoamerData mark)
    {
        var (floor, index) = DungeonRun.Parse(room);
        return new($"{room}:{mark.Id}", "", _run.Layout.Floors[floor].Rooms[index].Seed, _run.State(floor, index).Foes);
    }

    public EnemySpriteDefinition? SpriteOf(FieldEncounter fight) => DungeonFights.Find(DataManager.Instance, fight.Creatures[0]) is { } face
        ? EnemySpriteMap.Definition(EnemySpriteMap.FolderForCreature(face.CreatureName, face.StatBlock.CreatureSize)) : null;

    public string? ShutText(string room, string exit)
    {
        if (LinkAt(room, exit) is not { } at || !_run.IsShut(at.Floor, at.Link)) return null;
        if (!_run.HasKey(at.Floor, at.Link)) return _run.LockOn(at.Floor, at.Link)!.Kind == DungeonLockKind.Key ? "Locked" : "Barred";
        _run.Open(at.Floor, at.Link);
        return null;
    }

    private (int Floor, int Link)? LinkAt(string room, string exit)
    {
        if (exit is DungeonRun.Up or DungeonRun.Down) return null;
        var (floor, index) = DungeonRun.Parse(room);
        int link = _run.Layout.Floors[floor].Rooms[index].Doors[int.Parse(exit[1..])].Link;
        return link < 0 ? null : (floor, link);
    }

    public bool Repeats(string room, string spot) => spot is DungeonThing.Camp or DungeonThing.Shop or DungeonThing.Retraining || FindHere(room, spot) != null || HazardHere(room, spot) != null;
}
