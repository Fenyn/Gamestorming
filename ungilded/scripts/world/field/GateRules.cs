using System.Collections.Generic;
using System.Linq;

namespace Ungilded.World;

/// <summary>Which exits of a field are shut and what opens them, read from the run's state and the painted screens.</summary>
public sealed class GateRules
{
    private readonly FieldInputs _inputs;
    private readonly BuiltFloor _floor;
    private readonly IReadOnlyList<ScreenDefinition> _definitions;

    internal GateRules(FieldInputs inputs, BuiltFloor floor, IReadOnlyList<ScreenDefinition> definitions)
    {
        _inputs = inputs;
        _floor = floor;
        _definitions = definitions;
    }

    private WorldState State => _inputs.State;

    /// <summary>True while the exit is shut. An exit with no gate is never gated.</summary>
    public bool IsGated(string screen, string exitId)
    {
        var exit = ExitData(screen, exitId);
        if (exit.GateSpot is not { } gate) return false;
        return !State.UnlockedExits.Contains((screen, exitId)) && (exit.Keyed || !State.PlayedSpots.Contains(gate));
    }

    internal ScreenExitData ExitData(string screen, string exitId) =>
        _floor.Plan.Screens[screen].Exits.FirstOrDefault(e => e.Id == exitId);

    /// <summary>True for an examined spot that opens an exit somewhere in the field by itself: a lever.</summary>
    internal bool WorksGate(StorySpot spot) => spot.Kind == StorySpotKind.Examine
        && _definitions.Any(def => def.Exits.Any(e => !e.Keyed && e.GateSpot == (spot.ScreenId, spot.Id)));

    internal bool Played(StorySpot spot) => State.PlayedSpots.Contains((spot.ScreenId, spot.Id));

    /// <summary>The party comes up or down through a climb: it is open and dry from now on.</summary>
    internal void PassThrough(string screen, string exitId)
    {
        if (_definitions.First(d => d.Layout.Name == screen).Exits.FirstOrDefault(e => e.Id == exitId).GateSpot == null) return;
        State.UnlockedExits.Add((screen, exitId));
        State.DrainedExits.Add((screen, exitId));
    }
}
