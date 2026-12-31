using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen.Dungeons;
using Ungilded.Autoload;
using Ungilded.Freeplay;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>What the Freeplay dev scenes do in a dungeon without walking it.</summary>
public static class DungeonSteps
{
    private const double OpenSeconds = 60;

    public static void StartDungeon(this FreeplayDirector director, int seed) =>
        director.Session.StartDungeon(seed, director.Dungeon!.Floors, director.Dungeon.RoomsPerFloor);

    /// <summary>Wait until the party is free in its room.</summary>
    public static Task<bool> FieldOpen(this FreeplayDirector director) =>
        director.Until(() => director.Field is { Blocked: false } && LoadingScreen.Current == null);

    /// <summary>Put the party in the next room with monsters and on top of them, and wait for the fight to open.</summary>
    public static async Task<bool> MeetMonsters(this FreeplayDirector director)
    {
        var dungeon = director.Session.Run.Dungeon!;
        int room = Array.FindIndex(dungeon.CurrentFloor.Rooms, r => r.Role == DungeonRole.Fight && r.MonsterXp > 0);
        while (room >= 0 && dungeon.State(dungeon.Floor, room).Cleared)
            room = Array.FindIndex(dungeon.CurrentFloor.Rooms, room + 1, r => r.Role == DungeonRole.Fight && r.MonsterXp > 0);
        if (room < 0) return false;
        string door = DungeonRun.DoorId(Array.FindIndex(dungeon.CurrentFloor.Rooms[room].Doors, d => d.Used));
        if (director.Field == null)
        {
            (dungeon.Room, dungeon.Door) = (room, door);
            director.ShowRun();
            if (!await director.FieldOpen()) return false;
        }
        else if (dungeon.Room != room)
        {
            if (!await director.FieldOpen()) return false;
            director.Field.GoTo(DungeonRun.RoomId(dungeon.Floor, room), door);
            if (!await director.Until(() => dungeon.Room == room && !director.Field.Blocked)) return false;
        }
        if (director.Field!.Roamers.Standing.Count == 0) return false;
        if (director.Session.Run.Current == null) director.Field.Party.Walker!.Teleport(director.Field.Roamers.Standing[0].GlobalPosition);
        return await director.Until(() => director.ActiveCombat is { Visible: true, Session: not null } && director.Field is { Suspended: true });
    }

    private static async Task<bool> Until(this Node node, Func<bool> met)
    {
        var end = DateTime.UtcNow.AddSeconds(OpenSeconds);
        while (!met() && DateTime.UtcNow < end) await node.ToSignal(node.GetTree(), SceneTree.SignalName.ProcessFrame);
        return met();
    }
}
