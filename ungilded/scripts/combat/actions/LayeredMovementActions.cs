using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Grid;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// The Fly, Burrow and Athletics Climb half of the player movement surface. Core owns the rules (<see cref="FlyAction"/>,
/// <see cref="BurrowAction"/>, <see cref="FlightRules"/>, <see cref="BurrowRules"/>); this class runs
/// them on the session grid and presents through the session emitter.
/// </summary>
internal sealed class LayeredMovementActions
{
    /// <summary>Highest altitude the movement UI offers, in feet.</summary>
    internal const int MaxOfferedAltitudeFeet = 100;

    private readonly BattleGrid _grid;
    private readonly BattleEventEmitter _events;
    private readonly FlyAction _fly = new();
    private readonly BurrowAction _burrow = new();
    private readonly ClimbAction _climb = new();

    internal LayeredMovementActions(BattleGrid grid, BattleEventEmitter events)
    {
        _grid = grid;
        _events = events;
    }

    internal bool CanFly(ICharacter actor) => _fly.CanPerform(actor);
    internal bool CanBurrow(ICharacter actor) => _burrow.CanPerform(actor);

    /// <summary>
    /// The layers the move command can target, low to high: null walks on the ground; a negative
    /// value burrows; zero lands a flyer or surfaces a burrower; a positive value flies. A grounded
    /// actor that can do neither gets only null. An airborne actor cannot walk, nor a burrowed one.
    /// </summary>
    internal List<int?> Layers(ICharacter actor)
    {
        var layers = new List<int?>();
        int current = actor.AltitudeFeet;
        if (current < 0)
        {
            if (!CanBurrow(actor)) return layers;
            layers.Add(current);
            layers.Add(0);
            return layers;
        }
        if (current == 0 && CanBurrow(actor)) layers.Add(-BurrowRules.DepthFeet);
        if (current == 0) layers.Add(null);
        if (CanFly(actor))
        {
            int top = System.Math.Min(MaxOfferedAltitudeFeet, current + FlightRules.FlySpeedTiles(actor) * FlightRules.FeetPerLayer);
            for (int feet = current > 0 ? 0 : FlightRules.FeetPerLayer; feet <= top; feet += FlightRules.FeetPerLayer)
                layers.Add(feet);
        }
        return layers;
    }

    internal Dictionary<PF2eVec, FlightRoute> FlyRoutes(ICharacter actor, int altitudeFeet)
        => _fly.Routes(actor, _grid, altitudeFeet);

    internal Dictionary<PF2eVec, FlightRoute> BurrowRoutes(ICharacter actor, bool surface)
        => _burrow.Routes(actor, _grid, surface);

    internal Task<ActionExecutionResult> ExecuteFly(ICharacter actor, PF2eVec dest, int altitudeFeet)
        => _fly.ExecuteToAsync(actor, _grid, dest, altitudeFeet, _events.Emit);

    internal Task<ActionExecutionResult> ExecuteBurrow(ICharacter actor, PF2eVec dest, bool surface)
        => _burrow.ExecuteToAsync(actor, _grid, dest, surface, _events.Emit);

    /// <summary>Athletics Climb faces, keyed by their top square: the faces next to a grounded actor,
    /// or the one it hangs on. Empty when it cannot Climb (a climb Speed uses the walk instead).</summary>
    internal IReadOnlyCollection<PF2eVec> ClimbTops(ICharacter actor)
        => _climb.CanPerform(actor) ? _climb.Faces(actor, _grid).Keys : System.Array.Empty<PF2eVec>();

    internal Task<ActionExecutionResult> ExecuteClimb(ICharacter actor, PF2eVec top)
        => _climb.ExecuteToAsync(actor, _grid, top, _events.Emit);
}
