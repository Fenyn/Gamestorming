using System;
using System.Collections.Generic;
using System.Linq;
using PF2e;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;

namespace Ungilded.Freeplay;

/// <summary>What has happened in one room.</summary>
public sealed class DungeonRoomState
{
    public bool Seen { get; set; }
    /// <summary>The room's own monsters are beaten.</summary>
    public bool Cleared { get; set; }
    /// <summary>The treasure chest is open.</summary>
    public bool Looted { get; set; }
    public int Visits { get; set; }
    public int Wins { get; set; }
    /// <summary>The creatures that stand in the room now, by name, the strongest first.</summary>
    public List<string> Foes { get; set; } = new();
    /// <summary>The hidden finds dealt to the room, or null until the party first comes in.</summary>
    public List<DungeonFindState>? Finds { get; set; }
    /// <summary>The hazards dealt to the room, or null until then.</summary>
    public List<DungeonHazardState>? Hazards
    {
        get => _hazards;
        // A save can name a kind the game no longer has.
        set => _hazards = value?.Where(hazard => hazard.Find() != null).ToList();
    }

    private List<DungeonHazardState>? _hazards;
}

/// <summary>A dungeon in a run: its layout and everything the party did to it. Saved with the run.</summary>
public sealed class DungeonRun
{
    public DungeonLayout Layout { get; set; } = new();
    public int Floor { get; set; }
    public int Room { get; set; }
    /// <summary>The exit the party last came in by.</summary>
    public string Door { get; set; } = "";
    /// <summary>What long rests add to the danger. A rest outside a camp counts double.</summary>
    public int RestPoints { get; set; }
    public Dictionary<string, DungeonRoomState> Rooms { get; set; } = new();
    /// <summary>Secret doors opened, unlocked doors and the keys in hand, as "floor:link".</summary>
    public HashSet<string> Found { get; set; } = new();
    /// <summary>Secret doors the party has noticed and not opened yet, and the ones a find told of.</summary>
    public HashSet<string> Noticed { get; set; } = new();
    public HashSet<string> Charted { get; set; } = new();
    public HashSet<string> Opened { get; set; } = new();
    public HashSet<string> Keys { get; set; } = new();
    /// <summary>Rooms a find marked on the map before the party has seen them, by <see cref="RoomId"/>.</summary>
    public HashSet<string> Marked { get; set; } = new();
    /// <summary>Critical failures since monsters last wandered in. Each one makes that more likely.</summary>
    public int Noise { get; set; }
    /// <summary>Where the leader and the monsters stood when the current fight began, in room squares.</summary>
    public Vector2Int FightAt { get; set; }
    public Vector2Int FoesAt { get; set; }

    /// <summary>The stairs the party stands at while <see cref="FreeplayRun.Current"/> is an exit: <see cref="Down"/>, <see cref="Up"/> or neither.</summary>
    public string Stairs { get; set; } = "";

    public const string Down = "down", Up = "up";

    public static DungeonRun New(int seed, int floors, int rooms, int partySize, string theme = "")
    {
        var layout = DungeonGenerator.Generate(new DungeonRequest { Seed = seed, Floors = floors, RoomsPerFloor = rooms, PartySize = partySize,
            Themes = theme == "" ? [] : [theme] });
        var run = new DungeonRun { Layout = layout };
        run.Room = layout.Floors[0].StartRoom;
        run.Door = run.FrontDoor;
        return run;
    }

    /// <summary>Whether the dungeon offers retraining. A merchant stands there when it does not.</summary>
    public bool Retraining { get; set; }

    public DungeonRole RoleOf(DungeonRoom room) => room.Role == DungeonRole.Retraining && !Retraining ? DungeonRole.Shop : room.Role;

    public DungeonFloor CurrentFloor => Layout.Floors[Floor];
    public DungeonRoom CurrentRoom => CurrentFloor.Rooms[Room];
    public DungeonRoomState Here => State(Floor, Room);
    public bool OnLastFloor => Floor == Layout.Floors.Length - 1;

    /// <summary>The exit the party arrives by on the floor it is on: the door from outside, or the stairs up.</summary>
    public string FrontDoor
    {
        get
        {
            var floor = CurrentFloor;
            int outside = Array.FindIndex(floor.Rooms[floor.StartRoom].Doors, door => door.Outside);
            return outside < 0 ? Up : DoorId(outside);
        }
    }

    public static string DoorId(int door) => $"d{door}";
    public static string RoomId(int floor, int room) => $"f{floor}r{room}";
    /// <summary>The floor and room of an id that <see cref="RoomId"/> made.</summary>
    public static (int Floor, int Room) Parse(string id)
    {
        int at = id.IndexOf('r');
        return (int.Parse(id[1..at]), int.Parse(id[(at + 1)..]));
    }

    public DungeonRoomState State(int floor, int room)
    {
        string id = RoomId(floor, room);
        return Rooms.TryGetValue(id, out var state) ? state : Rooms[id] = new();
    }

    /// <summary>The number that names a room on the run's nodes.</summary>
    public int NodeId => Floor * 100 + Room;

    private static string LinkId(int floor, int link) => $"{floor}:{link}";

    public DungeonLock? LockOn(int floor, int link) => Array.Find(Layout.Floors[floor].Locks, l => l.Link == link);
    public bool IsShut(int floor, int link) => LockOn(floor, link) != null && !Opened.Contains(LinkId(floor, link));
    public bool HasKey(int floor, int link) => Keys.Contains(LinkId(floor, link));
    public void Open(int floor, int link) => Opened.Add(LinkId(floor, link));
    public void TakeKey(int floor, int link) => Keys.Add(LinkId(floor, link));
    public void Find(int floor, int link) => Found.Add(LinkId(floor, link));
    public bool IsHidden(int floor, int link) => Layout.Floors[floor].Links[link].Secret && !Found.Contains(LinkId(floor, link));

    public bool IsNoticed(int floor, int link) => Noticed.Contains(LinkId(floor, link));
    public void Notice(int floor, int link) => Noticed.Add(LinkId(floor, link));
    /// <summary>Show a secret door on the map. The party knows its place when it gets there.</summary>
    public void Chart(int floor, int link)
    {
        Charted.Add(LinkId(floor, link));
        Notice(floor, link);
    }

    /// <summary>Whether the map shows the way.</summary>
    public bool OnMap(int floor, int link) => !IsHidden(floor, link) || Charted.Contains(LinkId(floor, link));

    /// <summary>The locks whose key or lever is in a room, by index into the floor's links.</summary>
    public IEnumerable<DungeonLock> OpenedFrom(int floor, int room) => Layout.Floors[floor].Locks.Where(l => l.OpenedFrom == room);

    /// <summary>The door at the far end of a link, seen from a room.</summary>
    public (int Room, int Door) Beyond(int floor, int link, int room)
    {
        var joined = Layout.Floors[floor].Links[link];
        return joined.RoomA == room ? (joined.RoomB, joined.DoorB) : (joined.RoomA, joined.DoorA);
    }

    /// <summary>False when the room catalog has changed so far since the save that the dungeon's doors no longer fit its rooms.</summary>
    public bool Stands() => Layout.Floors.Length > Floor && Layout.Floors.All(floor => floor.Rooms.All(room =>
        RoomCatalog.All.TryGetValue(room.RoomId, out var made) && made.Width == room.Width && made.Height == room.Height
        && !(room.Mirrored && made.OneWay) && room.Doors.All(door => made.Exits(room.Mirrored).Any(exit => exit.Side == door.Exit.Side && exit.From >= door.Exit.From && exit.To <= door.Exit.To))));
}
