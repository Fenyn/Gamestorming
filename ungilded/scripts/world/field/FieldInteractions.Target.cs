using System;
using System.Linq;
using Godot;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

public partial class FieldInteractions
{
    internal Vector3? ItemAt(StorySpot spot) => Stage.Look?.Dressing?.BodyItemAt(spot.BeatId);

    /// <summary>True while the host has something else that the key works before this person.</summary>
    public Func<StorySpot, bool>? HostGoesFirst { get; set; }

    /// <summary>Of the examined spots the leader stands in that can play now, the one whose item is nearest.</summary>
    /// <remarks>The one the cue is over counts as nearer by <see cref="CueKeepMetres"/>.</remarks>
    private StorySpot? NearestExamined()
    {
        if (_party.Leader == null) return null;
        var at = Flat(_party.Leader.GlobalPosition);
        return _floor.Spots.Where(s => s.IsExamined && s.LeaderInside && CanPlay(s) && !(s.Kind == StorySpotKind.Talk && HostGoesFirst?.Invoke(s) == true))
            .MinBy(s => CueDistance(s, at));
    }

    /// <summary>What the interact key works now, and so what the cue shows over: the nearest of the examined spots and the
    /// interact exits the leader stands in. A spot as near as an exit comes first. An exit that shows no cue does not count.</summary>
    internal Node3D? KeyTarget()
    {
        if (_party.Leader == null) return null;
        var at = Flat(_party.Leader.GlobalPosition);
        var spot = NearestExamined();
        var exit = _floor.ExitScreen.Keys.Where(e => e.Trigger == ExitTrigger.Interact && e.LeaderInside && !Silent(e))
            .MinBy(e => CueDistance(e, at));
        if (spot == null || exit == null) return (Node3D?)spot ?? exit;
        return CueDistance(exit, at) < CueDistance(spot, at) ? exit : spot;
    }

    /// <summary>Metres by which another target has to be nearer before the cue leaves the one it is over, so that it does not
    /// jump to and fro between two people who walk by.</summary>
    [Export] public float CueKeepMetres { get; set; } = 0.3f;

    private float CueDistance(Node3D area, Vector2 from) =>
        Flat((area is StorySpot spot ? ItemAt(spot) : null) ?? area.GlobalPosition).DistanceTo(from) - (area == _shown() ? CueKeepMetres : 0f);

    internal bool Silent(ScreenExit exit) => LeaveShut(exit) && !ShutExitsSpeak || LeadsNowhere(exit);
}
