using System;

namespace Ungilded.World;

/// <summary>What a <see cref="FieldSegment"/> does differently over <see cref="IMadeRooms"/>: it draws a room as a fight
/// draws its board, and the party can be more than two.</summary>
public partial class FieldSegment
{
    /// <summary>Set before the segment enters the tree. Null reads <see cref="Screens"/>.</summary>
    public IMadeRooms? MadeRooms { get => _inputs.MadeRooms; set => _inputs.MadeRooms = value; }

    /// <summary>Doorways send the party on after this.</summary>
    public event Action<string>? RoomEntered;

    /// <summary>Put the party into <paramref name="room"/> at one of its exits, as a stair does.</summary>
    public void GoTo(string room, string exit) => RunMove(() => EnterRoom(room, exit));

    private async System.Threading.Tasks.Task EnterRoom(string room, string exit)
    {
        MadeRooms?.Entering(room, exit);
        StartScreen = room;
        _builder.PlanWorld(StartScreen);
        await _transition.ClimbAsync(room, exit);
        if (IsInstanceValid(this)) RoomEntered?.Invoke(room);
    }

    /// <summary>Show a short label over the leader.</summary>
    public void Say(string text)
    {
        if (Party.Walker != null) Cue.ShowLabel(text, Party.Walker.GlobalPosition);
    }

    /// <summary>Show a find of the room the party stands in as used up.</summary>
    public void UseRoomThing(string find)
    {
        Stage.UseFind(find);
        Cue.HideCue();
    }

    /// <summary>Build the room the party stands in again, after something in it changed.</summary>
    public void Refresh()
    {
        if (Suspended || Party.Walker == null) return;
        var (at, facing) = (Party.Walker.GlobalPosition, Party.Walker.Facing);
        string room = Floor.ActiveScreen;
        _builder.TearDownFloor();
        _builder.PlanWorld(StartScreen);
        _builder.BuildFloor(World.FloorOf[room]);
        Party.PlaceParty(at, facing);
        SetActiveRoom(room, false);
    }
}
