using System.Threading.Tasks;

namespace Ungilded.World;

/// <summary>Doors of a <see cref="FieldSegment"/> (<see cref="ScreenExit.Door"/>): the interact key takes the party through, with the
/// door's sounds, to one tile in from the door on the other side, facing into the room. <see cref="DoorHours"/> shut an exit
/// for part of the story, and a <see cref="WardMoment"/> shuts them all.</summary>
public partial class FieldSegment
{
    private Task GoThrough(string door, SegmentLink link)
    {
        PlayDoor(door, "open");
        return _transition.ClimbAsync(link.ToScreen, link.ToExit, landed: () =>
        {
            Party.Walker?.Face(Party.Arrival(link.ToScreen, link.ToExit).Inward);
            PlayDoor(door, "shut");
        });
    }

    /// <summary>True when the exit is shut now. The player gets its lines or a label.</summary>
    private bool RefusedDoor(string screen, ScreenExit exit)
    {
        if (!People.ShutsDoor(screen, exit.Id, out var lines, out var caller)) return false;
        if (lines != null) Talk.StartTalk(screen, lines, caller);
        else Cue.ShowLabel(Gates.LockedText, exit.GlobalPosition);
        return true;
    }

    /// <summary>A door has a sound for each way, door_open and door_shut. A hatch has the one, as it opens.</summary>
    private static void PlayDoor(string door, string what)
    {
        if (door.Length == 0 || Audio.SoundBoard.Instance is not { } board) return;
        if (!board.Play($"{door}_{what}") && what == "open") board.Play(door);
    }
}
