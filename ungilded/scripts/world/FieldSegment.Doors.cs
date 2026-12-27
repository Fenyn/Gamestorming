using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Doors of a <see cref="FieldSegment"/> (<see cref="ScreenExit.Door"/>): the interact key takes the party through, with the
/// door's sounds, to one tile in from the door on the other side, facing into the room. <see cref="DoorHours"/> shut an exit
/// for part of the story, and a <see cref="WardMoment"/> shuts them all.</summary>
public partial class FieldSegment
{
    /// <summary>The way out for a <see cref="ScreenExit.DoorSide"/> of 0 to 3: north, east, south, west.</summary>
    private static readonly PF2eVec[] DoorWays = { new(0, -1), new(1, 0), new(0, 1), new(-1, 0) };

    private readonly List<(string Screen, DoorHours Hours)> _hours = new();

    /// <summary>Where the party lands at a door that names its side, or null for the rule every exit has.</summary>
    private (PF2eVec Tile, PF2eVec Inward)? DoorLanding(string screen, string exitId)
    {
        if (!_exitNodes.TryGetValue((screen, exitId), out var exit) || exit.DoorSide < 0 || exit.DoorSide >= DoorWays.Length) return null;
        var way = DoorWays[exit.DoorSide];
        var inward = new PF2eVec(-way.x, -way.y);
        var door = Plan.ExitTile(screen, exitId);
        var tile = new PF2eVec(door.x + inward.x, door.y + inward.y);
        return (Plan.IsFloor(tile) ? tile : door, inward);
    }

    private Task GoThrough(string door, SegmentLink link)
    {
        PlayDoor(door, "open");
        return _transition.ClimbAsync(link.ToScreen, link.ToExit, landed: () =>
        {
            Walker?.Face(Arrival(link.ToScreen, link.ToExit).Inward);
            PlayDoor(door, "shut");
        });
    }

    /// <summary>True when the exit is shut now. The player gets its lines or a label.</summary>
    private bool RefusedDoor(string screen, ScreenExit exit)
    {
        TalkEntry? lines;
        if (_moment != null) lines = TalkEntry.Now(_moment.ExitTalks, State);
        else
        {
            var hours = _hours.Where(found => found.Screen == screen && found.Hours.Exit == exit.Id).Select(found => found.Hours).ToList();
            if (hours.Count == 0 || hours.Any(span => span.IsOpen(State))) return false;
            if (hours.Select(span => CalledBy(span.Calls)).FirstOrDefault(person => person != null) is { } caller)
            {
                StartTalk(screen, TalkOf(caller)!, caller);
                return true;
            }
            lines = TalkEntry.Now(hours.SelectMany(span => span.ShutTalks.Length > 0 ? span.ShutTalks : TalksOf(span.Name)), State);
        }
        if (lines != null) StartTalk(screen, lines, null);
        else ShowLabel(LockedText, exit.GlobalPosition);
        return true;
    }

    private WardPerson? CalledBy(StringName id) =>
        id.IsEmpty ? null : _people.Values.FirstOrDefault(person => person.PersonId == id && TalkOf(person) != null);

    /// <summary>A door has a sound for each way, door_open and door_shut. A hatch has the one, as it opens.</summary>
    private static void PlayDoor(string door, string what)
    {
        if (door.Length == 0 || Audio.SoundBoard.Instance is not { } board) return;
        if (!board.Play($"{door}_{what}") && what == "open") board.Play(door);
    }
}
