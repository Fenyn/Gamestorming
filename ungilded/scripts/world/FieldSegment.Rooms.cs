using System;

namespace Ungilded.World;

public partial class FieldSegment
{
    /// <summary>Old room id, new room id.</summary>
    public event Action<string, string>? ActiveRoomChanged;

    /// <summary>Light <paramref name="screenId"/>: tween the lit rect to its room, or snap to it.</summary>
    public void SetActiveRoom(string screenId, bool tween)
    {
        string from = Floor.ActiveScreen;
        Floor.ActiveScreen = screenId;
        Rooms.Light(screenId, tween);
        Roamers.ShadeRoamers();
        if (from != "" && from != screenId) Rooms.TurnForRoom(screenId);
        Cutaway.CutForRoom(screenId, atOnce: !tween);
        Rooms.SetRoomView();
        if (from == "" || from == screenId) return;
        ActiveRoomChanged?.Invoke(from, screenId);
    }

    /// <summary>Light every room at once (a dev overview). The next room change dims them again.</summary>
    public void LightAll()
    {
        Cutaway.CutForEveryRoom();
        Rooms.LightEvery();
    }
}
