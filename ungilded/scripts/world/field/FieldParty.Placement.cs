using System.Linq;
using Godot;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

public partial class FieldParty
{
    /// <summary>Metres a straight walk may cut into the edge of a piece of furniture.</summary>
    private const float ClipsFurniture = 0.1f;

    /// <summary>True when someone can walk straight there: floor all the way, with no step in it and no furniture across it.</summary>
    internal bool ClearFloor(Vector3 from, Vector3 to)
    {
        if (_floor.Ground == null) return true;
        int steps = Mathf.Max(1, Mathf.CeilToInt(from.DistanceTo(to) / Walker!.FootRadius));
        float height = from.Y;
        for (int i = 1; i <= steps; i++)
        {
            var at = from.Lerp(to, (float)i / steps);
            if (!_floor.Ground.TryHeightAt(at, out float floor) || Mathf.Abs(floor - height) > Walker.MaxStepHeight || _floor.Ground.Clearance(at) < -ClipsFurniture) return false;
            height = floor;
        }
        return true;
    }

    /// <summary>Teleport the leader and every party member to <paramref name="at"/>, then stand the
    /// follower behind the leader along <paramref name="facing"/>. Where the follower finds no room
    /// behind or beside the leader, or stands on someone, it takes the first floor tile around the leader within a step,
    /// so it never stands on the leader.</summary>
    internal void PlaceParty(Vector3 at, Vector2 facing)
    {
        at = OpenFloor(at);
        if (Leader != null) Place(Leader, at);
        foreach (var child in GetChildren())
            if (child is Node3D member && member != Leader) Place(member, at);
        if (Companion == null) return;
        var lead = Leader?.GlobalPosition ?? at;
        Companion.PlaceBehind(lead, facing);
        if ((Companion.GlobalPosition.DistanceTo(lead) < Companion.Gap * HalfGap || IsTaken(Companion.GlobalPosition)) && FreeTileBeside(lead) is { } beside)
            Companion.Teleport(beside);
        PlaceCrowd(facing);
    }

    /// <summary>The nearest floor to <paramref name="at"/> where the leader stands clear and can walk to the room's exits.</summary>
    private Vector3 OpenFloor(Vector3 at)
    {
        if (_floor.Plan.RoomAt(GridSpace.WorldToGrid(at)) is not { } screen || _floor.Plan.Screens[screen].Exits is not { Count: > 0 } exits)
            return _floor.Ground.ClearBeside(at, PartyWalker.BodyRadius);
        return _floor.Ground.OpenBeside(at, Arrival(screen, exits[0].Id).At, PartyWalker.BodyRadius);
    }

    /// <summary>Share of the follower's gap under which it counts as standing on the leader.</summary>
    private const float HalfGap = 0.5f;

    /// <summary>The centre of the first of the eight tiles around <paramref name="lead"/> that is room
    /// floor within a step of the leader's floor, one with nobody on it if there is one, or null.</summary>
    private Vector3? FreeTileBeside(Vector3 lead)
    {
        var tile = GridSpace.WorldToGrid(lead);
        float step = Walker?.MaxStepHeight ?? 0f;
        Vector3? shared = null;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
            {
                if (dx == 0 && dy == 0) continue;
                var near = new PF2e.Vector2Int(tile.x + dx, tile.y + dy);
                var centre = new Vector3(near.x + 0.5f, 0f, near.y + 0.5f);
                if (!_floor.Plan.IsFloor(near) || !_floor.Ground.TryHeightAt(centre, out float height) || Mathf.Abs(height - lead.Y) > step || _floor.Ground.Clearance(centre) < Follower.PlaceRoom) continue;
                if (!IsTaken(centre)) return centre;
                shared ??= centre;
            }
        return shared;
    }

    /// <summary>Teleport a party member so a follower drops its recorded path.</summary>
    internal static void Place(Node3D member, Vector3 at)
    {
        switch (member)
        {
            case PartyWalker walker: walker.Teleport(at); break;
            case Follower follower: follower.Teleport(at); break;
            default: member.GlobalPosition = at; break;
        }
    }

    /// <summary>The way the party faced when parked: the walker's last facing, else the inward
    /// step of the entry exit of the room it stands in, so the follower has a side to stand on.</summary>
    internal Vector2 ParkedFacing(PF2eVec tile)
    {
        if (Walker is { Facing: var facing } && facing != Vector2.Zero) return facing;
        if (_floor.Plan.RoomAt(tile) is not { } room) return Vector2.Zero;
        var screen = _floor.Plan.Screens[room];
        if (!screen.Exits.Any(e => e.Id == screen.StartExit)) return Vector2.Zero;
        var (_, inward) = _floor.Plan.ArrivalTile(room, screen.StartExit);
        return new Vector2(inward.x, inward.y);
    }
}
