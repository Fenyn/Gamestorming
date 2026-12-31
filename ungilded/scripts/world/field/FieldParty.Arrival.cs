using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

public partial class FieldParty
{
    /// <summary>The way out for a <see cref="ScreenExit.DoorSide"/> of 0 to 3: north, east, south, west.</summary>
    internal static readonly PF2eVec[] DoorWays = { new(0, -1), new(1, 0), new(0, 1), new(-1, 0) };

    /// <summary>Where the party lands at a door that names its side, or null for the rule every exit has.</summary>
    private (PF2eVec Tile, PF2eVec Inward)? DoorLanding(string screen, string exitId)
    {
        if (!_floor.ExitNodes.TryGetValue((screen, exitId), out var exit) || exit.DoorSide < 0 || exit.DoorSide >= DoorWays.Length) return null;
        var way = DoorWays[exit.DoorSide];
        var inward = new PF2eVec(-way.x, -way.y);
        var door = _floor.Plan.ExitTile(screen, exitId);
        var tile = new PF2eVec(door.x + inward.x, door.y + inward.y);
        return (_floor.Plan.IsFloor(tile) ? tile : door, inward);
    }
}
