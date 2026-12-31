using System;
using Godot;
using Ungilded.Gathering;
using Ungilded.World;

namespace Ungilded.Freeplay;

/// <summary>Owns what tools strike loose on a trip: it lies in the room until the leader takes it, and goes to the packs then. What is
/// left lies there until the trip or the day ends.</summary>
public partial class TripPickup : Node
{
    [Export] public GroundDrops Drops { get; set; } = null!;

    private Func<FreeplaySession> _session = null!;
    private Action _save = null!;
    private string _room = "";

    /// <summary>Some of it is still on its way in.</summary>
    public bool Busy => Drops.Busy;

    /// <param name="session">The session under way, which can change.</param>
    /// <param name="moves">False while nothing may be taken.</param>
    /// <param name="save">Writes the save.</param>
    /// <param name="guard">Runs a step and shows the player what goes wrong in it.</param>
    public void Wire(Func<FreeplaySession> session, Func<bool> moves, Action save, Action<Action> guard)
    {
        (_session, _save) = (session, save);
        Drops.NameOf = item => _session().NameOf(item);
        Drops.Moves = () => moves() && _session().Progress.Run != null;
        Drops.Taken += (item, count) => guard(() =>
        {
            var session = _session();
            session.Bring(item, count);
            session.ShareFinds();
            session.Capture();
            _save();
        });
    }

    /// <summary>The field that opened, or null once it closes.</summary>
    public void Follow(FieldSegment? field)
    {
        Drops.Field = field;
        if (field != null) return;
        Drops.PutAway();
        _room = "";
    }

    /// <summary>A fight builds the same room again, and what flies there goes on.</summary>
    public override void _Process(double delta)
    {
        if (Drops.Field is not { Suspended: false } field || field.Floor.ActiveScreen is not { Length: > 0 } room || room == _room || _session().Progress.Run?.Haul is not { } haul) return;
        _room = room;
        Drops.Show(room, haul.Ground.Of(room), field.Floor.Screens[room].GlobalPosition);
    }

    /// <summary>What the bare hand picks goes to the packs at once.</summary>
    public bool Takes(GatherSpot spot) => spot.Data.WorkedWith.Count > 0;

    /// <summary>The last blow fell on a spot, and what it holds bursts out.</summary>
    public void Loosen(GatherSpot spot, DungeonFindState find)
    {
        if (find.Done) return;
        find.Done = true;
        if (find.Count > 0) Drops.Drop(spot, find.Item!, find.Count, spot.SecondsToGround);
        _session().Capture();
        _save();
    }
}
